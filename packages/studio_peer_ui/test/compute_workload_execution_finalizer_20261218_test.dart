import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_chunk_retry_orchestrator.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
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

  ComputeWorkloadPartitionPlan buildPlan({
    String sessionId = 'sess-b17',
    String workloadId = 'wl-b17',
    ComputeWorkloadKind kind = ComputeWorkloadKind.proxyTranscode,
    ComputeSessionRole role = ComputeSessionRole.coordinator,
    int totalDurationUs = 6000000,
    int targetChunkDurationUs = 2000000,
  }) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: sessionId,
      localRole: role,
      peers: const [peerA, peerB],
      request: ComputeWorkloadPartitionRequest(
        workloadId: workloadId,
        kind: kind,
        totalDurationUs: totalDurationUs,
        targetChunkDurationUs: targetChunkDurationUs,
        minChunkDurationUs: 1000000,
      ),
    );
  }

  group('ComputeWorkloadExecutionFinalizer (Batch 17 TDD)', () {
    test(
      'T1: all chunks completed produces readyToCommit receipt, ordered entries, deterministic SHA-256 manifest, and honesty locks',
      () {
        final plan = buildPlan();
        expect(plan.chunks.length, 3);

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        // Out-of-order completion mixing remote peers and localFallback.
        assembler.recordChunkSuccess(
          jobId: plan.chunks[2].jobId,
          startUs: plan.chunks[2].startUs,
          endUs: plan.chunks[2].endUs,
          artifactDigest: 'sha256:chunk2-local',
          executedViaLocalFallback: true,
        );
        assembler.recordChunkSuccess(
          jobId: plan.chunks[0].jobId,
          startUs: plan.chunks[0].startUs,
          endUs: plan.chunks[0].endUs,
          artifactDigest: 'sha256:chunk0-peer-b',
          producedByPeerId: 'peer-b',
        );
        assembler.recordChunkSuccess(
          jobId: plan.chunks[1].jobId,
          startUs: plan.chunks[1].startUs,
          endUs: plan.chunks[1].endUs,
          artifactDigest: 'sha256:chunk1-peer-a',
          producedByPeerId: 'peer-a',
        );
        final report = assembler.buildReport();
        expect(report.assemblyReady, isTrue);

        final receipt1 = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: report,
        );
        final receipt2 = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: report,
        );

        expect(
          ComputeWorkloadFinalizationReceipt.schemaId,
          'studio.computeWorkloadFinalizationReceipt.v1',
        );
        expect(receipt1.status, ComputeWorkloadFinalizationStatus.readyToCommit);
        expect(receipt1.canCommitOutput, isTrue);
        expect(receipt1.directRtcAvailable, isFalse);
        expect(receipt1.verifiedOnLinuxOnly, isTrue);
        expect(receipt1.sixPlatformHardwareVerified, isFalse);
        expect(receipt1.totalChunkCount, 3);
        expect(receipt1.completedChunkCount, 3);
        expect(receipt1.failedChunkCount, 0);
        expect(receipt1.pendingChunkCount, 0);
        expect(receipt1.remoteCompletedChunkCount, 2);
        expect(receipt1.localFallbackCompletedChunkCount, 1);
        expect(receipt1.peerContributionCounts.keys.toList(), ['peer-a', 'peer-b']);
        expect(receipt1.peerContributionCounts['peer-a'], 1);
        expect(receipt1.peerContributionCounts['peer-b'], 1);
        expect(receipt1.blockingReasons, isEmpty);
        expect(receipt1.orderedEntries.map((e) => e.chunkIndex).toList(), [0, 1, 2]);
        expect(receipt1.orderedEntries[2].executedViaLocalFallback, isTrue);
        expect(receipt1.manifestSha256, isNotNull);
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(receipt1.manifestSha256!),
          isTrue,
        );
        expect(receipt1.manifestSha256, receipt2.manifestSha256);
        expect(jsonEncode(receipt1.toJson()), jsonEncode(receipt2.toJson()));
      },
    );

    test(
      'T2: pending chunks yield awaitingPending and failed chunks with valid retryPlan yield retryablePartial with null manifestSha256',
      () {
        final plan = buildPlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        assembler.recordChunkSuccess(
          jobId: plan.chunks[0].jobId,
          startUs: plan.chunks[0].startUs,
          endUs: plan.chunks[0].endUs,
          artifactDigest: 'sha256:chunk0-ok',
          producedByPeerId: 'peer-a',
        );

        final pendingReceipt = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: assembler.buildReport(),
        );
        expect(
          pendingReceipt.status,
          ComputeWorkloadFinalizationStatus.awaitingPending,
        );
        expect(pendingReceipt.canCommitOutput, isFalse);
        expect(pendingReceipt.manifestSha256, isNull);
        expect(pendingReceipt.orderedEntries, isEmpty);
        expect(pendingReceipt.pendingChunkCount, 2);
        expect(pendingReceipt.blockingReasons, isNotEmpty);

        assembler.recordChunkFailure(
          jobId: plan.chunks[1].jobId,
          failureReason: 'REMOTE_SOCKET_RESET',
          failedPeerId: 'peer-a',
        );
        final failedReport = assembler.buildReport();
        final retryPlan = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: failedReport,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: const [peerA, peerB],
          policy: const ComputeChunkRetryPolicy(
            maxAttemptsPerChunk: 3,
            excludeFailedPeers: true,
          ),
        );

        final retryableReceipt = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: failedReport,
          retryPlan: retryPlan,
        );
        expect(
          retryableReceipt.status,
          ComputeWorkloadFinalizationStatus.retryablePartial,
        );
        expect(retryableReceipt.canCommitOutput, isFalse);
        expect(retryableReceipt.manifestSha256, isNull);
        expect(retryableReceipt.scheduledRetryChunkCount, 1);
        expect(retryableReceipt.permanentlyBlockedChunkIds, isEmpty);
        expect(retryableReceipt.blockingReasons, isNotEmpty);
        expect(retryableReceipt.directRtcAvailable, isFalse);
      },
    );

    test(
      'T3: permanently blocked chunks or failed chunks without retryPlan yield blockedRequiresIntervention',
      () {
        final plan = buildPlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        assembler.recordChunkFailure(
          jobId: plan.chunks[0].jobId,
          failureReason: 'PEER_DISCONNECTED',
          failedPeerId: 'peer-a',
        );
        final report = assembler.buildReport();

        // Failed chunk without retryPlan -> blockedRequiresIntervention.
        final noRetryReceipt = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: report,
        );
        expect(
          noRetryReceipt.status,
          ComputeWorkloadFinalizationStatus.blockedRequiresIntervention,
        );
        expect(noRetryReceipt.canCommitOutput, isFalse);
        expect(noRetryReceipt.manifestSha256, isNull);
        expect(
          noRetryReceipt.blockingReasons,
          contains('FAILED_CHUNKS_WITHOUT_RETRY_PLAN'),
        );

        // Exhausted retryPlan -> permanentlyBlockedChunkIds non-empty -> blockedRequiresIntervention.
        final exhaustedRetryPlan = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: plan,
          assemblyReport: report,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: const [peerA, peerB],
          policy: const ComputeChunkRetryPolicy(
            maxAttemptsPerChunk: 1,
            excludeFailedPeers: true,
            fallbackToLocalOnExhausted: false,
          ),
        );
        expect(exhaustedRetryPlan.permanentlyBlockedChunkIds, [plan.chunks[0].jobId]);

        final blockedReceipt = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: report,
          retryPlan: exhaustedRetryPlan,
        );
        expect(
          blockedReceipt.status,
          ComputeWorkloadFinalizationStatus.blockedRequiresIntervention,
        );
        expect(blockedReceipt.canCommitOutput, isFalse);
        expect(blockedReceipt.manifestSha256, isNull);
        expect(blockedReceipt.permanentlyBlockedChunkIds, [plan.chunks[0].jobId]);
        expect(
          blockedReceipt.blockingReasons,
          contains('PERMANENTLY_BLOCKED_CHUNKS_PRESENT'),
        );
      },
    );

    test(
      'T4: fail-closed validation rejects mismatched session/workload/kind/chunk ranges, missing completed digest, contradictory assemblyReady, and mismatched retryPlan',
      () {
        final plan = buildPlan();
        final otherSessionPlan = buildPlan(sessionId: 'sess-other');
        final otherKindPlan = buildPlan(kind: ComputeWorkloadKind.renderSegment);

        final okAssembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        for (final c in plan.chunks) {
          okAssembler.recordChunkSuccess(
            jobId: c.jobId,
            startUs: c.startUs,
            endUs: c.endUs,
            artifactDigest: 'sha256:ok-${c.chunkIndex}',
            producedByPeerId: 'peer-a',
          );
        }
        final okReport = okAssembler.buildReport();

        expect(
          () => ComputeWorkloadExecutionFinalizer.finalize(
            partitionPlan: otherSessionPlan,
            assemblyReport: okReport,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeWorkloadExecutionFinalizer.finalize(
            partitionPlan: otherKindPlan,
            assemblyReport: okReport,
          ),
          throwsArgumentError,
        );

        // Missing artifactDigest on a completed chunk.
        final missingDigestReport = ComputeWorkloadAssemblyReport(
          sessionId: plan.sessionId,
          workloadId: plan.workloadId,
          kind: plan.kind,
          totalDurationUs: plan.totalDurationUs,
          completedDurationUs: plan.totalDurationUs,
          totalChunkCount: plan.chunks.length,
          completedChunkCount: plan.chunks.length,
          failedChunkCount: 0,
          pendingChunkCount: 0,
          assemblyReady: true,
          blockingReasons: const [],
          chunks: [
            for (final c in plan.chunks)
              ComputeChunkArtifactRecord(
                chunkIndex: c.chunkIndex,
                jobId: c.jobId,
                startUs: c.startUs,
                endUs: c.endUs,
                state: ComputeChunkAssemblyState.completed,
                attemptCount: 1,
                producedByPeerId: 'peer-a',
                artifactDigest: c.chunkIndex == 0 ? '   ' : 'sha256:ok',
              ),
          ],
        );
        expect(
          () => ComputeWorkloadExecutionFinalizer.finalize(
            partitionPlan: plan,
            assemblyReport: missingDigestReport,
          ),
          throwsArgumentError,
        );

        // Contradictory assemblyReady == true while pendingChunkCount > 0.
        final contradictoryReport = ComputeWorkloadAssemblyReport(
          sessionId: plan.sessionId,
          workloadId: plan.workloadId,
          kind: plan.kind,
          totalDurationUs: plan.totalDurationUs,
          completedDurationUs: 2000000,
          totalChunkCount: plan.chunks.length,
          completedChunkCount: 1,
          failedChunkCount: 0,
          pendingChunkCount: 2,
          assemblyReady: true,
          blockingReasons: const [],
          chunks: okReport.chunks,
        );
        expect(
          () => ComputeWorkloadExecutionFinalizer.finalize(
            partitionPlan: plan,
            assemblyReport: contradictoryReport,
          ),
          throwsArgumentError,
        );

        // Mismatched retryPlan role.
        final standaloneRetryPlan = ComputeChunkRetryOrchestrator.planRetries(
          partitionPlan: buildPlan(role: ComputeSessionRole.standalone),
          assemblyReport: okReport,
          localRole: ComputeSessionRole.standalone,
          availablePeers: const [],
        );
        expect(
          () => ComputeWorkloadExecutionFinalizer.finalize(
            partitionPlan: plan,
            assemblyReport: okReport,
            retryPlan: standaloneRetryPlan,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
