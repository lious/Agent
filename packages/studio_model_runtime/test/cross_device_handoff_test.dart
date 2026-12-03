import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

void main() {
  DateTime utc(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

  List<int> bytesOf(int length, {int seed = 0}) => [
    for (var i = 0; i < length; i++) (seed + i) & 0xFF,
  ];

  HandoffChunkSnapshot plannedChunk({
    required String id,
    required int index,
    required int stage,
    required List<int> payload,
  }) {
    return HandoffChunkSnapshot(
      chunkId: id,
      index: index,
      stage: stage,
      expectedSha256: Sha256Hasher.hashHex(payload),
      artifactKey: 'artifact/$id',
    );
  }

  JobCheckpointSnapshot plannedJob({
    String jobId = 'job-asr',
    String sessionId = 'session-1',
    HandoffJobKind kind = HandoffJobKind.asr,
    int totalStages = 2,
    required List<List<int>> payloads,
    DateTime? updatedAt,
    int version = 1,
    int leaseEpoch = 1,
    String? ownerPeerId = 'peer-a',
    HandoffJobStatus status = HandoffJobStatus.running,
  }) {
    return JobCheckpointSnapshot.plan(
      jobId: jobId,
      sessionId: sessionId,
      jobKind: kind,
      totalStages: totalStages,
      chunks: [
        for (var i = 0; i < payloads.length; i++)
          plannedChunk(
            id: 'chunk-$i',
            index: i,
            stage: (i < payloads.length / 2) ? 1 : totalStages,
            payload: payloads[i],
          ),
      ],
      updatedAt: updatedAt ?? utc(10),
      version: version,
      leaseEpoch: leaseEpoch,
      ownerPeerId: ownerPeerId,
      status: status,
    );
  }

  HandoffJournalEvent journalEvent({
    required String eventId,
    required JobCheckpointSnapshot snapshot,
    required DateTime at,
    HandoffJournalOp op = HandoffJournalOp.progressReported,
    String peerId = 'peer-a',
    HandoffChunkSnapshot? chunk,
  }) {
    return HandoffJournalEvent(
      eventId: eventId,
      jobId: snapshot.jobId,
      version: snapshot.version,
      leaseEpoch: snapshot.leaseEpoch,
      op: op,
      emittedByPeerId: peerId,
      emittedAt: at,
      snapshot: snapshot,
      chunk: chunk,
    );
  }

  HandoffPeerCapability desktop(
    String id, {
    int memory = 8192,
    int load = 0,
    Set<HandoffJobKind> jobs = const {},
    bool online = true,
    StudioPlatform platform = StudioPlatform.linux,
  }) {
    return HandoffPeerCapability(
      peerId: id,
      platform: platform,
      availableMemoryMb: memory,
      supportedJobs: jobs,
      isOnline: online,
    );
  }

  CrossDeviceHandoffCoordinator coordinatorWithPeers(
    DateTime now, {
    List<HandoffPeerCapability>? peers,
    int leaseTtlMs = 30 * 1000,
  }) {
    final coordinator = CrossDeviceHandoffCoordinator(
      defaultLeaseTtlMs: leaseTtlMs,
    );
    for (final peer in peers ?? [desktop('peer-a'), desktop('peer-b')]) {
      coordinator.registerPeer(
        capability: peer,
        now: now,
        heartbeatTtlMs: 40 * 1000,
      );
    }
    return coordinator;
  }

  HandoffActionResult startKind(
    CrossDeviceHandoffCoordinator coordinator, {
    required HandoffJobKind kind,
    required DateTime now,
    required List<List<int>> payloads,
    String? jobId,
    String? ownerPeerId,
    int totalStages = 2,
  }) {
    return coordinator.startJob(
      jobId: jobId ?? 'job-${kind.wireCode}',
      sessionId: 'session-1',
      jobKind: kind,
      totalStages: totalStages,
      chunks: [
        for (var i = 0; i < payloads.length; i++)
          plannedChunk(
            id: 'chunk-$i',
            index: i,
            stage: (i < (payloads.length + 1) ~/ 2) ? 1 : totalStages,
            payload: payloads[i],
          ),
      ],
      now: now,
      ownerPeerId: ownerPeerId,
    );
  }

  group('JobCheckpointSnapshot', () {
    test('plans staged chunks and clamps aggregate progress', () {
      final snapshot = plannedJob(
        payloads: [
          bytesOf(4, seed: 1),
          bytesOf(4, seed: 2),
          bytesOf(4, seed: 3),
        ],
        totalStages: 2,
      );
      expect(snapshot.chunks, hasLength(3));
      expect(snapshot.chunks.map((c) => c.index).toList(), [0, 1, 2]);
      expect(snapshot.progress, 0);
      expect(snapshot.currentStage, 1);
      expect(snapshot.remainingWork, hasLength(3));

      final mid = snapshot.replacingChunk(
        snapshot.chunks.first.copyWith(
          status: HandoffChunkStatus.running,
          progress: 1.5,
        ),
        updatedAt: utc(11),
      );
      expect(mid.chunks.first.progress, 1.0);
      expect(mid.progress, closeTo(1.0 / 3.0, 1e-9));
    });

    test(
      'verifies artifact bytes with pure Dart SHA-256 and rejects tampering',
      () {
        final good = bytesOf(16, seed: 9);
        final snapshot = plannedJob(payloads: [good, bytesOf(16, seed: 10)]);

        final passed = snapshot.verifyChunk(chunkId: 'chunk-0', bytes: good);
        expect(passed.isValid, isTrue);
        expect(passed.chunk.verified, isTrue);
        expect(passed.chunk.status, HandoffChunkStatus.completed);
        expect(passed.chunk.quarantineRequired, isFalse);
        expect(passed.integrity.code, ModelIntegrityCode.ok);
        expect(passed.chunk.actualSha256, Sha256Hasher.hashHex(good));

        final tampered = snapshot.verifyChunk(
          chunkId: 'chunk-0',
          bytes: bytesOf(16, seed: 99),
        );
        expect(tampered.isValid, isFalse);
        expect(tampered.chunk.verified, isFalse);
        expect(tampered.chunk.status, HandoffChunkStatus.quarantined);
        expect(tampered.chunk.quarantineRequired, isTrue);
        expect(tampered.integrity.code, ModelIntegrityCode.sha256Mismatch);
        expect(snapshot.chunkById('chunk-0')!.verified, isFalse);
      },
    );

    test('never marks a failed or malformed digest as verified complete', () {
      final payload = bytesOf(8, seed: 3);
      final snapshot = plannedJob(payloads: [payload]);

      final mismatch = snapshot.verifyChunk(
        chunkId: 'chunk-0',
        actualSha256: Sha256Hasher.hashHex(bytesOf(8, seed: 4)),
      );
      expect(mismatch.chunk.isVerifiedComplete, isFalse);
      expect(mismatch.chunk.quarantineRequired, isTrue);

      final invalid = snapshot.verifyChunk(
        chunkId: 'chunk-0',
        actualSha256: 'NOT-A-DIGEST',
      );
      expect(invalid.isValid, isFalse);
      expect(invalid.chunk.verified, isFalse);
      expect(invalid.integrity.code, ModelIntegrityCode.invalidActualSha256);

      expect(
        () => HandoffChunkSnapshot(
          chunkId: 'bad',
          index: 0,
          stage: 1,
          status: HandoffChunkStatus.completed,
          verified: true,
          expectedSha256: Sha256Hasher.hashHex(payload),
          actualSha256: Sha256Hasher.hashHex(bytesOf(8, seed: 4)),
        ),
        throwsArgumentError,
      );
    });

    test('canonical JSON is deterministic and lossless', () {
      final payload = bytesOf(8, seed: 5);
      final verified = plannedJob(payloads: [payload]).replacingChunk(
        plannedJob(payloads: [payload]).chunks.first.copyWith(
          status: HandoffChunkStatus.completed,
          progress: 1,
          actualSha256: Sha256Hasher.hashHex(payload),
          verified: true,
        ),
        version: 2,
        updatedAt: utc(20),
      );
      final encoded = verified.toCanonicalJson();
      expect(encoded, contains('"jobId": "job-asr"'));
      expect(encoded.indexOf('"chunks"'), lessThan(encoded.indexOf('"jobId"')));
      expect(
        encoded.indexOf('"jobId"'),
        lessThan(encoded.indexOf('"version"')),
      );
      final restored = JobCheckpointSnapshot.fromCanonicalJson(encoded);
      expect(restored, verified);
      expect(restored.toCanonicalJson(), encoded);
    });

    test('rejects corrupt checkpoint JSON', () {
      expect(
        () => JobCheckpointSnapshot.fromCanonicalJson('{'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => JobCheckpointSnapshot.fromCanonicalJson('[]'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => JobCheckpointSnapshot.fromCanonicalJson('{"jobId": 1}'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('CrossDeviceJobJournal', () {
    test('idempotent replay of a duplicate eventId does not regress state', () {
      final first = plannedJob(payloads: [bytesOf(4)], version: 1);
      final journal = CrossDeviceJobJournal();
      final event = journalEvent(
        eventId: 'evt-1',
        snapshot: first,
        at: utc(10),
        op: HandoffJournalOp.jobStarted,
      );
      final accepted = journal.apply(event);
      expect(accepted.resolution, HandoffJournalResolution.accepted);
      expect(accepted.applied, isTrue);

      final replay = journal.apply(event);
      expect(replay.resolution, HandoffJournalResolution.ignoredDuplicate);
      expect(replay.applied, isFalse);
      expect(journal.snapshotFor('job-asr')!.version, 1);
      expect(journal.events, hasLength(1));
    });

    test('out-of-order events prefer the higher monotonic version', () {
      final payloads = [bytesOf(4, seed: 1), bytesOf(4, seed: 2)];
      final v1 = plannedJob(payloads: payloads, version: 1);
      final v3 = v1.replacingChunk(
        v1.chunks.first.copyWith(
          status: HandoffChunkStatus.completed,
          progress: 1,
          actualSha256: Sha256Hasher.hashHex(payloads[0]),
          verified: true,
        ),
        version: 3,
        updatedAt: utc(30),
      );
      final v2 = v1.replacingChunk(
        v1.chunks.first.copyWith(
          status: HandoffChunkStatus.running,
          progress: 0.4,
        ),
        version: 2,
        updatedAt: utc(20),
      );

      final journal = CrossDeviceJobJournal();
      journal.apply(journalEvent(eventId: 'evt-v3', snapshot: v3, at: utc(30)));
      final late = journal.apply(
        journalEvent(eventId: 'evt-v2', snapshot: v2, at: utc(20)),
      );
      expect(late.resolution, HandoffJournalResolution.resolvedConflict);
      expect(late.applied, isFalse);
      expect(journal.snapshotFor('job-asr')!.version, 3);
      expect(
        journal.snapshotFor('job-asr')!.chunks.first.isVerifiedComplete,
        isTrue,
      );
    });

    test('a completed job cannot be rolled back by a lower version or a later non-terminal event', () {
      final payload = bytesOf(8, seed: 7);
      final completed = plannedJob(payloads: [payload], version: 4)
          .replacingChunk(
            plannedJob(payloads: [payload]).chunks.first.copyWith(
              status: HandoffChunkStatus.completed,
              progress: 1,
              actualSha256: Sha256Hasher.hashHex(payload),
              verified: true,
            ),
            version: 4,
            status: HandoffJobStatus.completed,
            updatedAt: utc(40),
          );
      final journal = CrossDeviceJobJournal();
      journal.apply(
        journalEvent(
          eventId: 'evt-done',
          snapshot: completed,
          at: utc(40),
          op: HandoffJournalOp.jobCompleted,
        ),
      );

      final lower = plannedJob(payloads: [payload], version: 2).replacingChunk(
        plannedJob(payloads: [payload]).chunks.first
            .copyWith(status: HandoffChunkStatus.running, progress: 0.2),
        version: 2,
        updatedAt: utc(20),
      );
      final lowerResult = journal.apply(
        journalEvent(eventId: 'evt-lower', snapshot: lower, at: utc(20)),
      );
      expect(lowerResult.applied, isFalse);
      expect(journal.snapshotFor('job-asr')!.isCompleted, isTrue);

      final laterRunning = completed.copyWith(
        version: 5,
        status: HandoffJobStatus.running,
        updatedAt: utc(50),
        chunks: [
          completed.chunks.first.copyWith(
            status: HandoffChunkStatus.running,
            progress: 0.1,
            verified: false,
            clearActualSha256: true,
          ),
        ],
      );
      // copyWith on a verified chunk with verified:false will throw because
      // copyWith keeps verified true by default... we used verified: false.
      // The constructor will reject verified=false with leftover matching
      // hashes - that's fine. laterRunning was built with verified: false
      // and clearActualSha256 so it should construct as running.
      final laterResult = journal.apply(
        journalEvent(
          eventId: 'evt-later-running',
          snapshot: laterRunning,
          at: utc(50),
        ),
      );
      expect(laterResult.resolution, HandoffJournalResolution.resolvedConflict);
      expect(laterResult.applied, isFalse);
      expect(
        journal.snapshotFor('job-asr')!.status,
        HandoffJobStatus.completed,
      );
      expect(
        journal.snapshotFor('job-asr')!.chunks.first.isVerifiedComplete,
        isTrue,
      );
    });

    test(
      'verified chunks stay complete when stale unverified progress arrives',
      () {
        final payloads = [bytesOf(4, seed: 1), bytesOf(4, seed: 2)];
        final base = plannedJob(payloads: payloads, version: 1);
        final verifiedFirst = base.replacingChunk(
          base.chunks.first.copyWith(
            status: HandoffChunkStatus.completed,
            progress: 1,
            actualSha256: Sha256Hasher.hashHex(payloads[0]),
            verified: true,
          ),
          version: 3,
          updatedAt: utc(30),
        );
        final stale = base.replacingChunk(
          base.chunks.first.copyWith(
            status: HandoffChunkStatus.running,
            progress: 0.3,
          ),
          version: 3,
          leaseEpoch: 0,
          updatedAt: utc(29),
        );
        final journal = CrossDeviceJobJournal();
        journal.apply(
          journalEvent(eventId: 'evt-b', snapshot: verifiedFirst, at: utc(30)),
        );
        final conflict = journal.apply(
          journalEvent(
            eventId: 'evt-a',
            snapshot: stale,
            at: utc(29),
            peerId: 'peer-old',
          ),
        );
        expect(conflict.resolution, HandoffJournalResolution.resolvedConflict);
        expect(
          journal.snapshotFor('job-asr')!.chunks.first.isVerifiedComplete,
          isTrue,
        );
      },
    );

    test('same-version conflicts prefer completed, then higher leaseEpoch, then eventId', () {
      final payload = bytesOf(4, seed: 8);
      final running = plannedJob(
        payloads: [payload],
        version: 2,
        leaseEpoch: 1,
      );
      final completed = running.replacingChunk(
        running.chunks.first.copyWith(
          status: HandoffChunkStatus.completed,
          progress: 1,
          actualSha256: Sha256Hasher.hashHex(payload),
          verified: true,
        ),
        version: 2,
        status: HandoffJobStatus.completed,
        updatedAt: utc(22),
      );
      final journal = CrossDeviceJobJournal();
      journal.apply(
        journalEvent(eventId: 'evt-run', snapshot: running, at: utc(21)),
      );
      final won = journal.apply(
        journalEvent(
          eventId: 'evt-done',
          snapshot: completed,
          at: utc(22),
          op: HandoffJournalOp.jobCompleted,
        ),
      );
      expect(won.applied, isTrue);
      expect(won.resolution, HandoffJournalResolution.resolvedConflict);
      expect(journal.snapshotFor('job-asr')!.isCompleted, isTrue);

      final higherLease = running.copyWith(
        leaseEpoch: 4,
        ownerPeerId: 'peer-b',
        updatedAt: utc(23),
      );
      final sameVersion = CrossDeviceJobJournal()
        ..apply(
          journalEvent(eventId: 'evt-run', snapshot: running, at: utc(21)),
        );
      final leaseWin = sameVersion.apply(
        journalEvent(
          eventId: 'evt-lease',
          snapshot: higherLease,
          at: utc(23),
          peerId: 'peer-b',
          op: HandoffJournalOp.leaseTransferred,
        ),
      );
      expect(leaseWin.applied, isTrue);
      expect(sameVersion.snapshotFor('job-asr')!.leaseEpoch, 4);

      final tie = CrossDeviceJobJournal()
        ..apply(
          journalEvent(
            eventId: 'evt-aaa',
            snapshot: running,
            at: utc(21),
            peerId: 'peer-a',
          ),
        );
      final idWin = tie.apply(
        journalEvent(
          eventId: 'evt-zzz',
          snapshot: running.copyWith(ownerPeerId: 'peer-c', updatedAt: utc(21)),
          at: utc(21),
          peerId: 'peer-c',
        ),
      );
      expect(idWin.applied, isTrue);
      expect(idWin.audit.winnerEventId, 'evt-zzz');
    });

    test('canonical JSON round-trips and rejects corrupt input', () {
      final snapshot = plannedJob(payloads: [bytesOf(4, seed: 1)], version: 1);
      final journal = CrossDeviceJobJournal()
        ..apply(
          journalEvent(
            eventId: 'evt-1',
            snapshot: snapshot,
            at: utc(10),
            op: HandoffJournalOp.jobStarted,
          ),
        );
      final encoded = journal.toCanonicalJson();
      final restored = CrossDeviceJobJournal.fromCanonicalJson(encoded);
      expect(restored.snapshotFor('job-asr'), snapshot);
      expect(restored.events.single.eventId, 'evt-1');
      expect(restored.toCanonicalJson(), encoded);
      expect(
        () => CrossDeviceJobJournal.fromCanonicalJson('not-json'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => CrossDeviceJobJournal.fromCanonicalJson('{"events": "nope"}'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('CrossDeviceHandoffCoordinator', () {
    test('reports staged progress and SHA-256 success for ASR, matting, denoise, translation and render export', () {
      final now = utc(100);
      final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
      for (final kind in HandoffJobKind.values) {
        final payloads = [
          bytesOf(8, seed: kind.index + 1),
          bytesOf(8, seed: kind.index + 50),
        ];
        final started = startKind(
          coordinator,
          kind: kind,
          now: now,
          payloads: payloads,
          ownerPeerId: 'peer-a',
        );
        expect(started.accepted, isTrue, reason: kind.name);
        expect(started.job!.status, HandoffJobStatus.running);
        expect(started.job!.ownerPeerId, 'peer-a');
        expect(started.job!.leaseEpoch, 1);
        expect(started.remainingWork, hasLength(2));

        final progress = coordinator.reportProgress(
          jobId: started.job!.jobId,
          fromPeerId: 'peer-a',
          leaseEpoch: 1,
          now: utc(101),
          chunkId: 'chunk-0',
          progress: 0.5,
        );
        expect(progress.accepted, isTrue);
        expect(progress.job!.chunks.first.progress, 0.5);
        expect(progress.job!.currentStage, 1);

        final verified = coordinator.verifyChunk(
          jobId: started.job!.jobId,
          fromPeerId: 'peer-a',
          leaseEpoch: 1,
          now: utc(102),
          chunkId: 'chunk-0',
          bytes: payloads[0],
        );
        expect(verified.accepted, isTrue, reason: kind.name);
        expect(verified.verification!.isValid, isTrue);
        expect(verified.job!.chunks.first.isVerifiedComplete, isTrue);
        expect(verified.remainingWork.map((c) => c.chunkId), ['chunk-1']);

        final done = coordinator.verifyChunk(
          jobId: started.job!.jobId,
          fromPeerId: 'peer-a',
          leaseEpoch: 1,
          now: utc(103),
          chunkId: 'chunk-1',
          actualSha256: Sha256Hasher.hashHex(payloads[1]),
        );
        expect(done.accepted, isTrue, reason: kind.name);
        expect(done.job!.status, HandoffJobStatus.completed);
        expect(done.remainingWork, isEmpty);
        expect(done.job!.progress, 1.0);
      }
    });

    test(
      'rejects a tampered chunk and keeps it in the remaining work plan',
      () {
        final now = utc(200);
        final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
        final good = bytesOf(12, seed: 2);
        final started = startKind(
          coordinator,
          kind: HandoffJobKind.portraitMatting,
          now: now,
          payloads: [good],
          totalStages: 1,
          ownerPeerId: 'peer-a',
        );
        final failed = coordinator.verifyChunk(
          jobId: started.job!.jobId,
          fromPeerId: 'peer-a',
          leaseEpoch: 1,
          now: utc(201),
          chunkId: 'chunk-0',
          bytes: bytesOf(12, seed: 99),
        );
        expect(failed.accepted, isFalse);
        expect(failed.code, HandoffErrorCode.sha256Mismatch);
        expect(failed.verification!.chunk.verified, isFalse);
        expect(failed.verification!.chunk.quarantineRequired, isTrue);
        expect(failed.job!.status, isNot(HandoffJobStatus.completed));
        expect(failed.remainingWork.map((c) => c.chunkId), ['chunk-0']);
        expect(failed.job!.chunks.single.isVerifiedComplete, isFalse);
      },
    );

    test(
      'takes over when the owner goes offline and skips verified chunks',
      () {
        final now = utc(300);
        final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
        final payloads = [bytesOf(8, seed: 3), bytesOf(8, seed: 4)];
        final started = startKind(
          coordinator,
          kind: HandoffJobKind.audioDenoise,
          now: now,
          payloads: payloads,
          ownerPeerId: 'peer-a',
        );
        coordinator.verifyChunk(
          jobId: started.job!.jobId,
          fromPeerId: 'peer-a',
          leaseEpoch: 1,
          now: utc(301),
          chunkId: 'chunk-0',
          bytes: payloads[0],
        );

        coordinator.markOffline('peer-a', utc(302));
        final job = coordinator.job(started.job!.jobId)!;
        expect(job.ownerPeerId, 'peer-b');
        expect(job.leaseEpoch, 2);
        expect(job.status, HandoffJobStatus.running);
        expect(job.chunks.first.isVerifiedComplete, isTrue);
        expect(job.remainingWork.map((c) => c.chunkId), ['chunk-1']);
        expect(job.reasonZh, contains('跳过 1 个'));
        expect(job.reasonEn, contains('skipping 1 completed chunk'));
      },
    );

    test('takes over when the lease expires and does not recompute verified chunks', () {
      final now = utc(400);
      final coordinator = coordinatorWithPeers(now, leaseTtlMs: 30 * 1000);
      final payloads = [bytesOf(8, seed: 5), bytesOf(8, seed: 6)];
      final started = startKind(
        coordinator,
        kind: HandoffJobKind.translation,
        now: now,
        payloads: payloads,
        ownerPeerId: 'peer-a',
      );
      coordinator.verifyChunk(
        jobId: started.job!.jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: 1,
        now: utc(401),
        chunkId: 'chunk-0',
        bytes: payloads[0],
      );
      // Heartbeats are still fresh (ttl 40s) but the job lease is 30s from t=401.
      coordinator.heartbeat('peer-a', utc(401));
      final expired = coordinator.reconcile(utc(401 + 30));
      expect(expired, isNotEmpty);
      final job = coordinator.job(started.job!.jobId)!;
      expect(job.ownerPeerId, 'peer-b');
      expect(job.leaseEpoch, 2);
      expect(job.chunks.first.isVerifiedComplete, isTrue);
      expect(job.remainingWork.map((c) => c.chunkId), ['chunk-1']);
      expect(job.reasonEn, contains('lease expired'));
    });

    test('fail-closed rejects a fenced owner late write', () {
      final now = utc(500);
      final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
      final payloads = [bytesOf(8, seed: 7), bytesOf(8, seed: 8)];
      final started = startKind(
        coordinator,
        kind: HandoffJobKind.renderExport,
        now: now,
        payloads: payloads,
        ownerPeerId: 'peer-a',
      );
      coordinator.verifyChunk(
        jobId: started.job!.jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: 1,
        now: utc(501),
        chunkId: 'chunk-0',
        bytes: payloads[0],
      );
      coordinator.markOffline('peer-a', utc(502));
      final before = coordinator.job(started.job!.jobId)!;
      expect(before.ownerPeerId, 'peer-b');
      expect(before.leaseEpoch, 2);

      final lateProgress = coordinator.reportProgress(
        jobId: started.job!.jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: 1,
        now: utc(503),
        chunkId: 'chunk-1',
        progress: 0.9,
      );
      expect(lateProgress.accepted, isFalse);
      expect(lateProgress.code, HandoffErrorCode.fencedStaleOwner);
      expect(coordinator.job(started.job!.jobId)!.chunks[1].progress, 0);

      final lateVerify = coordinator.verifyChunk(
        jobId: started.job!.jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: 1,
        now: utc(504),
        chunkId: 'chunk-1',
        bytes: payloads[1],
      );
      expect(lateVerify.accepted, isFalse);
      expect(lateVerify.code, HandoffErrorCode.fencedStaleOwner);
      expect(
        coordinator.job(started.job!.jobId)!.chunks[1].isVerifiedComplete,
        isFalse,
      );
      expect(coordinator.job(started.job!.jobId)!.version, before.version);
    });

    test(
      'honestly waits when no peer is available and keeps the checkpoint',
      () {
        final now = utc(600);
        final coordinator = CrossDeviceHandoffCoordinator(
          defaultLeaseTtlMs: 60 * 1000,
        );
        final payloads = [bytesOf(8, seed: 11), bytesOf(8, seed: 12)];
        final started = startKind(
          coordinator,
          kind: HandoffJobKind.asr,
          now: now,
          payloads: payloads,
        );
        expect(started.accepted, isFalse);
        expect(started.code, HandoffErrorCode.noEligiblePeer);
        expect(started.job!.status, HandoffJobStatus.handoffPending);
        expect(started.job!.ownerPeerId, isNull);
        expect(started.reasonZh, contains('没有可用的在线同伴设备'));
        expect(started.reasonEn, contains('No eligible online peer'));
        expect(started.remainingWork, hasLength(2));

        coordinator.registerPeer(
          capability: desktop('peer-late', memory: 4096),
          now: utc(610),
          heartbeatTtlMs: 40 * 1000,
        );
        final resumed = coordinator.job(started.job!.jobId)!;
        expect(resumed.ownerPeerId, 'peer-late');
        expect(resumed.status, HandoffJobStatus.running);
        expect(resumed.remainingWork, hasLength(2));
      },
    );

    test('selects the least-loaded capable online peer and honors a targeted takeover', () {
      final now = utc(700);
      final coordinator = CrossDeviceHandoffCoordinator(
        defaultLeaseTtlMs: 60 * 1000,
      );
      coordinator.registerPeer(
        capability: desktop('peer-busy', memory: 16384),
        now: now,
        heartbeatTtlMs: 40 * 1000,
        externalLoad: 5,
      );
      coordinator.registerPeer(
        capability: desktop('peer-free', memory: 4096),
        now: now,
        heartbeatTtlMs: 40 * 1000,
        externalLoad: 0,
      );
      coordinator.registerPeer(
        capability: desktop(
          'peer-phone',
          memory: 8192,
          platform: StudioPlatform.android,
        ),
        now: now,
        heartbeatTtlMs: 40 * 1000,
      );
      final first = startKind(
        coordinator,
        kind: HandoffJobKind.asr,
        now: now,
        payloads: [bytesOf(4)],
        totalStages: 1,
        jobId: 'job-pick',
      );
      expect(first.job!.ownerPeerId, 'peer-free');

      final targeted = coordinator.takeOver(
        jobId: 'job-pick',
        now: utc(701),
        targetPeerId: 'peer-busy',
      );
      expect(targeted.accepted, isTrue);
      expect(targeted.job!.ownerPeerId, 'peer-busy');
      expect(targeted.job!.leaseEpoch, first.job!.leaseEpoch + 1);
    });

    test(
      'merges a remote journal after reconnecting and preserves verified work',
      () {
        final now = utc(800);
        final left = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
        final payloads = [bytesOf(8, seed: 21), bytesOf(8, seed: 22)];
        startKind(
          left,
          kind: HandoffJobKind.asr,
          now: now,
          payloads: payloads,
          ownerPeerId: 'peer-a',
          jobId: 'job-sync',
        );
        left.verifyChunk(
          jobId: 'job-sync',
          fromPeerId: 'peer-a',
          leaseEpoch: 1,
          now: utc(801),
          chunkId: 'chunk-0',
          bytes: payloads[0],
        );

        final right = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
        right.mergeJournal(left.journal, now: utc(802));
        final merged = right.job('job-sync')!;
        expect(merged.chunks.first.isVerifiedComplete, isTrue);
        expect(merged.remainingWork.map((c) => c.chunkId), ['chunk-1']);
      },
    );

    test('cancels a running job while keeping verified chunks', () {
      final now = utc(900);
      final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
      final payloads = [bytesOf(8, seed: 31), bytesOf(8, seed: 32)];
      final started = startKind(
        coordinator,
        kind: HandoffJobKind.asr,
        now: now,
        payloads: payloads,
        ownerPeerId: 'peer-a',
      );
      coordinator.verifyChunk(
        jobId: started.job!.jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: 1,
        now: utc(901),
        chunkId: 'chunk-0',
        bytes: payloads[0],
      );
      final canceled = coordinator.cancelJob(
        jobId: started.job!.jobId,
        now: utc(902),
      );
      expect(canceled.accepted, isTrue);
      expect(canceled.job!.status, HandoffJobStatus.canceled);
      expect(canceled.job!.chunks.first.isVerifiedComplete, isTrue);
      expect(canceled.job!.chunks[1].status, HandoffChunkStatus.canceled);
    });

    test(
      'canonical JSON round-trips coordinator state and rejects corrupt input',
      () {
        final now = utc(1000);
        final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
        final payload = bytesOf(8, seed: 41);
        startKind(
          coordinator,
          kind: HandoffJobKind.asr,
          now: now,
          payloads: [payload],
          totalStages: 1,
          ownerPeerId: 'peer-a',
          jobId: 'job-json',
        );
        coordinator.verifyChunk(
          jobId: 'job-json',
          fromPeerId: 'peer-a',
          leaseEpoch: 1,
          now: utc(1001),
          chunkId: 'chunk-0',
          bytes: payload,
        );
        final encoded = coordinator.toCanonicalJson(now: utc(1001));
        final restored = CrossDeviceHandoffCoordinator.fromCanonicalJson(
          encoded,
          now: utc(1001),
        );
        expect(restored.job('job-json')!.status, HandoffJobStatus.completed);
        expect(
          restored.job('job-json')!.chunks.single.isVerifiedComplete,
          isTrue,
        );
        expect(
          restored.toCanonicalJson(now: utc(1001)),
          coordinator.toCanonicalJson(now: utc(1001)),
        );
        expect(
          () => CrossDeviceHandoffCoordinator.fromCanonicalJson(
            '{',
            now: utc(1001),
          ),
          throwsA(isA<FormatException>()),
        );
      },
    );
  });
}
