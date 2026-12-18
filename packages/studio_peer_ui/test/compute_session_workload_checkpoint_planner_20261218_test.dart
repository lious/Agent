import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_workload_checkpoint_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';
import 'package:flutter_test/flutter_test.dart';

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

  ComputeWorkloadPartitionPlan buildThreeChunkPlan({
    String sessionId = 'sess-cp-20',
    String workloadId = 'wl-render-20',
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
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: 3000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 500000,
        maxChunks: 4,
      ),
    );
  }

  group('ComputeSessionWorkloadCheckpointPlanner (Batch 20 TDD)', () {
    test(
      'T1: captures mixed completed/pending/failed checkpoint, round-trips JSON with identical SHA-256, and resumes unfinished chunks respecting slot budgets & honesty locks',
      () {
        final plan = buildThreeChunkPlan();
        expect(plan.chunks.length, 3);

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        final c0 = plan.chunks[0];
        final c2 = plan.chunks[2];

        assembler.recordChunkSuccess(
          jobId: c0.jobId,
          startUs: c0.startUs,
          endUs: c0.endUs,
          artifactDigest: 'a' * 64,
          producedByPeerId: c0.decision.selectedPeerId,
          executedViaLocalFallback:
              c0.decision.executionMode == ComputeExecutionMode.localFallback,
        );
        assembler.recordChunkFailure(
          jobId: c2.jobId,
          failureReason: 'peer_timeout',
          failedPeerId: c2.decision.selectedPeerId,
        );
        final report = assembler.buildReport();

        final checkpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: plan,
          assemblyReport: report,
        );
        expect(
          ComputeSessionWorkloadCheckpoint.schemaId,
          'studio.computeSessionWorkloadCheckpoint.v1',
        );
        expect(checkpoint.completedChunkCount, 1);
        expect(checkpoint.pendingChunkCount, 1);
        expect(checkpoint.failedChunkCount, 1);
        expect(checkpoint.checkpointSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        expect(checkpoint.directRtcAvailable, isFalse);
        expect(checkpoint.verifiedOnLinuxOnly, isTrue);
        expect(checkpoint.sixPlatformHardwareVerified, isFalse);

        final roundTripped = ComputeSessionWorkloadCheckpoint.fromJson(
          checkpoint.toJson(),
        );
        expect(roundTripped.checkpointSha256, checkpoint.checkpointSha256);
        expect(roundTripped.chunks.length, 3);
        expect(roundTripped.chunks[0].state, ComputeChunkAssemblyState.completed);
        expect(roundTripped.chunks[0].artifactDigest, 'a' * 64);
        expect(roundTripped.chunks[1].state, ComputeChunkAssemblyState.pending);
        expect(roundTripped.chunks[2].state, ComputeChunkAssemblyState.failed);

        final resumePlan = ComputeSessionWorkloadCheckpointPlanner.planResume(
          checkpoint: roundTripped,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: <ComputePeerCapabilityProfile>[
            makePeer('peer-offline', online: false, maxConcurrentJobs: 4),
            makePeer('peer-gpl', gplBlocked: true, maxConcurrentJobs: 4),
            makePeer('peer-fresh', activeJobs: 1, maxConcurrentJobs: 2),
          ],
        );
        expect(
          ComputeSessionWorkloadResumePlan.schemaId,
          'studio.computeSessionWorkloadResumePlan.v1',
        );
        expect(resumePlan.sourceCheckpointSha256, checkpoint.checkpointSha256);
        expect(resumePlan.preservedCompletedChunkIndices, <int>[0]);
        expect(resumePlan.preservedCompletedCount, 1);
        expect(resumePlan.resumedDispatches.length, 2);
        expect(resumePlan.resumedRemoteCount, 1);
        expect(resumePlan.resumedLocalFallbackCount, 1);
        expect(resumePlan.resumedDispatches[0].chunkIndex, 1);
        expect(
          resumePlan.resumedDispatches[0].previousState,
          ComputeChunkAssemblyState.pending,
        );
        expect(
          resumePlan.resumedDispatches[0].decision.executionMode,
          ComputeExecutionMode.peerOffload,
        );
        expect(
          resumePlan.resumedDispatches[0].decision.selectedPeerId,
          'peer-fresh',
        );
        expect(resumePlan.resumedDispatches[1].chunkIndex, 2);
        expect(
          resumePlan.resumedDispatches[1].previousState,
          ComputeChunkAssemblyState.failed,
        );
        expect(
          resumePlan.resumedDispatches[1].decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
        expect(resumePlan.resumePlanSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        expect(resumePlan.directRtcAvailable, isFalse);
        expect(resumePlan.verifiedOnLinuxOnly, isTrue);
        expect(resumePlan.sixPlatformHardwareVerified, isFalse);

        final resumePlan2 = ComputeSessionWorkloadCheckpointPlanner.planResume(
          checkpoint: roundTripped,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: <ComputePeerCapabilityProfile>[
            makePeer('peer-offline', online: false, maxConcurrentJobs: 4),
            makePeer('peer-gpl', gplBlocked: true, maxConcurrentJobs: 4),
            makePeer('peer-fresh', activeJobs: 1, maxConcurrentJobs: 2),
          ],
        );
        expect(resumePlan2.resumePlanSha256, resumePlan.resumePlanSha256);
      },
    );

    test(
      'T2: all-completed checkpoint resumes idempotently with zero dispatches; standalone role forces full localFallback',
      () {
        final plan = buildThreeChunkPlan();
        final fullAssembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        for (final chunk in plan.chunks) {
          fullAssembler.recordChunkSuccess(
            jobId: chunk.jobId,
            startUs: chunk.startUs,
            endUs: chunk.endUs,
            artifactDigest: '${chunk.chunkIndex}' * 64,
            producedByPeerId: chunk.decision.selectedPeerId,
            executedViaLocalFallback:
                chunk.decision.executionMode ==
                ComputeExecutionMode.localFallback,
          );
        }
        final fullCheckpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: plan,
          assemblyReport: fullAssembler.buildReport(),
        );
        final noopResume = ComputeSessionWorkloadCheckpointPlanner.planResume(
          checkpoint: fullCheckpoint,
          localRole: ComputeSessionRole.coordinator,
          availablePeers: <ComputePeerCapabilityProfile>[
            makePeer('peer-fresh', maxConcurrentJobs: 4),
          ],
        );
        expect(noopResume.preservedCompletedChunkIndices, <int>[0, 1, 2]);
        expect(noopResume.preservedCompletedCount, 3);
        expect(noopResume.resumedDispatches, isEmpty);
        expect(noopResume.resumedRemoteCount, 0);
        expect(noopResume.resumedLocalFallbackCount, 0);
        expect(noopResume.resumePlanSha256, matches(RegExp(r'^[0-9a-f]{64}$')));

        final partialAssembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        final c0 = plan.chunks[0];
        partialAssembler.recordChunkSuccess(
          jobId: c0.jobId,
          startUs: c0.startUs,
          endUs: c0.endUs,
          artifactDigest: 'b' * 64,
          producedByPeerId: c0.decision.selectedPeerId,
          executedViaLocalFallback:
              c0.decision.executionMode == ComputeExecutionMode.localFallback,
        );
        final partialCheckpoint =
            ComputeSessionWorkloadCheckpointPlanner.capture(
              partitionPlan: plan,
              assemblyReport: partialAssembler.buildReport(),
            );
        final standaloneResume =
            ComputeSessionWorkloadCheckpointPlanner.planResume(
              checkpoint: partialCheckpoint,
              localRole: ComputeSessionRole.standalone,
              availablePeers: <ComputePeerCapabilityProfile>[
                makePeer('peer-fresh', maxConcurrentJobs: 4),
              ],
            );
        expect(standaloneResume.preservedCompletedCount, 1);
        expect(standaloneResume.resumedDispatches.length, 2);
        expect(standaloneResume.resumedRemoteCount, 0);
        expect(standaloneResume.resumedLocalFallbackCount, 2);
        for (final entry in standaloneResume.resumedDispatches) {
          expect(entry.decision.executionMode, ComputeExecutionMode.localFallback);
          expect(entry.decision.selectedPeerId, isNull);
        }
      },
    );

    test(
      'T3: fromJson fails closed on tampered digest, artifactDigest, schemaId, or forged honesty invariants',
      () {
        final plan = buildThreeChunkPlan();
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        final c0 = plan.chunks[0];
        assembler.recordChunkSuccess(
          jobId: c0.jobId,
          startUs: c0.startUs,
          endUs: c0.endUs,
          artifactDigest: 'c' * 64,
          producedByPeerId: c0.decision.selectedPeerId,
          executedViaLocalFallback:
              c0.decision.executionMode == ComputeExecutionMode.localFallback,
        );
        final checkpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: plan,
          assemblyReport: assembler.buildReport(),
        );

        final badSha = Map<String, Object?>.of(checkpoint.toJson())
          ..['checkpointSha256'] = '0' * 64;
        expect(
          () => ComputeSessionWorkloadCheckpoint.fromJson(badSha),
          throwsA(isA<FormatException>()),
        );

        final badSchema = Map<String, Object?>.of(checkpoint.toJson())
          ..['schemaId'] = 'studio.forged.v99';
        expect(
          () => ComputeSessionWorkloadCheckpoint.fromJson(badSchema),
          throwsA(isA<FormatException>()),
        );

        final forgedRtc = Map<String, Object?>.of(checkpoint.toJson())
          ..['directRtcAvailable'] = true;
        expect(
          () => ComputeSessionWorkloadCheckpoint.fromJson(forgedRtc),
          throwsA(isA<FormatException>()),
        );

        final forgedSixPlatform = Map<String, Object?>.of(checkpoint.toJson())
          ..['sixPlatformHardwareVerified'] = true;
        expect(
          () => ComputeSessionWorkloadCheckpoint.fromJson(forgedSixPlatform),
          throwsA(isA<FormatException>()),
        );

        final tamperedChunksJson = Map<String, Object?>.of(checkpoint.toJson());
        final chunksList = (tamperedChunksJson['chunks']! as List<Object?>)
            .map((e) => Map<String, Object?>.of(e! as Map<String, Object?>))
            .toList();
        chunksList[0]['artifactDigest'] = 'f' * 64;
        tamperedChunksJson['chunks'] = chunksList;
        expect(
          () => ComputeSessionWorkloadCheckpoint.fromJson(tamperedChunksJson),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'T4: fail-closed ArgumentError on mismatched artifacts and invalid peer profiles',
      () {
        final planA = buildThreeChunkPlan(sessionId: 'sess-a', workloadId: 'wl-a');
        final planB = buildThreeChunkPlan(sessionId: 'sess-b', workloadId: 'wl-b');
        final reportB = ComputeWorkloadChunkAssembler.fromPlan(planB).buildReport();

        expect(
          () => ComputeSessionWorkloadCheckpointPlanner.capture(
            partitionPlan: planA,
            assemblyReport: reportB,
          ),
          throwsArgumentError,
        );

        final reportA = ComputeWorkloadChunkAssembler.fromPlan(planA).buildReport();
        final checkpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: planA,
          assemblyReport: reportA,
        );

        expect(
          () => ComputeSessionWorkloadCheckpointPlanner.planResume(
            checkpoint: checkpoint,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: <ComputePeerCapabilityProfile>[
              makePeer('   '),
            ],
          ),
          throwsArgumentError,
        );

        expect(
          () => ComputeSessionWorkloadCheckpointPlanner.planResume(
            checkpoint: checkpoint,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: <ComputePeerCapabilityProfile>[
              makePeer('peer-dup'),
              makePeer('peer-dup'),
            ],
          ),
          throwsArgumentError,
        );

        expect(
          () => ComputeSessionWorkloadCheckpointPlanner.planResume(
            checkpoint: checkpoint,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: <ComputePeerCapabilityProfile>[
              makePeer('peer-bad', activeJobs: -1),
            ],
          ),
          throwsArgumentError,
        );

        expect(
          () => ComputeSessionWorkloadCheckpointPlanner.planResume(
            checkpoint: checkpoint,
            localRole: ComputeSessionRole.coordinator,
            availablePeers: <ComputePeerCapabilityProfile>[
              makePeer('peer-bad-max', maxConcurrentJobs: 0),
            ],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
