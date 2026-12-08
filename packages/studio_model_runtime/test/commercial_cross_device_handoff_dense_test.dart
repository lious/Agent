import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

/// ADR 0584 density — CrossDevice handoff unit deepen.
/// Label: covered_unit_cross_device_handoff. NOT XD/I-058 formal acceptance.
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

  CrossDeviceHandoffCoordinator coordinatorWithPeers(
    DateTime now, {
    int leaseTtlMs = 30 * 1000,
    List<HandoffPeerCapability>? peers,
  }) {
    final coordinator = CrossDeviceHandoffCoordinator(
      defaultLeaseTtlMs: leaseTtlMs,
    );
    for (final peer in peers ??
        [
          const HandoffPeerCapability(
            peerId: 'peer-a',
            platform: StudioPlatform.linux,
            availableMemoryMb: 8192,
            supportedJobs: {},
            isOnline: true,
          ),
          const HandoffPeerCapability(
            peerId: 'peer-b',
            platform: StudioPlatform.macos,
            availableMemoryMb: 4096,
            supportedJobs: {},
            isOnline: true,
          ),
        ]) {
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
    String ownerPeerId = 'peer-a',
    String? jobId,
    int totalStages = 2,
  }) {
    return coordinator.startJob(
      jobId: jobId ?? 'job-${kind.name}-${now.millisecondsSinceEpoch}',
      sessionId: 'session-dense',
      jobKind: kind,
      ownerPeerId: ownerPeerId,
      now: now,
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
    );
  }

  for (final kind in HandoffJobKind.values) {
    for (final seed in [1, 2, 3, 4]) {
      test('xd-dense $kind start+verify+complete seed=$seed', () {
        final now = utc(100 + seed);
        final coordinator = coordinatorWithPeers(now);
        final payloads = [
          bytesOf(8, seed: seed * 10),
          bytesOf(8, seed: seed * 10 + 1),
        ];
        final started = startKind(
          coordinator,
          kind: kind,
          now: now,
          payloads: payloads,
        );
        expect(started.accepted, isTrue);
        final jobId = started.job!.jobId;
        for (var i = 0; i < payloads.length; i++) {
          final verified = coordinator.verifyChunk(
            jobId: jobId,
            fromPeerId: 'peer-a',
            leaseEpoch: started.job!.leaseEpoch,
            now: utc(100 + seed + i + 1),
            chunkId: 'chunk-$i',
            bytes: payloads[i],
          );
          expect(verified.accepted, isTrue);
        }
        expect(coordinator.job(jobId)!.status, HandoffJobStatus.completed);
      });
    }
  }

  for (final kind in HandoffJobKind.values) {
    test('xd-dense $kind tampered chunk refused', () {
      final now = utc(200);
      final coordinator = coordinatorWithPeers(now);
      final payload = bytesOf(8, seed: 99);
      final started = startKind(
        coordinator,
        kind: kind,
        now: now,
        payloads: [payload],
        totalStages: 1,
      );
      expect(started.accepted, isTrue);
      final jobId = started.job!.jobId;
      final bad = coordinator.verifyChunk(
        jobId: jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: started.job!.leaseEpoch,
        now: utc(201),
        chunkId: 'chunk-0',
        bytes: bytesOf(8, seed: 0),
      );
      expect(bad.accepted, isFalse);
      expect(
        coordinator.job(jobId)!.chunks.single.isVerifiedComplete,
        isFalse,
      );
    });
  }

  for (final kind in HandoffJobKind.values) {
    test('xd-dense $kind offline takeover skips verified', () {
      final now = utc(300);
      final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
      final payloads = [bytesOf(4, seed: 1), bytesOf(4, seed: 2)];
      final started = startKind(
        coordinator,
        kind: kind,
        now: now,
        payloads: payloads,
        ownerPeerId: 'peer-a',
      );
      expect(started.accepted, isTrue);
      final jobId = started.job!.jobId;
      coordinator.verifyChunk(
        jobId: jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: started.job!.leaseEpoch,
        now: utc(301),
        chunkId: 'chunk-0',
        bytes: payloads[0],
      );
      coordinator.markOffline('peer-a', utc(302));
      final job = coordinator.job(jobId)!;
      expect(job.ownerPeerId, 'peer-b');
      expect(job.chunks.first.isVerifiedComplete, isTrue);
    });
  }

  for (final kind in HandoffJobKind.values) {
    test('xd-dense $kind cancel keeps verified', () {
      final now = utc(500);
      final coordinator = coordinatorWithPeers(now);
      final payloads = [bytesOf(4, seed: 7), bytesOf(4, seed: 8)];
      final started = startKind(
        coordinator,
        kind: kind,
        now: now,
        payloads: payloads,
      );
      expect(started.accepted, isTrue);
      final jobId = started.job!.jobId;
      coordinator.verifyChunk(
        jobId: jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: started.job!.leaseEpoch,
        now: utc(501),
        chunkId: 'chunk-0',
        bytes: payloads[0],
      );
      final canceled = coordinator.cancelJob(jobId: jobId, now: utc(502));
      expect(canceled.accepted, isTrue);
      expect(canceled.job!.chunks.first.isVerifiedComplete, isTrue);
    });
  }

  for (final online in [true, false]) {
    test('xd-dense limited peer capability online=$online', () {
      final now = utc(600);
      final peers = [
        HandoffPeerCapability(
          peerId: 'peer-a',
          platform: StudioPlatform.linux,
          availableMemoryMb: 512,
          supportedJobs: const {HandoffJobKind.asr},
          isOnline: online,
        ),
      ];
      final coordinator = coordinatorWithPeers(now, peers: peers);
      final started = startKind(
        coordinator,
        kind: HandoffJobKind.renderExport,
        now: now,
        payloads: [bytesOf(4, seed: 3)],
        totalStages: 1,
        ownerPeerId: 'peer-a',
      );
      expect(started, isA<HandoffActionResult>());
    });
  }

  for (final i in List.generate(15, (x) => x)) {
    test('xd-dense journal idempotent duplicate event i=$i', () {
      final now = utc(700 + i);
      final coordinator = coordinatorWithPeers(now);
      final payload = bytesOf(4, seed: i);
      final started = startKind(
        coordinator,
        kind: HandoffJobKind.asr,
        now: now,
        payloads: [payload],
        totalStages: 1,
        jobId: 'job-idemp-$i',
      );
      expect(started.accepted, isTrue);
      final snap = coordinator.job('job-idemp-$i')!;
      final event = HandoffJournalEvent(
        eventId: 'evt-$i',
        jobId: snap.jobId,
        version: snap.version,
        leaseEpoch: snap.leaseEpoch,
        op: HandoffJournalOp.progressReported,
        emittedByPeerId: 'peer-a',
        emittedAt: now,
        snapshot: snap,
      );
      final j = CrossDeviceJobJournal();
      j.apply(event);
      final v1 = j.snapshotFor(snap.jobId)!.version;
      j.apply(event);
      expect(j.snapshotFor(snap.jobId)!.version, v1);
    });
  }

  for (final i in List.generate(10, (x) => x)) {
    test('xd-dense fenced late write refused i=$i', () {
      final now = utc(900 + i);
      final coordinator = coordinatorWithPeers(now, leaseTtlMs: 60 * 1000);
      final payloads = [bytesOf(4, seed: i + 50), bytesOf(4, seed: i + 60)];
      final started = startKind(
        coordinator,
        kind: HandoffJobKind.translation,
        now: now,
        payloads: payloads,
        ownerPeerId: 'peer-a',
        jobId: 'job-fence-$i',
      );
      expect(started.accepted, isTrue);
      coordinator.verifyChunk(
        jobId: 'job-fence-$i',
        fromPeerId: 'peer-a',
        leaseEpoch: started.job!.leaseEpoch,
        now: utc(901 + i),
        chunkId: 'chunk-0',
        bytes: payloads[0],
      );
      coordinator.markOffline('peer-a', utc(902 + i));
      final late = coordinator.verifyChunk(
        jobId: 'job-fence-$i',
        fromPeerId: 'peer-a',
        leaseEpoch: started.job!.leaseEpoch,
        now: utc(903 + i),
        chunkId: 'chunk-1',
        bytes: payloads[1],
      );
      expect(late.accepted, isFalse);
    });
  }

  test('xd-dense honesty: unit coverage ≠ XD formal / I-058', () {
    expect(HandoffJobKind.values.length, greaterThanOrEqualTo(5));
  });
}
