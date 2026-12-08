import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

/// ADR 0585 — residual XD handoff unit cases (≥16).
/// covered_unit_cross_device_handoff only. NOT XD/I-058 formal.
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
    int leaseTtlMs = 60 * 1000,
  }) {
    final coordinator = CrossDeviceHandoffCoordinator(
      defaultLeaseTtlMs: leaseTtlMs,
    );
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
  }) {
    return coordinator.startJob(
      jobId: jobId ?? 'job-${kind.name}-${now.millisecondsSinceEpoch}',
      sessionId: 'session-res',
      jobKind: kind,
      ownerPeerId: ownerPeerId,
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
    test('xd-residual $kind merge journal preserves verified chunk', () {
      final now = utc(1100);
      final left = coordinatorWithPeers(now);
      final payloads = [bytesOf(6, seed: 11), bytesOf(6, seed: 12)];
      final started = startKind(
        left,
        kind: kind,
        now: now,
        payloads: payloads,
        jobId: 'job-merge-${kind.name}',
      );
      expect(started.accepted, isTrue);
      left.verifyChunk(
        jobId: started.job!.jobId,
        fromPeerId: 'peer-a',
        leaseEpoch: started.job!.leaseEpoch,
        now: utc(1101),
        chunkId: 'chunk-0',
        bytes: payloads[0],
      );
      final right = coordinatorWithPeers(now);
      right.mergeJournal(left.journal, now: utc(1102));
      final merged = right.job(started.job!.jobId)!;
      expect(merged.chunks.first.isVerifiedComplete, isTrue);
    });
  }

  for (final kind in HandoffJobKind.values) {
    test('xd-residual $kind conflicting start plan refused', () {
      final now = utc(1200);
      final coordinator = coordinatorWithPeers(now);
      final first = startKind(
        coordinator,
        kind: kind,
        now: now,
        payloads: [bytesOf(4, seed: 1), bytesOf(4, seed: 2)],
        jobId: 'job-conflict-${kind.name}',
      );
      expect(first.accepted, isTrue);
      final conflict = startKind(
        coordinator,
        kind: kind,
        now: utc(1201),
        payloads: [bytesOf(8, seed: 9)],
        jobId: 'job-conflict-${kind.name}',
      );
      expect(conflict.accepted, isFalse);
    });
  }

  for (final i in List.generate(6, (x) => x)) {
    test('xd-residual cancel then takeover refused terminal i=$i', () {
      final now = utc(1300 + i);
      final coordinator = coordinatorWithPeers(now);
      final payload = bytesOf(4, seed: i);
      final started = startKind(
        coordinator,
        kind: HandoffJobKind.asr,
        now: now,
        payloads: [payload, bytesOf(4, seed: i + 3)],
        jobId: 'job-cancel-$i',
      );
      expect(started.accepted, isTrue);
      final canceled = coordinator.cancelJob(
        jobId: 'job-cancel-$i',
        now: utc(1301 + i),
      );
      expect(canceled.accepted, isTrue);
      expect(canceled.job!.status, HandoffJobStatus.canceled);
      final takeover = coordinator.takeOver(
        jobId: 'job-cancel-$i',
        now: utc(1302 + i),
        targetPeerId: 'peer-b',
      );
      expect(takeover.accepted, isFalse);
    });
  }

  test('xd-residual honesty: unit ≠ XD formal / I-058', () {
    expect(HandoffJobKind.values, hasLength(5));
  });
}
