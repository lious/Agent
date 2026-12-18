import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_audit_handoff_comparator.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  ComputePeerCapabilityProfile makePeer(
    String id, {
    int maxConcurrentJobs = 2,
  }) {
    return ComputePeerCapabilityProfile(
      peerId: id,
      online: true,
      acceptsRemoteJobs: true,
      hasLgplHardwareLane: true,
      hasLgplCpuLane: true,
      gplBlocked: false,
      activeJobs: 0,
      maxConcurrentJobs: maxConcurrentJobs,
      realDeviceVerified: false,
    );
  }

  ComputeWorkloadPartitionPlan buildPlan({
    required String sessionId,
    required String workloadId,
    ComputeWorkloadKind kind = ComputeWorkloadKind.renderSegment,
    int totalDurationUs = 2000000,
  }) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: sessionId,
      localRole: ComputeSessionRole.coordinator,
      peers: <ComputePeerCapabilityProfile>[
        makePeer('peer-a'),
        makePeer('peer-b'),
      ],
      request: ComputeWorkloadPartitionRequest(
        workloadId: workloadId,
        kind: kind,
        totalDurationUs: totalDurationUs,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 500000,
        maxChunks: 4,
      ),
    );
  }

  ComputeWorkloadFinalizationReceipt buildCompletedReceipt(
    ComputeWorkloadPartitionPlan plan, {
    String digestFill = 'a',
  }) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    for (final chunk in plan.chunks) {
      assembler.recordChunkSuccess(
        jobId: chunk.jobId,
        startUs: chunk.startUs,
        endUs: chunk.endUs,
        artifactDigest: digestFill * 64,
        producedByPeerId: chunk.decision.selectedPeerId,
        executedViaLocalFallback:
            chunk.decision.executionMode == ComputeExecutionMode.localFallback,
      );
    }
    return ComputeWorkloadExecutionFinalizer.finalize(
      partitionPlan: plan,
      assemblyReport: assembler.buildReport(),
    );
  }

  ComputeWorkloadFinalizationReceipt buildPendingReceipt(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    final first = plan.chunks.first;
    assembler.recordChunkSuccess(
      jobId: first.jobId,
      startUs: first.startUs,
      endUs: first.endUs,
      artifactDigest: 'c' * 64,
      producedByPeerId: first.decision.selectedPeerId,
      executedViaLocalFallback:
          first.decision.executionMode == ComputeExecutionMode.localFallback,
    );
    return ComputeWorkloadExecutionFinalizer.finalize(
      partitionPlan: plan,
      assemblyReport: assembler.buildReport(),
    );
  }

  ComputeWorkloadFinalizationReceipt buildBlockedReceipt(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
    final first = plan.chunks.first;
    assembler.recordChunkFailure(
      jobId: first.jobId,
      failureReason: 'permanent_codec_error',
      failedPeerId: first.decision.selectedPeerId,
    );
    return ComputeWorkloadExecutionFinalizer.finalize(
      partitionPlan: plan,
      assemblyReport: assembler.buildReport(),
    );
  }

  group('ComputeSessionAuditHandoffComparator (Batch 22 TDD)', () {
    test(
      'T1: encodes & decodes verified audit envelope with dual-digest cross-checks, honesty locks, and identical self-comparison',
      () {
        const sessionId = 'sess-handoff-22';
        final planA = buildPlan(sessionId: sessionId, workloadId: 'wl-a');
        final receiptA = buildCompletedReceipt(planA, digestFill: 'a');

        final bundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receiptA],
        );

        final envelope = ComputeSessionAuditHandoffComparator.encodeEnvelope(
          bundle,
        );
        expect(
          ComputeSessionAuditEnvelope.schemaId,
          'studio.computeSessionAuditEnvelope.v1',
        );
        expect(
          envelope.envelopeByteLength,
          utf8.encode(envelope.envelopeJson).length,
        );
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(envelope.envelopeSha256),
          isTrue,
        );
        expect(envelope.directRtcAvailable, isFalse);
        expect(envelope.verifiedOnLinuxOnly, isTrue);
        expect(envelope.sixPlatformHardwareVerified, isFalse);

        final decoded =
            ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
              envelope.envelopeJson,
              expectedEnvelopeSha256: envelope.envelopeSha256,
              expectedBundleSha256: bundle.bundleSha256,
            );
        expect(decoded.envelopeSha256, envelope.envelopeSha256);
        expect(decoded.envelopeByteLength, envelope.envelopeByteLength);
        expect(decoded.bundle.bundleSha256, bundle.bundleSha256);
        expect(decoded.directRtcAvailable, isFalse);
        expect(decoded.verifiedOnLinuxOnly, isTrue);
        expect(decoded.sixPlatformHardwareVerified, isFalse);

        final selfDiff = ComputeSessionAuditHandoffComparator.compare(
          baseline: bundle,
          candidate: decoded.bundle,
        );
        expect(
          ComputeSessionAuditHandoffComparison.schemaId,
          'studio.computeSessionAuditHandoffComparison.v1',
        );
        expect(selfDiff.identical, isTrue);
        expect(selfDiff.isMonotonicSafe, isTrue);
        expect(selfDiff.addedWorkloadIds, isEmpty);
        expect(selfDiff.removedWorkloadIds, isEmpty);
        expect(selfDiff.progressedWorkloadIds, isEmpty);
        expect(selfDiff.regressedWorkloadIds, isEmpty);
        expect(selfDiff.manifestDigestDriftWorkloadIds, isEmpty);
        expect(selfDiff.deltaReadyWorkloadCount, 0);
        expect(selfDiff.deltaBlockedWorkloadCount, 0);
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(selfDiff.comparisonSha256),
          isTrue,
        );
        expect(selfDiff.directRtcAvailable, isFalse);
        expect(selfDiff.verifiedOnLinuxOnly, isTrue);
        expect(selfDiff.sixPlatformHardwareVerified, isFalse);
      },
    );

    test(
      'T2: detects monotonic safe progression as well as dropped workloads, regressions, and sealed manifestSha256 drift',
      () {
        const sessionId = 'sess-handoff-diff';
        final planA = buildPlan(sessionId: sessionId, workloadId: 'wl-a');
        final planB = buildPlan(sessionId: sessionId, workloadId: 'wl-b');
        final planC = buildPlan(sessionId: sessionId, workloadId: 'wl-c');

        // Safe monotonic progression: wl-a pending -> completed, wl-b added completed.
        final baselineInProgress = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            buildPendingReceipt(planA),
          ],
        );
        final candidateReady = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            buildCompletedReceipt(planA, digestFill: 'a'),
            buildCompletedReceipt(planB, digestFill: 'b'),
          ],
        );

        final safeDiff = ComputeSessionAuditHandoffComparator.compare(
          baseline: baselineInProgress,
          candidate: candidateReady,
        );
        expect(safeDiff.identical, isFalse);
        expect(safeDiff.isMonotonicSafe, isTrue);
        expect(safeDiff.addedWorkloadIds, <String>['wl-b']);
        expect(safeDiff.progressedWorkloadIds, <String>['wl-a']);
        expect(safeDiff.removedWorkloadIds, isEmpty);
        expect(safeDiff.regressedWorkloadIds, isEmpty);
        expect(safeDiff.manifestDigestDriftWorkloadIds, isEmpty);
        expect(safeDiff.deltaReadyWorkloadCount, 2);
        expect(safeDiff.deltaBlockedWorkloadCount, 0);

        // Unsafe handoff:
        // - wl-a sealed manifestSha256 drifts (digestFill 'a' -> 'd')
        // - wl-b dropped
        // - wl-c regresses from readyToCommit -> blockedRequiresIntervention
        final baselineMulti = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            buildCompletedReceipt(planA, digestFill: 'a'),
            buildCompletedReceipt(planB, digestFill: 'b'),
            buildCompletedReceipt(planC, digestFill: 'c'),
          ],
        );
        final candidateUnsafe = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            buildCompletedReceipt(planA, digestFill: 'd'),
            buildBlockedReceipt(planC),
          ],
        );

        final unsafeDiff = ComputeSessionAuditHandoffComparator.compare(
          baseline: baselineMulti,
          candidate: candidateUnsafe,
        );
        expect(unsafeDiff.identical, isFalse);
        expect(unsafeDiff.isMonotonicSafe, isFalse);
        expect(unsafeDiff.removedWorkloadIds, <String>['wl-b']);
        expect(unsafeDiff.regressedWorkloadIds, <String>['wl-c']);
        expect(unsafeDiff.manifestDigestDriftWorkloadIds, <String>['wl-a']);
        expect(unsafeDiff.deltaReadyWorkloadCount, -2);
        expect(unsafeDiff.deltaBlockedWorkloadCount, 1);
      },
    );

    test(
      'T3: fails closed on encoding tampered bundle (ArgumentError) and decoding tampered/forged envelope JSON (FormatException)',
      () {
        const sessionId = 'sess-handoff-tamper';
        final plan = buildPlan(sessionId: sessionId, workloadId: 'wl-1');
        final receipt = buildCompletedReceipt(plan);
        final bundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
        );

        final tamperedBundle = ComputeSessionAuditBundle(
          sessionId: bundle.sessionId,
          auditStatus: bundle.auditStatus,
          scheduleSha256: bundle.scheduleSha256,
          workloadSummaries: bundle.workloadSummaries,
          drainPlanSha256List: bundle.drainPlanSha256List,
          checkpointSha256List: bundle.checkpointSha256List,
          resumePlanSha256List: bundle.resumePlanSha256List,
          totalWorkloadCount: bundle.totalWorkloadCount,
          readyWorkloadCount: bundle.readyWorkloadCount,
          blockedWorkloadCount: bundle.blockedWorkloadCount,
          totalRemoteCompletedChunks: bundle.totalRemoteCompletedChunks,
          totalLocalFallbackCompletedChunks:
              bundle.totalLocalFallbackCompletedChunks,
          totalDrainedPeerCount: bundle.totalDrainedPeerCount,
          totalResumedChunkCount: bundle.totalResumedChunkCount,
          bundleSha256: '0' * 64,
        );
        expect(
          () => ComputeSessionAuditHandoffComparator.encodeEnvelope(
            tamperedBundle,
          ),
          throwsArgumentError,
        );

        final envelope = ComputeSessionAuditHandoffComparator.encodeEnvelope(
          bundle,
        );

        expect(
          () => ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
            '{not valid json',
          ),
          throwsFormatException,
        );
        expect(
          () => ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
            envelope.envelopeJson,
            expectedEnvelopeSha256: 'f' * 64,
          ),
          throwsFormatException,
        );
        expect(
          () => ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
            envelope.envelopeJson,
            expectedBundleSha256: 'e' * 64,
          ),
          throwsFormatException,
        );

        final parsed = jsonDecode(envelope.envelopeJson) as Map<String, dynamic>;
        final forgedSchema = Map<String, Object?>.from(parsed)
          ..['schema'] = 'studio.fake.v1';
        expect(
          () => ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
            jsonEncode(forgedSchema),
          ),
          throwsFormatException,
        );

        final forgedRtc = Map<String, Object?>.from(parsed)
          ..['directRtcAvailable'] = true;
        expect(
          () => ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
            jsonEncode(forgedRtc),
          ),
          throwsFormatException,
        );

        final tamperedInner = Map<String, Object?>.from(parsed);
        final innerBundle = Map<String, Object?>.from(
          parsed['bundle'] as Map<String, dynamic>,
        )..['bundleSha256'] = '1' * 64;
        tamperedInner['bundle'] = innerBundle;
        expect(
          () => ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
            jsonEncode(tamperedInner),
          ),
          throwsFormatException,
        );
      },
    );

    test(
      'T4: compare() fails closed with ArgumentError on cross-session bundles or tampered baseline/candidate',
      () {
        final planA = buildPlan(sessionId: 'sess-a', workloadId: 'wl-a');
        final planB = buildPlan(sessionId: 'sess-b', workloadId: 'wl-b');

        final bundleA = ComputeSessionAuditBundleBuilder.build(
          sessionId: 'sess-a',
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            buildCompletedReceipt(planA),
          ],
        );
        final bundleB = ComputeSessionAuditBundleBuilder.build(
          sessionId: 'sess-b',
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            buildCompletedReceipt(planB),
          ],
        );

        expect(
          () => ComputeSessionAuditHandoffComparator.compare(
            baseline: bundleA,
            candidate: bundleB,
          ),
          throwsArgumentError,
        );

        final tamperedA = ComputeSessionAuditBundle(
          sessionId: bundleA.sessionId,
          auditStatus: bundleA.auditStatus,
          scheduleSha256: bundleA.scheduleSha256,
          workloadSummaries: bundleA.workloadSummaries,
          drainPlanSha256List: bundleA.drainPlanSha256List,
          checkpointSha256List: bundleA.checkpointSha256List,
          resumePlanSha256List: bundleA.resumePlanSha256List,
          totalWorkloadCount: bundleA.totalWorkloadCount,
          readyWorkloadCount: bundleA.readyWorkloadCount,
          blockedWorkloadCount: bundleA.blockedWorkloadCount,
          totalRemoteCompletedChunks: bundleA.totalRemoteCompletedChunks,
          totalLocalFallbackCompletedChunks:
              bundleA.totalLocalFallbackCompletedChunks,
          totalDrainedPeerCount: bundleA.totalDrainedPeerCount,
          totalResumedChunkCount: bundleA.totalResumedChunkCount,
          bundleSha256: '2' * 64,
        );
        expect(
          () => ComputeSessionAuditHandoffComparator.compare(
            baseline: tamperedA,
            candidate: bundleA,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionAuditHandoffComparator.compare(
            baseline: bundleA,
            candidate: tamperedA,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
