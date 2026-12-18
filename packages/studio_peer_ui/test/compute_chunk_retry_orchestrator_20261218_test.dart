import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_chunk_retry_orchestrator.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  const peerA = ComputePeerCapabilityProfile(
    peerId: 'peer-a',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    maxConcurrentJobs: 2,
  );
  const peerB = ComputePeerCapabilityProfile(
    peerId: 'peer-b',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    maxConcurrentJobs: 2,
  );
  const gplPeer = ComputePeerCapabilityProfile(
    peerId: 'peer-gpl',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: true,
    maxConcurrentJobs: 4,
  );

  ComputeWorkloadPartitionPlan buildThreeChunkPlan({
    ComputeSessionRole role = ComputeSessionRole.coordinator,
    List<ComputePeerCapabilityProfile> peers = const [peerA, peerB],
  }) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: 'sess-b16',
      localRole: role,
      peers: peers,
      request: const ComputeWorkloadPartitionRequest(
        workloadId: 'wl-b16',
        kind: ComputeWorkloadKind.proxyTranscode,
        totalDurationUs: 6000000,
        targetChunkDurationUs: 2000000,
        minChunkDurationUs: 1000000,
      ),
    );
  }

  group('ComputeChunkRetryOrchestrator (Batch 16 TDD)', () {
    test(
      'T1: retries only failed chunks, excludes failed peer & GPL peer, preserves completed/pending chunks, and produces deterministic JSON',
      () {
        final plan = buildThreeChunkPlan();
        expect(plan.chunks.length, 3);

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        assembler.recordChunkSuccess(
          jobId: plan.chunks[0].jobId,
          startUs: plan.chunks[0].startUs,
          endUs: plan.chunks[0].endUs,
          artifactDigest: 'sha256:chunk0-ok',
          producedByPeerId: 'peer-a',
        );
        assembler.recordChunkFailure(
          jobId: plan.chunks[1].jobId,
          failureReason: 'REMOTE_SOCKET_RESET',
          failedPeerId: 'peer-a',
        );
        final report = assembler.buildReport();

        final retryPlan1 = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: const [peerA, gplPeer, peerB],
          policy: const ComputeChunkRetryPolicy(
            maxAttemptsPerChunk: 3,
            excludeFailedPeers: true,
          ),
        );
        final retryPlan2 = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: const [peerA, gplPeer, peerB],
          policy: const ComputeChunkRetryPolicy(
            maxAttemptsPerChunk: 3,
            excludeFailedPeers: true,
          ),
        );

        expect(retryPlan1.directRtcAvailable, isFalse);
        expect(retryPlan1.verifiedOnLinuxOnly, isTrue);
        expect(retryPlan1.skippedCompletedChunkCount, 1);
        expect(retryPlan1.skippedPendingChunkCount, 1);
        expect(retryPlan1.permanentlyBlockedChunkIds, isEmpty);
        expect(retryPlan1.retryAssignments.length, 1);
        expect(retryPlan1.reassignedPeerCount, 1);
        expect(retryPlan1.localFallbackRetryCount, 0);

        final retry = retryPlan1.retryAssignments.single;
        expect(retry.chunkIndex, 1);
        expect(retry.jobId, plan.chunks[1].jobId);
        expect(retry.nextAttemptNumber, 2);
        expect(retry.previousPeerId, 'peer-a');
        expect(retry.excludedPeerIds, contains('peer-a'));
        expect(retry.previousFailureReason, 'REMOTE_SOCKET_RESET');
        expect(retry.decision.executionMode, ComputeExecutionMode.peerOffload);
        expect(retry.decision.selectedPeerId, 'peer-b');
        expect(retry.isFinalLocalFallbackEscalation, isFalse);

        expect(
          jsonEncode(retryPlan1.toJson()),
          equals(jsonEncode(retryPlan2.toJson())),
        );
      },
    );

    test(
      'T2: standalone role and exhausted peer capacity fall back deterministically to localFallback',
      () {
        final plan = buildThreeChunkPlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        assembler.recordChunkFailure(
          jobId: plan.chunks[0].jobId,
          failureReason: 'PEER_TIMEOUT',
          failedPeerId: 'peer-a',
        );
        assembler.recordChunkFailure(
          jobId: plan.chunks[1].jobId,
          failureReason: 'PEER_TIMEOUT',
          failedPeerId: 'peer-a',
        );
        final report = assembler.buildReport();

        final standalonePlan = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.standalone,
          availablePeers: const [peerA, peerB],
        );
        expect(standalonePlan.retryAssignments.length, 2);
        expect(standalonePlan.reassignedPeerCount, 0);
        expect(standalonePlan.localFallbackRetryCount, 2);
        expect(
          standalonePlan.retryAssignments.every(
            (a) =>
                a.decision.executionMode == ComputeExecutionMode.localFallback,
          ),
          isTrue,
        );

        const oneSlotPeerB = ComputePeerCapabilityProfile(
          peerId: 'peer-b',
          online: true,
          acceptsRemoteJobs: true,
          hasLgplHardwareLane: true,
          hasLgplCpuLane: true,
          maxConcurrentJobs: 1,
        );
        final capacityBoundedPlan = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: const [peerA, oneSlotPeerB],
        );
        expect(capacityBoundedPlan.retryAssignments.length, 2);
        expect(capacityBoundedPlan.reassignedPeerCount, 1);
        expect(capacityBoundedPlan.localFallbackRetryCount, 1);
        expect(
          capacityBoundedPlan.retryAssignments[0].decision.selectedPeerId,
          'peer-b',
        );
        expect(
          capacityBoundedPlan.retryAssignments[1].decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
      },
    );

    test(
      'T3: enforces maxAttemptsPerChunk gate and optional single final localFallback escalation',
      () {
        // Chunk 0 & 1 assigned to peer-a (2 slots); Chunk 2 falls back locally.
        final plan = buildThreeChunkPlan(peers: const [peerA]);
        expect(
          plan.chunks[0].decision.executionMode,
          ComputeExecutionMode.peerOffload,
        );
        expect(
          plan.chunks[2].decision.executionMode,
          ComputeExecutionMode.localFallback,
        );

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(
          plan,
          maxAttemptsPerChunk: 2,
        );
        // Chunk 0 fails twice on remote peer-a (exhausted remote attempts)
        assembler.recordChunkFailure(
          jobId: plan.chunks[0].jobId,
          failureReason: 'REMOTE_ERR_1',
          failedPeerId: 'peer-a',
        );
        assembler.recordChunkFailure(
          jobId: plan.chunks[0].jobId,
          failureReason: 'REMOTE_ERR_2',
          failedPeerId: 'peer-a',
        );
        // Chunk 2 (planned localFallback) fails twice locally (no remote peer)
        assembler.recordChunkFailure(
          jobId: plan.chunks[2].jobId,
          failureReason: 'LOCAL_ERR_1',
        );
        assembler.recordChunkFailure(
          jobId: plan.chunks[2].jobId,
          failureReason: 'LOCAL_ERR_2',
        );
        final report = assembler.buildReport();

        final strictBlocked = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: const [peerA, peerB],
          policy: const ComputeChunkRetryPolicy(
            maxAttemptsPerChunk: 2,
            fallbackToLocalOnExhausted: false,
          ),
        );
        expect(strictBlocked.retryAssignments, isEmpty);
        expect(strictBlocked.permanentlyBlockedChunkIds, [
          plan.chunks[0].jobId,
          plan.chunks[2].jobId,
        ]);

        final withEscalation = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: const [peerA, peerB],
          policy: const ComputeChunkRetryPolicy(
            maxAttemptsPerChunk: 2,
            fallbackToLocalOnExhausted: true,
          ),
        );
        expect(withEscalation.retryAssignments.length, 1);
        final escalated = withEscalation.retryAssignments.single;
        expect(escalated.jobId, plan.chunks[0].jobId);
        expect(escalated.isFinalLocalFallbackEscalation, isTrue);
        expect(
          escalated.decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
        expect(withEscalation.localFallbackRetryCount, 1);
        expect(withEscalation.permanentlyBlockedChunkIds, [
          plan.chunks[2].jobId,
        ]);
      },
    );

    test(
      'T4: fail-closed parameter validation rejects mismatched session/workload/kind, bad policy, and duplicate/invalid peers',
      () {
        final plan = buildThreeChunkPlan();
        final report = ComputeWorkloadChunkAssembler.fromPlan(
          plan,
        ).buildReport();

        final otherPlan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-other',
          localRole: ComputeSessionRole.coordinator,
          peers: const [peerA],
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wl-b16',
            kind: ComputeWorkloadKind.proxyTranscode,
            totalDurationUs: 6000000,
            targetChunkDurationUs: 2000000,
          ),
        );

        expect(
          () => ComputeChunkRetryOrchestrator.planRetries(
            partitionPlan: otherPlan,
            assemblyReport: report,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: const [peerA],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeChunkRetryOrchestrator.planRetries(
            partitionPlan: plan,
            assemblyReport: report,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: const [peerA],
            policy: const ComputeChunkRetryPolicy(maxAttemptsPerChunk: 0),
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeChunkRetryOrchestrator.planRetries(
            partitionPlan: plan,
            assemblyReport: report,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: const [peerA, peerA],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeChunkRetryOrchestrator.planRetries(
            partitionPlan: plan,
            assemblyReport: report,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: const [
              ComputePeerCapabilityProfile(
                peerId: 'peer-bad',
                online: true,
                acceptsRemoteJobs: true,
                hasLgplHardwareLane: true,
                hasLgplCpuLane: true,
                activeJobs: -1,
                maxConcurrentJobs: 1,
              ),
            ],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
