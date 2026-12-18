import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_session_workload_checkpoint_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  ComputePeerCapabilityProfile makePeer(
    String id, {
    bool online = true,
    bool acceptsRemoteJobs = true,
    bool hasLgplHardwareLane = true,
    bool hasLgplCpuLane = true,
    bool gplBlocked = false,
    int activeJobs = 0,
    int maxConcurrentJobs = 2,
  }) {
    return ComputePeerCapabilityProfile(
      peerId: id,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      hasLgplHardwareLane: hasLgplHardwareLane,
      hasLgplCpuLane: hasLgplCpuLane,
      gplBlocked: gplBlocked,
      activeJobs: activeJobs,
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
        makePeer('peer-a', maxConcurrentJobs: 2),
        makePeer('peer-b', maxConcurrentJobs: 2),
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

  group('ComputeSessionAuditBundleBuilder (Batch 21 TDD)', () {
    test(
      'T1: aggregates Batch 17-20 artifacts into allReadyToCommit bundle, round-trips JSON, and verifies cleanly with honesty locks',
      () {
        const sessionId = 'sess-audit-21';
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 2),
          makePeer('peer-b', maxConcurrentJobs: 2),
        ];

        final schedule = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          workloads: <ComputePrioritizedWorkloadSpec>[
            ComputePrioritizedWorkloadSpec(
              priority: ComputeWorkloadPriority.high,
              submissionOrder: 0,
              request: const ComputeWorkloadPartitionRequest(
                workloadId: 'wl-b-render',
                kind: ComputeWorkloadKind.renderSegment,
                totalDurationUs: 2000000,
                targetChunkDurationUs: 1000000,
                minChunkDurationUs: 500000,
                maxChunks: 4,
              ),
            ),
            ComputePrioritizedWorkloadSpec(
              priority: ComputeWorkloadPriority.normal,
              submissionOrder: 1,
              request: const ComputeWorkloadPartitionRequest(
                workloadId: 'wl-a-proxy',
                kind: ComputeWorkloadKind.proxyTranscode,
                totalDurationUs: 2000000,
                targetChunkDurationUs: 1000000,
                minChunkDurationUs: 500000,
                maxChunks: 4,
              ),
            ),
          ],
        );

        final planB = schedule.scheduledWorkloads[0].partitionPlan;
        final planA = schedule.scheduledWorkloads[1].partitionPlan;

        final receiptB = buildCompletedReceipt(planB, digestFill: 'b');
        final receiptA = buildCompletedReceipt(planA, digestFill: 'a');

        final partialAssembler = ComputeWorkloadChunkAssembler.fromPlan(planB);
        final c0 = planB.chunks.first;
        partialAssembler.recordChunkSuccess(
          jobId: c0.jobId,
          startUs: c0.startUs,
          endUs: c0.endUs,
          artifactDigest: 'b' * 64,
          producedByPeerId: c0.decision.selectedPeerId,
          executedViaLocalFallback:
              c0.decision.executionMode == ComputeExecutionMode.localFallback,
        );
        final partialReport = partialAssembler.buildReport();

        final drainPlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: planB,
          assemblyReport: partialReport,
          availablePeers: peers,
          explicitDrainPeerIds: const <String>{'peer-b'},
        );

        final checkpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: planB,
          assemblyReport: partialReport,
        );
        final resumePlan = ComputeSessionWorkloadCheckpointPlanner.planResume(
          checkpoint: checkpoint,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: peers,
        );

        final bundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          multiWorkloadSchedule: schedule,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            receiptB,
            receiptA,
          ],
          drainPlans: <ComputeSessionPeerDrainPlan>[drainPlan],
          checkpoints: <ComputeSessionWorkloadCheckpoint>[checkpoint],
          resumePlans: <ComputeSessionWorkloadResumePlan>[resumePlan],
        );

        expect(
          ComputeSessionAuditBundle.schemaId,
          'studio.computeSessionAuditBundle.v1',
        );
        expect(bundle.sessionId, sessionId);
        expect(bundle.auditStatus, ComputeSessionAuditStatus.allReadyToCommit);
        expect(bundle.scheduleSha256, schedule.scheduleSha256);
        expect(
          bundle.workloadSummaries.map((s) => s.workloadId).toList(),
          <String>['wl-a-proxy', 'wl-b-render'],
        );
        expect(bundle.totalWorkloadCount, 2);
        expect(bundle.readyWorkloadCount, 2);
        expect(bundle.blockedWorkloadCount, 0);
        expect(
          bundle.totalRemoteCompletedChunks,
          receiptA.remoteCompletedChunkCount +
              receiptB.remoteCompletedChunkCount,
        );
        expect(
          bundle.totalLocalFallbackCompletedChunks,
          receiptA.localFallbackCompletedChunkCount +
              receiptB.localFallbackCompletedChunkCount,
        );
        expect(bundle.totalDrainedPeerCount, drainPlan.drainedPeerIds.length);
        expect(
          bundle.totalResumedChunkCount,
          resumePlan.resumedRemoteCount + resumePlan.resumedLocalFallbackCount,
        );
        expect(bundle.drainPlanSha256List, <String>[drainPlan.planSha256]);
        expect(bundle.checkpointSha256List, <String>[
          checkpoint.checkpointSha256,
        ]);
        expect(bundle.resumePlanSha256List, <String>[
          resumePlan.resumePlanSha256,
        ]);
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(bundle.bundleSha256), isTrue);

        // Non-dismissible honesty locks.
        expect(bundle.directRtcAvailable, isFalse);
        expect(bundle.verifiedOnLinuxOnly, isTrue);
        expect(bundle.sixPlatformHardwareVerified, isFalse);

        // JSON round-trip and stateless verification.
        final roundTripped = ComputeSessionAuditBundle.fromJson(
          bundle.toJson(),
        );
        expect(roundTripped.bundleSha256, bundle.bundleSha256);
        expect(roundTripped.toJson(), bundle.toJson());

        final verification = ComputeSessionAuditBundleBuilder.verify(
          roundTripped,
        );
        expect(
          ComputeSessionAuditVerificationResult.schemaId,
          'studio.computeSessionAuditVerification.v1',
        );
        expect(verification.valid, isTrue);
        expect(verification.expectedBundleSha256, bundle.bundleSha256);
        expect(verification.mismatchReasons, isEmpty);
      },
    );

    test(
      'T2: classifies inProgressOrRetryable and blockedRequiresIntervention deterministically regardless of input order',
      () {
        const sessionId = 'sess-audit-status';
        final plan1 = buildPlan(sessionId: sessionId, workloadId: 'wl-1');
        final plan2 = buildPlan(sessionId: sessionId, workloadId: 'wl-2');
        final plan3 = buildPlan(sessionId: sessionId, workloadId: 'wl-3');

        final ready = buildCompletedReceipt(plan1);
        final pending = buildPendingReceipt(plan2);
        final blocked = buildBlockedReceipt(plan3);

        final inProgressA = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            pending,
            ready,
          ],
        );
        final inProgressB = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            ready,
            pending,
          ],
        );
        expect(
          inProgressA.auditStatus,
          ComputeSessionAuditStatus.inProgressOrRetryable,
        );
        expect(inProgressA.readyWorkloadCount, 1);
        expect(inProgressA.blockedWorkloadCount, 0);
        expect(inProgressA.bundleSha256, inProgressB.bundleSha256);

        final blockedBundleA = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            blocked,
            pending,
            ready,
          ],
        );
        final blockedBundleB = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            ready,
            blocked,
            pending,
          ],
        );
        expect(
          blockedBundleA.auditStatus,
          ComputeSessionAuditStatus.blockedRequiresIntervention,
        );
        expect(blockedBundleA.blockedWorkloadCount, 1);
        expect(blockedBundleA.readyWorkloadCount, 1);
        expect(blockedBundleA.bundleSha256, blockedBundleB.bundleSha256);
      },
    );

    test(
      'T3: fails closed on tampered JSON (digest, schema, honesty locks) and detects tampered object via verify()',
      () {
        const sessionId = 'sess-audit-tamper';
        final plan = buildPlan(sessionId: sessionId, workloadId: 'wl-1');
        final receipt = buildCompletedReceipt(plan);

        final bundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: sessionId,
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
        );

        final tamperedSha = Map<String, Object?>.from(bundle.toJson())
          ..['bundleSha256'] = '0' * 64;
        expect(
          () => ComputeSessionAuditBundle.fromJson(tamperedSha),
          throwsFormatException,
        );

        final tamperedSchema = Map<String, Object?>.from(bundle.toJson())
          ..['schema'] = 'studio.fake.v999';
        expect(
          () => ComputeSessionAuditBundle.fromJson(tamperedSchema),
          throwsFormatException,
        );

        final forgedRtc = Map<String, Object?>.from(bundle.toJson())
          ..['directRtcAvailable'] = true;
        expect(
          () => ComputeSessionAuditBundle.fromJson(forgedRtc),
          throwsFormatException,
        );

        final forgedSixPlatform = Map<String, Object?>.from(bundle.toJson())
          ..['sixPlatformHardwareVerified'] = true;
        expect(
          () => ComputeSessionAuditBundle.fromJson(forgedSixPlatform),
          throwsFormatException,
        );

        final tamperedObj = ComputeSessionAuditBundle(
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
          bundleSha256: 'f' * 64,
        );
        final verifyRes = ComputeSessionAuditBundleBuilder.verify(tamperedObj);
        expect(verifyRes.valid, isFalse);
        expect(verifyRes.expectedBundleSha256, bundle.bundleSha256);
        expect(verifyRes.mismatchReasons, contains('BUNDLE_SHA256_MISMATCH'));
      },
    );

    test(
      'T4: fails closed with ArgumentError on blank sessionId, empty receipts, duplicate workloadId, or cross-session artifacts',
      () {
        const sessionId = 'sess-audit-guard';
        final plan = buildPlan(sessionId: sessionId, workloadId: 'wl-1');
        final receipt = buildCompletedReceipt(plan);

        final foreignPlan = buildPlan(
          sessionId: 'sess-other',
          workloadId: 'wl-foreign',
        );
        final foreignReceipt = buildCompletedReceipt(foreignPlan);

        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: '   ',
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: const <ComputeWorkloadFinalizationReceipt>[],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
              receipt,
              receipt,
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
              receipt,
              foreignReceipt,
            ],
          ),
          throwsArgumentError,
        );

        final foreignSchedule = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: 'sess-other',
          localRole: ComputeSessionRole.coordinator,
          peers: <ComputePeerCapabilityProfile>[makePeer('peer-a')],
          workloads: const <ComputePrioritizedWorkloadSpec>[
            ComputePrioritizedWorkloadSpec(
              priority: ComputeWorkloadPriority.normal,
              submissionOrder: 0,
              request: ComputeWorkloadPartitionRequest(
                workloadId: 'wl-foreign',
                kind: ComputeWorkloadKind.renderSegment,
                totalDurationUs: 1000000,
                targetChunkDurationUs: 1000000,
                minChunkDurationUs: 500000,
                maxChunks: 2,
              ),
            ),
          ],
        );
        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            multiWorkloadSchedule: foreignSchedule,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
          ),
          throwsArgumentError,
        );

        final foreignAssembler = ComputeWorkloadChunkAssembler.fromPlan(
          foreignPlan,
        );
        final foreignReport = foreignAssembler.buildReport();
        final foreignDrain = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: foreignPlan,
          assemblyReport: foreignReport,
          availablePeers: <ComputePeerCapabilityProfile>[makePeer('peer-a')],
          explicitDrainPeerIds: const <String>{'peer-a'},
        );
        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
            drainPlans: <ComputeSessionPeerDrainPlan>[foreignDrain],
          ),
          throwsArgumentError,
        );

        final foreignCheckpoint =
            ComputeSessionWorkloadCheckpointPlanner.capture(
              partitionPlan: foreignPlan,
              assemblyReport: foreignReport,
            );
        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
            checkpoints: <ComputeSessionWorkloadCheckpoint>[foreignCheckpoint],
          ),
          throwsArgumentError,
        );

        final foreignResume =
            ComputeSessionWorkloadCheckpointPlanner.planResume(
              checkpoint: foreignCheckpoint,
              localRole: ComputeSessionRole.coordinator,
              availablePeers: <ComputePeerCapabilityProfile>[makePeer('peer-a')],
            );
        expect(
          () => ComputeSessionAuditBundleBuilder.build(
            sessionId: sessionId,
            finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
            resumePlans: <ComputeSessionWorkloadResumePlan>[foreignResume],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
