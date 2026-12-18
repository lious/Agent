import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputeWorkloadPartitionPlan _samplePlan() {
  const peers = <ComputePeerCapabilityProfile>[
    ComputePeerCapabilityProfile(
      peerId: 'desktop-hw',
      online: true,
      acceptsRemoteJobs: true,
      hasLgplHardwareLane: true,
      hasLgplCpuLane: true,
      maxConcurrentJobs: 2,
    ),
  ];
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-xd10-b15',
    localRole: ComputeSessionRole.coordinator,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'proxy-cut',
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 15000000,
      targetChunkDurationUs: 5000000,
    ),
    peers: peers,
  );
}

void main() {
  group('ComputeWorkloadChunkAssembler (XD10 Batch 15 TDD)', () {
    test(
      'T1: assembles out-of-order peer & localFallback chunks into gap-free ready manifest with idempotent digest replay',
      () {
        final plan = _samplePlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);

        expect(assembler.directRtcAvailable, isFalse);
        expect(assembler.verifiedOnLinuxOnly, isTrue);

        final initial = assembler.buildReport();
        expect(initial.assemblyReady, isFalse);
        expect(initial.pendingChunkCount, 3);
        expect(initial.blockingReasons, contains('INCOMPLETE_CHUNKS_PENDING'));

        // Out-of-order completion: chunk 2 (localFallback), chunk 0 (peer), chunk 1 (peer).
        assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0002',
          startUs: 10000000,
          endUs: 15000000,
          artifactDigest: 'sha256:cccc',
          executedViaLocalFallback: true,
        );
        assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0000',
          startUs: 0,
          endUs: 5000000,
          artifactDigest: 'sha256:aaaa',
          producedByPeerId: 'desktop-hw',
        );
        assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0001',
          startUs: 5000000,
          endUs: 10000000,
          artifactDigest: 'sha256:bbbb',
          producedByPeerId: 'desktop-hw',
        );

        // Idempotent replay with exact same digest must keep state clean.
        final replayed = assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0001',
          startUs: 5000000,
          endUs: 10000000,
          artifactDigest: 'sha256:bbbb',
          producedByPeerId: 'desktop-hw',
        );
        expect(replayed.attemptCount, 1);

        final report = assembler.buildReport();
        expect(report.assemblyReady, isTrue);
        expect(report.blockingReasons, isEmpty);
        expect(report.completedChunkCount, 3);
        expect(report.failedChunkCount, 0);
        expect(report.pendingChunkCount, 0);
        expect(report.completedDurationUs, 15000000);
        expect(report.chunks.map((c) => c.chunkIndex).toList(), [0, 1, 2]);
        expect(report.chunks.first.startUs, 0);
        expect(report.chunks.last.endUs, 15000000);
        expect(report.chunks[0].endUs, report.chunks[1].startUs);
        expect(report.chunks[1].endUs, report.chunks[2].startUs);
        expect(assembler.collectRetryRequirements(), isEmpty);
      },
    );

    test(
      'T2: single chunk failure preserves completed chunks, collects minimal retry list, and turns ready after retry',
      () {
        final plan = _samplePlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(
          plan,
          maxAttemptsPerChunk: 2,
        );

        assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0000',
          startUs: 0,
          endUs: 5000000,
          artifactDigest: 'sha256:aaaa',
          producedByPeerId: 'desktop-hw',
        );
        final failed = assembler.recordChunkFailure(
          jobId: 'proxy-cut-chunk-0001',
          failureReason: 'peer disconnected mid-encode',
          failedPeerId: 'desktop-hw',
        );
        expect(failed.state, ComputeChunkAssemblyState.failed);
        expect(failed.attemptCount, 1);

        final midReport = assembler.buildReport();
        expect(midReport.assemblyReady, isFalse);
        expect(midReport.completedChunkCount, 1);
        expect(midReport.failedChunkCount, 1);
        expect(midReport.pendingChunkCount, 1);
        expect(
          midReport.blockingReasons,
          containsAll(<String>[
            'FAILED_CHUNKS_REQUIRING_RETRY',
            'INCOMPLETE_CHUNKS_PENDING',
          ]),
        );

        final retryReqs = assembler.collectRetryRequirements();
        expect(
          retryReqs.map((r) => r.jobId).toList(),
          ['proxy-cut-chunk-0001', 'proxy-cut-chunk-0002'],
        );

        // Retry chunk 1 via localFallback and complete chunk 2.
        final recovered = assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0001',
          startUs: 5000000,
          endUs: 10000000,
          artifactDigest: 'sha256:bbbb',
          executedViaLocalFallback: true,
        );
        expect(recovered.state, ComputeChunkAssemblyState.completed);
        expect(recovered.attemptCount, 2);
        expect(recovered.failureReason, isNull);

        assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0002',
          startUs: 10000000,
          endUs: 15000000,
          artifactDigest: 'sha256:cccc',
          executedViaLocalFallback: true,
        );

        final finalReport = assembler.buildReport();
        expect(finalReport.assemblyReady, isTrue);
        expect(finalReport.blockingReasons, isEmpty);
        expect(finalReport.completedDurationUs, 15000000);
      },
    );

    test(
      'T3: fail-closed negative matrix rejects bad bounds, unknown job, forged peer/fallback mix, conflicting digest, and completed regression',
      () {
        final plan = _samplePlan();
        expect(
          () => ComputeWorkloadChunkAssembler.fromPlan(
            plan,
            maxAttemptsPerChunk: 0,
          ),
          throwsArgumentError,
        );

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);

        // Unknown jobId.
        expect(
          () => assembler.recordChunkSuccess(
            jobId: 'unknown-chunk',
            startUs: 0,
            endUs: 5000000,
            artifactDigest: 'sha256:xxxx',
            producedByPeerId: 'desktop-hw',
          ),
          throwsArgumentError,
        );
        // Mismatched startUs / endUs.
        expect(
          () => assembler.recordChunkSuccess(
            jobId: 'proxy-cut-chunk-0000',
            startUs: 100,
            endUs: 5000000,
            artifactDigest: 'sha256:aaaa',
            producedByPeerId: 'desktop-hw',
          ),
          throwsArgumentError,
        );
        // Blank artifactDigest.
        expect(
          () => assembler.recordChunkSuccess(
            jobId: 'proxy-cut-chunk-0000',
            startUs: 0,
            endUs: 5000000,
            artifactDigest: '   ',
            producedByPeerId: 'desktop-hw',
          ),
          throwsArgumentError,
        );
        // Missing peerId when not localFallback.
        expect(
          () => assembler.recordChunkSuccess(
            jobId: 'proxy-cut-chunk-0000',
            startUs: 0,
            endUs: 5000000,
            artifactDigest: 'sha256:aaaa',
          ),
          throwsArgumentError,
        );
        // Non-null peerId when executedViaLocalFallback == true.
        expect(
          () => assembler.recordChunkSuccess(
            jobId: 'proxy-cut-chunk-0000',
            startUs: 0,
            endUs: 5000000,
            artifactDigest: 'sha256:aaaa',
            producedByPeerId: 'desktop-hw',
            executedViaLocalFallback: true,
          ),
          throwsArgumentError,
        );
        // Blank failureReason.
        expect(
          () => assembler.recordChunkFailure(
            jobId: 'proxy-cut-chunk-0000',
            failureReason: '  ',
          ),
          throwsArgumentError,
        );

        // Complete chunk 0, then verify conflicting digest & failure regression throw StateError.
        assembler.recordChunkSuccess(
          jobId: 'proxy-cut-chunk-0000',
          startUs: 0,
          endUs: 5000000,
          artifactDigest: 'sha256:aaaa',
          producedByPeerId: 'desktop-hw',
        );
        expect(
          () => assembler.recordChunkSuccess(
            jobId: 'proxy-cut-chunk-0000',
            startUs: 0,
            endUs: 5000000,
            artifactDigest: 'sha256:DIFFERENT',
            producedByPeerId: 'desktop-hw',
          ),
          throwsStateError,
        );
        expect(
          () => assembler.recordChunkFailure(
            jobId: 'proxy-cut-chunk-0000',
            failureReason: 'late error',
          ),
          throwsStateError,
        );
        // State stays clean after rejected calls.
        expect(assembler.buildReport().completedChunkCount, 1);
      },
    );

    test(
      'T4: integrates end-to-end with Batch 14 plan and emits deterministic toJson() with honesty invariants',
      () {
        final plan = _samplePlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        final report = assembler.buildReport();
        final jsonMap = report.toJson();

        expect(jsonMap['schema'], ComputeWorkloadAssemblyReport.schemaId);
        expect(jsonMap['schema'], 'studio.computeWorkloadAssembly.v1');
        expect(jsonMap['sessionId'], 'sess-xd10-b15');
        expect(jsonMap['workloadId'], 'proxy-cut');
        expect(jsonMap['directRtcAvailable'], isFalse);
        expect(jsonMap['verifiedOnLinuxOnly'], isTrue);
        expect(jsonEncode(report.toJson()), jsonEncode(report.toJson()));
      },
    );
  });
}
