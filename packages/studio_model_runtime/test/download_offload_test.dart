import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  const planner = ModelDownloadPlanner();
  const verifier = ModelIntegrityVerifier();

  DateTime utc(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

  InstalledModelEntry installed(
    String id,
    int size, {
    required int usedAt,
    bool pinned = false,
    bool inUse = false,
  }) {
    return InstalledModelEntry(
      modelId: id,
      sizeBytes: size,
      lastUsedAt: utc(usedAt),
      pinned: pinned,
      inUse: inUse,
    );
  }

  List<int> bytesOf(int length, {int seed = 0}) => [
    for (var i = 0; i < length; i++) (seed + i) & 0xFF,
  ];

  ModelVariantSpec hashedVariant({
    String id = 'payload-model',
    required List<int> payload,
    int minMemoryMb = 256,
    int minDiskMb = 16,
    List<StudioPlatform>? platforms,
    List<ModelBackend>? backends,
    ModelTaskKind taskKind = ModelTaskKind.asr,
  }) {
    return testVariant(
      id: id,
      sizeBytes: payload.length,
      sha256: Sha256Hasher.hashHex(payload),
      minMemoryMb: minMemoryMb,
      minDiskMb: minDiskMb,
      platforms: platforms,
      backends: backends,
      taskKind: taskKind,
    );
  }

  group('ModelDownloadPlanner', () {
    test('splits a model into deterministic chunks with a short tail', () {
      final payload = bytesOf(10);
      final variant = hashedVariant(payload: payload);
      final plan = planner.plan(
        variant: variant,
        maxBudgetBytes: 1000,
        installed: const [],
        chunkSizeBytes: 4,
      );
      expect(plan.canProceed, isTrue);
      expect(plan.code.wireCode, 'OK');
      expect(plan.chunkSizeBytes, 4);
      expect(plan.chunks, hasLength(3));
      expect(plan.chunks[0].offsetBytes, 0);
      expect(plan.chunks[0].lengthBytes, 4);
      expect(plan.chunks[0].endExclusiveBytes, 4);
      expect(plan.chunks[1].offsetBytes, 4);
      expect(plan.chunks[1].lengthBytes, 4);
      expect(plan.chunks[2].index, 2);
      expect(plan.chunks[2].offsetBytes, 8);
      expect(plan.chunks[2].lengthBytes, 2);
      expect(plan.chunks[2].endExclusiveBytes, 10);
      expect(
        plan.chunks.every((c) => c.status == ModelDownloadChunkStatus.pending),
        isTrue,
      );
      expect(plan.remainingBytes, 10);
      expect(plan.evictionPlan.evictModelIds, isEmpty);
    });

    test('resumes by skipping legally completed chunks', () {
      final variant = hashedVariant(payload: bytesOf(10));
      final layout = ModelDownloadPlanner.splitIntoChunks(10, 4);
      final existing = [
        layout[0].copyWith(
          status: ModelDownloadChunkStatus.completed,
          receivedBytes: 4,
          etag: 'etag-0',
        ),
        layout[1].copyWith(
          status: ModelDownloadChunkStatus.downloading,
          receivedBytes: 2,
        ),
        layout[2],
      ];
      final plan = planner.plan(
        variant: variant,
        maxBudgetBytes: 1000,
        installed: const [],
        chunkSizeBytes: 4,
        existingChunks: existing,
      );
      expect(plan.canProceed, isTrue);
      expect(plan.chunks[0].isLegallyComplete, isTrue);
      expect(plan.remainingChunks.map((c) => c.index), [1, 2]);
      expect(plan.remainingBytes, 4);
      expect(plan.reasonEn, contains('skipped 1 legally completed'));
    });

    test(
      'rejects existing chunks that overflow or mismatch the model layout',
      () {
        final variant = hashedVariant(payload: bytesOf(10));
        final overflow = [
          const ModelDownloadChunk(index: 0, offsetBytes: 0, lengthBytes: 4),
          const ModelDownloadChunk(index: 1, offsetBytes: 4, lengthBytes: 8),
        ];
        final overflowPlan = planner.plan(
          variant: variant,
          maxBudgetBytes: 1000,
          installed: const [],
          chunkSizeBytes: 4,
          existingChunks: overflow,
        );
        expect(overflowPlan.canProceed, isFalse);
        expect(overflowPlan.code.wireCode, 'RESUME_MISMATCH');
        expect(overflowPlan.reasonEn, contains('does not match'));
        expect(overflowPlan.chunks, isEmpty);

        final outOfBounds = [
          const ModelDownloadChunk(index: 0, offsetBytes: 0, lengthBytes: 4),
          const ModelDownloadChunk(index: 1, offsetBytes: 4, lengthBytes: 4),
          const ModelDownloadChunk(
            index: 2,
            offsetBytes: 8,
            lengthBytes: 4, // end 12 > 10 and not the planned tail of 2
          ),
        ];
        final boundsPlan = planner.plan(
          variant: variant,
          maxBudgetBytes: 1000,
          installed: const [],
          chunkSizeBytes: 4,
          existingChunks: outOfBounds,
        );
        expect(boundsPlan.canProceed, isFalse);
        expect(boundsPlan.code.wireCode, 'RESUME_MISMATCH');

        final completedShort = [
          const ModelDownloadChunk(
            index: 0,
            offsetBytes: 0,
            lengthBytes: 4,
            status: ModelDownloadChunkStatus.completed,
            receivedBytes: 2,
          ),
          const ModelDownloadChunk(index: 1, offsetBytes: 4, lengthBytes: 4),
          const ModelDownloadChunk(index: 2, offsetBytes: 8, lengthBytes: 2),
        ];
        final illegal = planner.plan(
          variant: variant,
          maxBudgetBytes: 1000,
          installed: const [],
          chunkSizeBytes: 4,
          existingChunks: completedShort,
        );
        expect(illegal.canProceed, isFalse);
        expect(illegal.code.wireCode, 'RESUME_MISMATCH');
        expect(illegal.reasonEn, contains('marked completed'));
      },
    );

    test('asks the cache planner to evict in LRU order before downloading', () {
      final variant = hashedVariant(id: 'incoming', payload: bytesOf(200));
      final plan = planner.plan(
        variant: variant,
        maxBudgetBytes: 500,
        installed: [
          installed('zeta', 150, usedAt: 10),
          installed('alpha', 150, usedAt: 10),
          installed('mid', 150, usedAt: 5),
          installed('fresh', 150, usedAt: 20),
        ],
      );
      expect(plan.canProceed, isTrue);
      expect(plan.evictionPlan.evictModelIds, ['mid', 'alpha']);
      expect(plan.evictionPlan.freedBytes, 300);
      expect(plan.shortfallBytes, 0);
      expect(plan.reasonEn, contains('Evicting 2 model(s)'));
      expect(plan.chunks, isNotEmpty);
    });

    test('refuses a download with an exact shortfall when pinned and in-use models are protected', () {
      final variant = hashedVariant(id: 'incoming', payload: bytesOf(70));
      final valid = planner.plan(
        variant: variant,
        maxBudgetBytes: 100,
        installed: [
          installed('pinned', 50, usedAt: 1, pinned: true),
          installed('busy', 40, usedAt: 2, inUse: true),
        ],
      );
      // current=90, evictable=0, 90+70=160, shortfall=60.
      expect(valid.canProceed, isFalse);
      expect(valid.code.wireCode, 'INSUFFICIENT_BUDGET');
      expect(valid.shortfallBytes, 60);
      expect(valid.evictionPlan.shortfallBytes, 60);
      expect(valid.evictionPlan.evictModelIds, isEmpty);
      expect(valid.chunks, isEmpty);
      expect(valid.reasonZh, contains('固定'));
      expect(valid.reasonEn, contains('pinned'));
      expect(valid.reasonEn, contains('in-use'));
    });

    test(
      'computes an exact shortfall after evicting every unprotected model',
      () {
        final variant = hashedVariant(id: 'incoming', payload: bytesOf(70));
        final plan = planner.plan(
          variant: variant,
          maxBudgetBytes: 100,
          installed: [
            installed('pinned', 50, usedAt: 1, pinned: true),
            installed('free', 40, usedAt: 2),
          ],
        );
        // After evicting free: 50+70=120, shortfall=20.
        expect(plan.canProceed, isFalse);
        expect(plan.shortfallBytes, 20);
        expect(plan.evictionPlan.shortfallBytes, 20);
        expect(plan.evictionPlan.evictModelIds, isEmpty);
      },
    );

    test('rejects a non-positive chunk size and an invalid digest or size', () {
      final payload = bytesOf(8);
      final variant = hashedVariant(payload: payload);
      expect(
        planner
            .plan(
              variant: variant,
              maxBudgetBytes: 100,
              installed: const [],
              chunkSizeBytes: 0,
            )
            .code
            .wireCode,
        'INVALID_ARGUMENT',
      );
      expect(
        planner
            .plan(
              variant: testVariant(
                sizeBytes: 0,
                sha256: Sha256Hasher.hashHex([]),
              ),
              maxBudgetBytes: 100,
              installed: const [],
            )
            .canProceed,
        isFalse,
      );
      expect(
        planner
            .plan(
              variant: testVariant(sizeBytes: 8, sha256: 'abcd'),
              maxBudgetBytes: 100,
              installed: const [],
            )
            .reasonEn,
        contains('SHA-256'),
      );
    });
  });

  group('ModelIntegrityVerifier and SHA-256', () {
    test(
      'matches NIST test vectors, including streaming and the million-a digest',
      () {
        expect(
          Sha256Hasher.hashHex(const []),
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
        );
        expect(
          Sha256Hasher.hashHex('abc'.codeUnits),
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
        );
        expect(
          Sha256Hasher.hashHex(
            'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'
                .codeUnits,
          ),
          '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
        );
        expect(
          Sha256Hasher.hashHex(List<int>.filled(1000000, 0x61)),
          'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
        );
        expect(
          Sha256Hasher.hashChunksHex(['hello'.codeUnits, ' world'.codeUnits]),
          Sha256Hasher.hashHex('hello world'.codeUnits),
        );
        expect(
          Sha256Hasher.hashHex('hello world'.codeUnits),
          'b94d27b9934d3e08a52e52d7da7dabfac484efe37a5380ee9088f7ace2efcde9',
        );

        final hasher = Sha256Hasher()..add('hello'.codeUnits);
        final mid = hasher.digestHex();
        hasher.add(' world'.codeUnits);
        expect(mid, Sha256Hasher.hashHex('hello'.codeUnits));
        expect(
          hasher.digestHex(),
          Sha256Hasher.hashHex('hello world'.codeUnits),
        );
      },
    );

    test('accepts a matching digest and quarantines a mismatch', () {
      final payload = bytesOf(16, seed: 7);
      final expected = Sha256Hasher.hashHex(payload);
      final ok = verifier.verifyBytes(expectedSha256: expected, bytes: payload);
      expect(ok.isValid, isTrue);
      expect(ok.quarantineRequired, isFalse);
      expect(ok.code.wireCode, 'OK');
      expect(ok.actualSha256, expected);

      final bad = verifier.verifyBytes(
        expectedSha256: expected,
        bytes: bytesOf(16, seed: 99),
      );
      expect(bad.isValid, isFalse);
      expect(bad.quarantineRequired, isTrue);
      expect(bad.code.wireCode, 'SHA256_MISMATCH');
      expect(bad.reasonZh, contains('隔离'));
      expect(bad.reasonEn, contains('quarantined'));
      expect(bad.actualSha256, isNot(expected));

      final invalidExpected = verifier.verifyDigest(
        expectedSha256: 'NOT-A-DIGEST',
        actualSha256: expected,
      );
      expect(invalidExpected.isValid, isFalse);
      expect(invalidExpected.quarantineRequired, isFalse);
      expect(invalidExpected.code.wireCode, 'INVALID_EXPECTED_SHA256');
    });
  });

  group('ModelDownloadSession', () {
    test('pause, resume, retry, cancel and clamped progress work as a state machine', () {
      final payload = bytesOf(10);
      final variant = hashedVariant(payload: payload);
      final plan = planner.plan(
        variant: variant,
        maxBudgetBytes: 100,
        installed: const [],
        chunkSizeBytes: 4,
      );
      final session = ModelDownloadSession.fromPlan(
        sessionId: 's-pause',
        plan: plan,
      );
      expect(session.state, ModelDownloadSessionState.planned);
      session.begin();
      expect(session.state, ModelDownloadSessionState.downloading);

      session.recordChunkProgress(0, 1000);
      expect(session.chunks[0].receivedBytes, 4);
      expect(session.progress, 0.4);
      session.completeChunkWithBytes(0, payload.sublist(0, 4));

      session.failChunk(1);
      expect(session.chunks[1].status, ModelDownloadChunkStatus.failed);
      session.retryChunk(1);
      expect(session.chunks[1].status, ModelDownloadChunkStatus.pending);
      expect(session.chunks[1].retryCount, 1);
      expect(session.chunks[1].receivedBytes, 0);

      session.pause();
      expect(session.state, ModelDownloadSessionState.paused);
      expect(() => session.completeChunk(1), throwsA(isA<StateError>()));
      session.resume();
      expect(session.state, ModelDownloadSessionState.downloading);

      session.cancel();
      expect(session.state, ModelDownloadSessionState.canceled);
      expect(session.isTerminal, isTrue);
      expect(() => session.resume(), throwsA(isA<StateError>()));
    });

    test('canonical JSON round-trips a paused checkpoint and resumes it', () {
      final payload = bytesOf(10);
      final variant = hashedVariant(payload: payload);
      final plan = planner.plan(
        variant: variant,
        maxBudgetBytes: 100,
        installed: const [],
        chunkSizeBytes: 4,
      );
      final session = ModelDownloadSession.fromPlan(
        sessionId: 's-json',
        plan: plan,
      );
      session.begin();
      session.completeChunkWithBytes(0, payload.sublist(0, 4));
      session.recordChunkProgress(1, 1);
      session.pause();

      final encoded = session.toCanonicalJson();
      final restored = ModelDownloadSession.fromCanonicalJson(encoded);
      expect(restored.toCanonicalJson(), encoded);
      expect(restored.state, ModelDownloadSessionState.paused);
      expect(restored.chunks[0].isLegallyComplete, isTrue);
      expect(restored.chunks[1].receivedBytes, 1);
      expect(restored.progress, closeTo(0.5, 1e-9));

      restored.resume();
      restored.completeChunkWithBytes(1, payload.sublist(4, 8));
      restored.completeChunkWithBytes(2, payload.sublist(8, 10));
      // Chunk 0 bytes are not persisted in the checkpoint, so finalize
      // with the assembled payload after every range is complete.
      expect(restored.state, ModelDownloadSessionState.verifying);
      final verified = restored.verifyAssembledBytes(payload);
      expect(verified.isValid, isTrue);
      expect(restored.state, ModelDownloadSessionState.completed);
      expect(restored.progress, 1);
      expect(restored.verification!.isValid, isTrue);
      expect(restored.quarantineCleanupRequired, isFalse);

      expect(
        () => ModelDownloadSession.fromCanonicalJson('{not json'),
        throwsA(isA<FormatException>()),
      );
    });

    test(
      'SHA-256 failure quarantines the session and lists cleanup artifacts',
      () {
        final payload = bytesOf(10);
        final variant = hashedVariant(payload: payload);
        final plan = planner.plan(
          variant: variant,
          maxBudgetBytes: 100,
          installed: const [],
          chunkSizeBytes: 4,
        );
        final session = ModelDownloadSession.fromPlan(
          sessionId: 's-quarantine',
          plan: plan,
        );
        session.begin();
        session.completeChunk(0);
        session.completeChunk(1);
        session.completeChunk(2);
        expect(session.state, ModelDownloadSessionState.verifying);

        final result = session.verifyAssembledBytes(bytesOf(10, seed: 99));
        expect(result.isValid, isFalse);
        expect(result.quarantineRequired, isTrue);
        expect(session.state, ModelDownloadSessionState.quarantined);
        expect(session.quarantineCleanupRequired, isTrue);
        expect(session.quarantinedArtifactIds, [
          'model-download/s-quarantine',
          'model-download/s-quarantine/chunk/0',
          'model-download/s-quarantine/chunk/1',
          'model-download/s-quarantine/chunk/2',
        ]);
        expect(session.reasonEn, contains('must not be marked usable'));
        expect(
          () => session.verifyAssembledBytes(payload),
          throwsA(isA<StateError>()),
        );
      },
    );

    test('requires planned evictions to be confirmed before downloading', () {
      final variant = hashedVariant(id: 'incoming', payload: bytesOf(200));
      final plan = planner.plan(
        variant: variant,
        maxBudgetBytes: 250,
        installed: [installed('old', 200, usedAt: 1)],
        chunkSizeBytes: 100,
      );
      expect(plan.evictionPlan.evictModelIds, ['old']);
      final session = ModelDownloadSession.fromPlan(
        sessionId: 's-evict',
        plan: plan,
      );
      session.begin();
      expect(session.state, ModelDownloadSessionState.evicting);
      expect(() => session.completeChunk(0), throwsA(isA<StateError>()));
      session.confirmEviction();
      expect(session.state, ModelDownloadSessionState.downloading);
      expect(session.evictionConfirmed, isTrue);
    });
  });

  group('RemoteOffloadSessionCoordinator', () {
    late RemoteOffloadSessionCoordinator coordinator;

    setUp(() {
      coordinator = RemoteOffloadSessionCoordinator(
        defaultLeaseTtlMs: 30 * 1000,
      );
    });

    test('detects heartbeat timeout and lease expiry from an explicit now', () {
      final t0 = utc(100);
      coordinator.registerPeer(
        capability: desktopPeer(peerId: 'desk-a'),
        now: t0,
        heartbeatTtlMs: 30 * 1000,
      );
      expect(coordinator.isPeerAlive('desk-a', t0), isTrue);
      expect(coordinator.isPeerAlive('desk-a', utc(129)), isTrue);
      expect(coordinator.isPeerAlive('desk-a', utc(130)), isFalse);
      final timedOut = coordinator.peers(now: utc(130)).single;
      expect(timedOut.alive, isFalse);
      expect(timedOut.reasonEn, contains('timed out'));

      coordinator.heartbeat('desk-a', utc(130));
      expect(coordinator.isPeerAlive('desk-a', utc(130)), isTrue);

      final assigned = coordinator.submit(
        requestId: 'lease-1',
        task: ModelTaskKind.asr,
        localProfile: webDevice(),
        now: utc(130),
        leaseTtlMs: 10 * 1000,
      );
      expect(assigned.accepted, isTrue);
      expect(assigned.snapshot.status, OffloadTaskStatus.running);
      expect(assigned.snapshot.assignedPeerId, 'desk-a');

      // Heartbeat still valid until 160, but the task lease expires at 140.
      final expired = coordinator.refresh('lease-1', now: utc(140));
      expect(expired.status, isNot(OffloadTaskStatus.running));
      expect(expired.errorCode, OffloadErrorCode.leaseExpired);
      expect(expired.failedPeerId, 'desk-a');
      expect(expired.reasonEn, contains('lease'));
    });

    test(
      'selects the best peer by acceleration, then load, then memory, then id',
      () {
        final t0 = utc(1);
        coordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'peer-cpu',
            supportedBackends: const {ModelBackend.cpuInt8},
            availableMemoryMb: 32768,
          ),
          now: t0,
          externalLoad: 0,
        );
        coordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'peer-cuda-busy',
            supportedBackends: const {ModelBackend.cuda, ModelBackend.cpuInt8},
            availableMemoryMb: 16384,
          ),
          now: t0,
          externalLoad: 5,
        );
        coordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'peer-cuda-free',
            supportedBackends: const {ModelBackend.cuda, ModelBackend.cpuInt8},
            availableMemoryMb: 8192,
          ),
          now: t0,
          externalLoad: 1,
        );

        final picked = coordinator.submit(
          requestId: 'pick-1',
          task: ModelTaskKind.asr,
          localProfile: webDevice(),
          now: t0,
        );
        expect(picked.snapshot.assignedPeerId, 'peer-cuda-free');
        expect(picked.snapshot.peerBackend, ModelBackend.cuda);
        expect(
          coordinator
              .peers(now: t0)
              .firstWhere((p) => p.peerId == 'peer-cuda-free')
              .assignedCount,
          1,
        );

        final memoryCoordinator = RemoteOffloadSessionCoordinator(
          defaultLeaseTtlMs: 30,
        );
        memoryCoordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'peer-b',
            supportedBackends: const {ModelBackend.cuda, ModelBackend.cpuInt8},
            availableMemoryMb: 8192,
          ),
          now: t0,
        );
        memoryCoordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'peer-a',
            supportedBackends: const {ModelBackend.cuda, ModelBackend.cpuInt8},
            availableMemoryMb: 16384,
          ),
          now: t0,
        );
        expect(
          memoryCoordinator
              .submit(
                requestId: 'pick-mem',
                task: ModelTaskKind.asr,
                localProfile: webDevice(),
                now: t0,
              )
              .snapshot
              .assignedPeerId,
          'peer-a',
        );

        final tieCoordinator = RemoteOffloadSessionCoordinator(
          defaultLeaseTtlMs: 30,
        );
        tieCoordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'peer-b',
            supportedBackends: const {ModelBackend.cuda, ModelBackend.cpuInt8},
            availableMemoryMb: 8192,
          ),
          now: t0,
        );
        tieCoordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'peer-a',
            supportedBackends: const {ModelBackend.cuda, ModelBackend.cpuInt8},
            availableMemoryMb: 8192,
          ),
          now: t0,
        );
        expect(
          tieCoordinator
              .submit(
                requestId: 'pick-id',
                task: ModelTaskKind.asr,
                localProfile: webDevice(),
                now: t0,
              )
              .snapshot
              .assignedPeerId,
          'peer-a',
        );
      },
    );

    test(
      'filters offline, non-desktop, task-mismatched and under-resourced peers',
      () {
        final t0 = utc(5);
        coordinator.registerPeer(
          capability: desktopPeer(peerId: 'offline', isOnline: false),
          now: t0,
        );
        coordinator.registerPeer(
          capability: OnlinePeerCapability(
            peerId: 'phone',
            platform: StudioPlatform.android,
            availableMemoryMb: 8192,
            availableDiskMb: 8192,
            supportedBackends: const {ModelBackend.nnapi, ModelBackend.cpuInt8},
          ),
          now: t0,
        );
        coordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'vision-only',
            supportedTasks: const {ModelTaskKind.visionTracking},
          ),
          now: t0,
        );
        coordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'tiny-ram',
            availableMemoryMb: 1,
            availableDiskMb: 1,
            supportedBackends: const {ModelBackend.cpuInt8},
          ),
          now: t0,
        );

        final result = coordinator.submit(
          requestId: 'filtered',
          task: ModelTaskKind.asr,
          localProfile: webDevice(),
          now: t0,
        );
        expect(result.accepted, isFalse);
        expect(result.snapshot.status, OffloadTaskStatus.unavailable);
        expect(result.snapshot.errorCode, OffloadErrorCode.noEligiblePeer);
        expect(result.snapshot.decision.isAvailable, isFalse);
        expect(result.snapshot.reasonZh, contains('不可用'));
      },
    );

    test(
      'falls back to a local downgrade when the assigned peer times out',
      () {
        final t0 = utc(50);
        coordinator.registerPeer(
          capability: desktopPeer(
            peerId: 'desk-cuda',
            supportedBackends: const {ModelBackend.cuda, ModelBackend.cpuInt8},
          ),
          now: t0,
          heartbeatTtlMs: 10,
        );
        final submitted = coordinator.submit(
          requestId: 'fallback-local',
          task: ModelTaskKind.asr,
          localProfile: desktop(),
          now: t0,
        );
        expect(submitted.snapshot.status, OffloadTaskStatus.running);
        expect(submitted.snapshot.assignedPeerId, 'desk-cuda');

        final after = coordinator.refresh('fallback-local', now: utc(60));
        expect(after.status, OffloadTaskStatus.localFallback);
        expect(after.decision.availability, RouteAvailability.local);
        expect(after.decision.selectedBackend, ModelBackend.cpuInt8);
        expect(after.failedPeerId, 'desk-cuda');
        expect(after.assignedPeerId, isNull);
        expect(after.errorCode, OffloadErrorCode.peerHeartbeatTimeout);
        expect(after.reasonZh, contains('本地'));
        expect(after.reasonEn, contains('local'));
        expect(coordinator.peers(now: utc(60)).single.assignedCount, 0);
      },
    );

    test('returns an honest unavailable decision when the peer dies and local inference cannot run', () {
      final t0 = utc(70);
      coordinator.registerPeer(
        capability: desktopPeer(peerId: 'only-peer'),
        now: t0,
        heartbeatTtlMs: 10,
      );
      final submitted = coordinator.submit(
        requestId: 'fallback-none',
        task: ModelTaskKind.asr,
        localProfile: webDevice(),
        now: t0,
      );
      expect(submitted.accepted, isTrue);
      expect(submitted.snapshot.status, OffloadTaskStatus.running);

      coordinator.markOffline('only-peer', utc(71));
      final after = coordinator.snapshot('fallback-none', now: utc(71))!;
      expect(after.status, OffloadTaskStatus.unavailable);
      expect(after.decision.isAvailable, isFalse);
      expect(after.errorCode, OffloadErrorCode.peerOffline);
      expect(after.reasonZh, contains('不可用'));
      expect(after.reasonEn, contains('cannot run this task either'));
    });

    test(
      'idempotent request ids replay the snapshot and do not double-count load',
      () {
        final t0 = utc(80);
        coordinator.registerPeer(
          capability: desktopPeer(peerId: 'desk'),
          now: t0,
        );
        coordinator.submit(
          requestId: 'same-id',
          task: ModelTaskKind.asr,
          localProfile: webDevice(),
          now: t0,
        );
        final replay = coordinator.submit(
          requestId: 'same-id',
          task: ModelTaskKind.asr,
          localProfile: webDevice(),
          now: utc(81),
        );
        expect(replay.idempotentReplay, isTrue);
        expect(replay.conflict, isFalse);
        expect(replay.snapshot.requestId, 'same-id');
        expect(replay.snapshot.assignedPeerId, 'desk');
        expect(coordinator.peers(now: utc(81)).single.assignedCount, 1);

        final conflict = coordinator.submit(
          requestId: 'same-id',
          task: ModelTaskKind.visionTracking,
          localProfile: webDevice(),
          now: utc(82),
        );
        expect(conflict.accepted, isFalse);
        expect(conflict.conflict, isTrue);
        expect(conflict.snapshot.errorCode, OffloadErrorCode.requestConflict);
        expect(coordinator.peers(now: utc(82)).single.assignedCount, 1);
      },
    );

    test('cancel releases peer load and progress snapshots stay clamped', () {
      final t0 = utc(90);
      coordinator.registerPeer(
        capability: desktopPeer(peerId: 'desk'),
        now: t0,
      );
      coordinator.submit(
        requestId: 'job-a',
        task: ModelTaskKind.asr,
        localProfile: webDevice(),
        now: t0,
      );
      coordinator.submit(
        requestId: 'job-b',
        task: ModelTaskKind.asr,
        localProfile: webDevice(),
        now: t0,
      );
      expect(coordinator.peers(now: t0).single.assignedCount, 2);

      final progressed = coordinator.updateProgress('job-a', 1.8, now: utc(91));
      expect(progressed.progress, 1.0);
      final clipped = coordinator.updateProgress('job-a', -4, now: utc(91));
      expect(clipped.progress, 0.0);

      final canceled = coordinator.cancel('job-a', now: utc(92));
      expect(canceled.status, OffloadTaskStatus.canceled);
      expect(canceled.errorCode, OffloadErrorCode.canceled);
      expect(coordinator.peers(now: utc(92)).single.assignedCount, 1);
      expect(
        coordinator.cancel('job-a', now: utc(93)).status,
        OffloadTaskStatus.canceled,
      );

      final done = coordinator.complete('job-b', now: utc(94));
      expect(done.status, OffloadTaskStatus.completed);
      expect(done.progress, 1);
      expect(coordinator.peers(now: utc(94)).single.assignedCount, 0);

      final snapshots = coordinator.snapshots(now: utc(94));
      expect(snapshots.map((s) => s.requestId), ['job-a', 'job-b']);
      expect(
        canonicalJson(snapshots.first.toJson()),
        snapshots.first.toCanonicalJson(),
      );
    });
  });
}
