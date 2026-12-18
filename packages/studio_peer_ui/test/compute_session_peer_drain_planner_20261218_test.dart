import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _peer(
  String peerId, {
  bool online = true,
  bool acceptsRemoteJobs = true,
  bool gplBlocked = false,
  bool hasLgplHardwareLane = true,
  bool hasLgplCpuLane = true,
  int activeJobs = 0,
  int maxConcurrentJobs = 2,
}) {
  return ComputePeerCapabilityProfile(
    peerId: peerId,
    online: online,
    acceptsRemoteJobs: acceptsRemoteJobs,
    hasLgplHardwareLane: hasLgplHardwareLane,
    hasLgplCpuLane: hasLgplCpuLane,
    gplBlocked: gplBlocked,
    activeJobs: activeJobs,
    maxConcurrentJobs: maxConcurrentJobs,
  );
}

void main() {
  group('ComputeSessionPeerDrainPlanner (Batch 18 TDD)', () {
    test(
      'T1: explicit drain evacuates only draining peer pending chunks with slot budget, preserves completed/healthy pending, skips failed, deterministic SHA-256 & honesty locks',
      () {
        final initialPeers = <ComputePeerCapabilityProfile>[
          _peer('peer-a', maxConcurrentJobs: 3),
          _peer('peer-b', maxConcurrentJobs: 2),
        ];
        final partitionPlan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-drain-01',
          localRole: ComputeSessionRole.coordinator,
          peers: initialPeers,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wl-drain-01',
            kind: ComputeWorkloadKind.proxyTranscode,
            totalDurationUs: 5000000,
            targetChunkDurationUs: 1000000,
            minChunkDurationUs: 1000000,
          ),
        );
        expect(partitionPlan.chunks.length, 5);

        final peerAChunks = partitionPlan.chunks
            .where((c) => c.decision.selectedPeerId == 'peer-a')
            .toList();
        final peerBChunks = partitionPlan.chunks
            .where((c) => c.decision.selectedPeerId == 'peer-b')
            .toList();
        expect(peerAChunks.length, 3);
        expect(peerBChunks.length, 2);

        // peer-a: 1 completed, 2 pending; peer-b: 1 failed, 1 pending
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(partitionPlan);
        assembler.recordChunkSuccess(
          jobId: peerAChunks[0].jobId,
          startUs: peerAChunks[0].startUs,
          endUs: peerAChunks[0].endUs,
          artifactDigest: 'sha256:completed-a0',
          producedByPeerId: 'peer-a',
        );
        assembler.recordChunkFailure(
          jobId: peerBChunks[0].jobId,
          failureReason: 'temporary worker timeout',
        );
        final assemblyReport = assembler.buildReport();

        // Drain peer-a. peer-b has maxConcurrentJobs=2 and already holds 1
        // pending chunk (peerBChunks[1]), so only 1 slot remains on peer-b.
        // The 2 pending chunks on peer-a route: 1 to peer-b, 1 to localFallback.
        final plan1 = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: partitionPlan,
          assemblyReport: assemblyReport,
          availablePeers: initialPeers,
          explicitDrainPeerIds: const <String>{'peer-a'},
        );
        final plan2 = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: partitionPlan,
          assemblyReport: assemblyReport,
          availablePeers: initialPeers,
          explicitDrainPeerIds: const <String>{'peer-a'},
        );

        expect(
          ComputeSessionPeerDrainPlan.schemaId,
          'studio.computeSessionPeerDrainPlan.v1',
        );
        expect(plan1.sessionId, 'sess-drain-01');
        expect(plan1.workloadId, 'wl-drain-01');
        expect(plan1.kind, ComputeWorkloadKind.proxyTranscode);
        expect(plan1.localRole, ComputeSessionRole.coordinator);
        expect(plan1.drainedPeerIds, <String>['peer-a']);
        expect(plan1.evacuatedAssignments.length, 2);
        expect(plan1.reassignedToHealthyPeerCount, 1);
        expect(plan1.evacuatedToLocalFallbackCount, 1);
        expect(plan1.preservedCompletedChunkCount, 1);
        expect(plan1.unaffectedPendingChunkCount, 1);
        expect(plan1.skippedFailedChunkCount, 1);

        expect(plan1.evacuatedAssignments[0].sourcePeerId, 'peer-a');
        expect(
          plan1.evacuatedAssignments[0].drainReason,
          ComputePeerDrainReason.explicitDrain,
        );
        expect(
          plan1.evacuatedAssignments[0].decision.executionMode,
          ComputeExecutionMode.peerOffload,
        );
        expect(plan1.evacuatedAssignments[0].decision.selectedPeerId, 'peer-b');

        expect(plan1.evacuatedAssignments[1].sourcePeerId, 'peer-a');
        expect(
          plan1.evacuatedAssignments[1].decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
        expect(plan1.evacuatedAssignments[1].decision.selectedPeerId, isNull);

        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(plan1.planSha256),
          isTrue,
        );
        expect(plan1.planSha256, plan2.planSha256);
        expect(plan1.directRtcAvailable, isFalse);
        expect(plan1.verifiedOnLinuxOnly, isTrue);
        expect(plan1.sixPlatformHardwareVerified, isFalse);

        final json = plan1.toJson();
        expect(json['schemaId'], 'studio.computeSessionPeerDrainPlan.v1');
        expect(json['planSha256'], plan1.planSha256);
        expect(json['directRtcAvailable'], isFalse);
        expect(json['verifiedOnLinuxOnly'], isTrue);
        expect(json['sixPlatformHardwareVerified'], isFalse);
      },
    );

    test(
      'T2: auto-detects offline, not-accepting, gplBlocked, and missing peers when enabled; respects evacuateOfflineOrIneligiblePeers=false',
      () {
        final initialPeers = <ComputePeerCapabilityProfile>[
          _peer('peer-1', maxConcurrentJobs: 1),
          _peer('peer-2', maxConcurrentJobs: 1),
          _peer('peer-3', maxConcurrentJobs: 1),
          _peer('peer-4', maxConcurrentJobs: 1),
        ];
        final partitionPlan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-drain-02',
          localRole: ComputeSessionRole.coordinator,
          peers: initialPeers,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wl-drain-02',
            kind: ComputeWorkloadKind.audioWaveform,
            totalDurationUs: 4000000,
            targetChunkDurationUs: 1000000,
            minChunkDurationUs: 1000000,
          ),
        );
        final assemblyReport = ComputeWorkloadChunkAssembler.fromPlan(
          partitionPlan,
        ).buildReport();

        final updatedPeers = <ComputePeerCapabilityProfile>[
          _peer('peer-1', online: false, maxConcurrentJobs: 1),
          _peer('peer-2', acceptsRemoteJobs: false, maxConcurrentJobs: 1),
          _peer('peer-3', gplBlocked: true, maxConcurrentJobs: 1),
          _peer('peer-5', maxConcurrentJobs: 2),
        ];

        final autoPlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: partitionPlan,
          assemblyReport: assemblyReport,
          availablePeers: updatedPeers,
          evacuateOfflineOrIneligiblePeers: true,
        );

        expect(
          autoPlan.drainedPeerIds,
          <String>['peer-1', 'peer-2', 'peer-3', 'peer-4'],
        );
        expect(autoPlan.evacuatedAssignments.length, 4);
        expect(autoPlan.reassignedToHealthyPeerCount, 2);
        expect(autoPlan.evacuatedToLocalFallbackCount, 2);

        final reasonsBySource = <String, ComputePeerDrainReason>{
          for (final e in autoPlan.evacuatedAssignments)
            e.sourcePeerId: e.drainReason,
        };
        expect(reasonsBySource['peer-1'], ComputePeerDrainReason.peerOffline);
        expect(
          reasonsBySource['peer-2'],
          ComputePeerDrainReason.peerNotAcceptingJobs,
        );
        expect(
          reasonsBySource['peer-3'],
          ComputePeerDrainReason.peerGplBlocked,
        );
        expect(
          reasonsBySource['peer-4'],
          ComputePeerDrainReason.peerMissingFromSnapshot,
        );

        final optOutPlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: partitionPlan,
          assemblyReport: assemblyReport,
          availablePeers: updatedPeers,
          evacuateOfflineOrIneligiblePeers: false,
        );
        expect(optOutPlan.drainedPeerIds, isEmpty);
        expect(optOutPlan.evacuatedAssignments, isEmpty);
        expect(optOutPlan.unaffectedPendingChunkCount, 4);
      },
    );

    test(
      'T3: standalone localRoleOverride forces localFallback and healthy no-op produces empty evacuations with valid SHA-256',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-a', maxConcurrentJobs: 2),
          _peer('peer-b', maxConcurrentJobs: 2),
        ];
        final partitionPlan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-drain-03',
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wl-drain-03',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 2000000,
            targetChunkDurationUs: 1000000,
            minChunkDurationUs: 1000000,
          ),
        );
        final assemblyReport = ComputeWorkloadChunkAssembler.fromPlan(
          partitionPlan,
        ).buildReport();

        final standalonePlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: partitionPlan,
          assemblyReport: assemblyReport,
          availablePeers: peers,
          explicitDrainPeerIds: const <String>{'peer-a'},
          localRoleOverride: ComputeSessionRole.standalone,
        );
        expect(standalonePlan.localRole, ComputeSessionRole.standalone);
        expect(standalonePlan.reassignedToHealthyPeerCount, 0);
        expect(standalonePlan.evacuatedToLocalFallbackCount, 1);
        expect(
          standalonePlan.evacuatedAssignments.single.decision.executionMode,
          ComputeExecutionMode.localFallback,
        );

        final noopPlan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: partitionPlan,
          assemblyReport: assemblyReport,
          availablePeers: peers,
        );
        expect(noopPlan.drainedPeerIds, isEmpty);
        expect(noopPlan.evacuatedAssignments, isEmpty);
        expect(noopPlan.unaffectedPendingChunkCount, 2);
        expect(
          RegExp(r'^[0-9a-f]{64}$').hasMatch(noopPlan.planSha256),
          isTrue,
        );
      },
    );

    test(
      'T4: fail-closed validation rejects mismatched artifacts, blank explicit drain IDs, duplicate or invalid peers',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-a', maxConcurrentJobs: 2),
        ];
        final planA = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-a',
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wl-a',
            kind: ComputeWorkloadKind.proxyTranscode,
            totalDurationUs: 2000000,
            targetChunkDurationUs: 1000000,
            minChunkDurationUs: 1000000,
          ),
        );
        final planB = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-b',
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wl-a',
            kind: ComputeWorkloadKind.proxyTranscode,
            totalDurationUs: 2000000,
            targetChunkDurationUs: 1000000,
            minChunkDurationUs: 1000000,
          ),
        );
        final reportA = ComputeWorkloadChunkAssembler.fromPlan(
          planA,
        ).buildReport();
        final reportB = ComputeWorkloadChunkAssembler.fromPlan(
          planB,
        ).buildReport();

        expect(
          () => ComputeSessionPeerDrainPlanner.planDrain(
            partitionPlan: planA,
            assemblyReport: reportB,
            availablePeers: peers,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionPeerDrainPlanner.planDrain(
            partitionPlan: planA,
            assemblyReport: reportA,
            availablePeers: peers,
            explicitDrainPeerIds: const <String>{'   '},
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionPeerDrainPlanner.planDrain(
            partitionPlan: planA,
            assemblyReport: reportA,
            availablePeers: <ComputePeerCapabilityProfile>[
              _peer('peer-a'),
              _peer('peer-a'),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionPeerDrainPlanner.planDrain(
            partitionPlan: planA,
            assemblyReport: reportA,
            availablePeers: <ComputePeerCapabilityProfile>[
              _peer('peer-a', maxConcurrentJobs: 0),
            ],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
