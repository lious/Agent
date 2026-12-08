import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

/// ADR 0587 — mega2 XD unit matrices. NOT XD/I-058 formal.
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

  CrossDeviceHandoffCoordinator coordinatorWithPeers(DateTime now) {
    final coordinator = CrossDeviceHandoffCoordinator(defaultLeaseTtlMs: 60 * 1000);
    for (final peer in [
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
      coordinator.registerPeer(capability: peer, now: now, heartbeatTtlMs: 40 * 1000);
    }
    return coordinator;
  }

  HandoffActionResult startKind(
    CrossDeviceHandoffCoordinator coordinator, {
    required HandoffJobKind kind,
    required DateTime now,
    required List<List<int>> payloads,
    String? jobId,
  }) {
    return coordinator.startJob(
      jobId: jobId ?? 'job-${kind.name}-${now.millisecondsSinceEpoch}',
      sessionId: 'session-mega2',
      jobKind: kind,
      ownerPeerId: 'peer-a',
      now: now,
      totalStages: 2,
      chunks: [
        for (var i = 0; i < payloads.length; i++)
          plannedChunk(
            id: 'chunk-$i',
            index: i,
            stage: i + 1 > 2 ? 2 : i + 1,
            payload: payloads[i],
          ),
      ],
    );
  }

  for (final kind in HandoffJobKind.values) {
    for (final seed in List.generate(20, (x) => x)) {
      test('xd-mega2 $kind verify both chunks seed=$seed', () {
        final now = utc(6000 + seed);
        final c = coordinatorWithPeers(now);
        final payloads = [bytesOf(8, seed: seed), bytesOf(8, seed: seed + 21)];
        final started = startKind(
          c,
          kind: kind,
          now: now,
          payloads: payloads,
          jobId: 'job-v2-${kind.name}-$seed',
        );
        expect(started.accepted, isTrue);
        for (var i = 0; i < payloads.length; i++) {
          c.verifyChunk(
            jobId: started.job!.jobId,
            fromPeerId: 'peer-a',
            leaseEpoch: started.job!.leaseEpoch,
            now: utc(6001 + seed + i),
            chunkId: 'chunk-$i',
            bytes: payloads[i],
          );
        }
        final job = c.job(started.job!.jobId)!;
        expect(job.chunks.every((ch) => ch.isVerifiedComplete), isTrue);
      });
    }
  }

  for (final kind in HandoffJobKind.values) {
    for (final seed in List.generate(12, (x) => x)) {
      test('xd-mega2 $kind cancel mid seed=$seed', () {
        final now = utc(7000 + seed);
        final c = coordinatorWithPeers(now);
        final started = startKind(
          c,
          kind: kind,
          now: now,
          payloads: [bytesOf(4, seed: seed), bytesOf(4, seed: seed + 2)],
          jobId: 'job-c2-${kind.name}-$seed',
        );
        expect(started.accepted, isTrue);
        c.verifyChunk(
          jobId: started.job!.jobId,
          fromPeerId: 'peer-a',
          leaseEpoch: started.job!.leaseEpoch,
          now: utc(7001 + seed),
          chunkId: 'chunk-0',
          bytes: bytesOf(4, seed: seed),
        );
        final canceled = c.cancelJob(jobId: started.job!.jobId, now: utc(7002 + seed));
        expect(canceled.accepted, isTrue);
        expect(canceled.job!.status, HandoffJobStatus.canceled);
      });
    }
  }

  test('xd-mega2 honesty unit ≠ formal', () {
    expect(HandoffJobKind.values.length, greaterThanOrEqualTo(5));
  });
}
