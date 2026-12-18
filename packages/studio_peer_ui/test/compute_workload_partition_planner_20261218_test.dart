import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  group('ComputeWorkloadPartitionPlanner (XD10 Batch 14 TDD)', () {
    test(
      'T1: partitions timeline gap-free, merges short tail, balances LGPL peers, skips GPL peer, falls back overflow',
      () {
        const peers = <ComputePeerCapabilityProfile>[
          ComputePeerCapabilityProfile(
            peerId: 'gpl-desktop',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            gplBlocked: true,
            maxConcurrentJobs: 4,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'desktop-hw',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            maxConcurrentJobs: 2,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'laptop-cpu',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: false,
            hasLgplCpuLane: true,
            maxConcurrentJobs: 1,
          ),
        ];

        // 40.5s total, 10s target, 1s min -> 4 chunks: [0,10s), [10s,20s), [20s,30s), [30s,40.5s)
        // Wait: 500ms tail < 1s minChunkDurationUs, so tail merges into chunk 3.
        final plan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-xd10-b14',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'proxy-reel',
            kind: ComputeWorkloadKind.proxyTranscode,
            totalDurationUs: 40500000,
            targetChunkDurationUs: 10000000,
            minChunkDurationUs: 1000000,
          ),
          peers: peers,
        );

        expect(plan.directRtcAvailable, isFalse);
        expect(plan.verifiedOnLinuxOnly, isTrue);
        expect(plan.totalDurationUs, 40500000);
        expect(plan.coveredDurationUs, 40500000);
        expect(plan.chunks.length, 4);

        // Microsecond gap-free / overlap-free coverage invariant.
        expect(plan.chunks.first.startUs, 0);
        expect(plan.chunks.last.endUs, 40500000);
        expect(plan.chunks[3].startUs, 30000000);
        expect(plan.chunks[3].durationUs, 10500000);
        for (var i = 0; i < plan.chunks.length; i++) {
          expect(plan.chunks[i].chunkIndex, i);
          expect(
            plan.chunks[i].jobId,
            'proxy-reel-chunk-${i.toString().padLeft(4, '0')}',
          );
          if (i > 0) {
            expect(plan.chunks[i - 1].endUs, plan.chunks[i].startUs);
          }
        }

        // Slot balance & GPL guard: 2 on desktop-hw, 1 on laptop-cpu, 1 localFallback.
        expect(plan.peerOffloadChunkCount, 3);
        expect(plan.localFallbackChunkCount, 1);
        final selectedPeers = [
          for (final c in plan.chunks) c.decision.selectedPeerId,
        ];
        expect(selectedPeers, isNot(contains('gpl-desktop')));
        expect(
          selectedPeers.where((id) => id == 'desktop-hw').length,
          2,
        );
        expect(
          selectedPeers.where((id) => id == 'laptop-cpu').length,
          1,
        );
        expect(
          plan.chunks.last.decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
      },
    );

    test(
      'T2: expands chunk step to honor maxChunks and forces full localFallback in standalone role',
      () {
        const peers = <ComputePeerCapabilityProfile>[
          ComputePeerCapabilityProfile(
            peerId: 'desktop-hw',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            maxConcurrentJobs: 8,
          ),
        ];

        // 100s total with 1s target would be 100 chunks, but maxChunks=4 forces step expansion.
        final plan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-standalone',
          localRole: ComputeSessionRole.standalone,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wave-long',
            kind: ComputeWorkloadKind.audioWaveform,
            totalDurationUs: 100000000,
            targetChunkDurationUs: 1000000,
            minChunkDurationUs: 500000,
            maxChunks: 4,
          ),
          peers: peers,
        );

        expect(plan.chunks.length, lessThanOrEqualTo(4));
        expect(plan.chunks.length, 4);
        expect(plan.chunks.first.startUs, 0);
        expect(plan.chunks.last.endUs, 100000000);
        expect(plan.coveredDurationUs, 100000000);
        expect(plan.peerOffloadChunkCount, 0);
        expect(plan.localFallbackChunkCount, 4);
        for (final c in plan.chunks) {
          expect(c.decision.executionMode, ComputeExecutionMode.localFallback);
          expect(c.decision.fallbackCode, ComputeFallbackCode.standaloneRole);
        }
      },
    );

    test('T3: fail-closed parameter validation matrix throws ArgumentError', () {
      const validRequest = ComputeWorkloadPartitionRequest(
        workloadId: 'seg-1',
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: 10000000,
        targetChunkDurationUs: 5000000,
      );

      expect(
        () => ComputeWorkloadPartitionPlanner.plan(
          sessionId: '   ',
          localRole: ComputeSessionRole.coordinator,
          request: validRequest,
          peers: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-1',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: '  ',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 10000000,
            targetChunkDurationUs: 5000000,
          ),
          peers: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-1',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'seg-1',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 0,
            targetChunkDurationUs: 5000000,
          ),
          peers: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-1',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'seg-1',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 10000000,
            targetChunkDurationUs: 0,
          ),
          peers: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-1',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'seg-1',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 10000000,
            targetChunkDurationUs: 5000000,
            minChunkDurationUs: 0,
          ),
          peers: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-1',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'seg-1',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 10000000,
            targetChunkDurationUs: 5000000,
            minChunkDurationUs: 6000000,
          ),
          peers: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-1',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'seg-1',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 10000000,
            targetChunkDurationUs: 5000000,
            maxChunks: 0,
          ),
          peers: const [],
        ),
        throwsArgumentError,
      );
    });

    test(
      'T4: integrates with ComputeSessionCoordinator.submitJobs and emits deterministic toJson()',
      () {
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

        final plan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-coord',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'render-cut',
            kind: ComputeWorkloadKind.renderSegment,
            totalDurationUs: 15000000,
            targetChunkDurationUs: 5000000,
          ),
          peers: peers,
        );

        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-coord',
          localRole: ComputeSessionRole.coordinator,
          initialPeers: peers,
        );
        final submitted = coordinator.submitJobs(plan.toJobRequirements());

        expect(submitted.jobs.length, 3);
        expect(coordinator.jobs.length, 3);
        expect(
          submitted.jobs.where((j) => j.decision.selectedPeerId == 'desktop-hw').length,
          2,
        );
        expect(
          submitted.jobs.last.decision.executionMode,
          ComputeExecutionMode.localFallback,
        );

        final jsonMap = plan.toJson();
        expect(jsonMap['schema'], ComputeWorkloadPartitionPlan.schemaId);
        expect(jsonMap['schema'], 'studio.computeWorkloadPartition.v1');
        expect(jsonMap['directRtcAvailable'], isFalse);
        expect(jsonMap['verifiedOnLinuxOnly'], isTrue);
        expect(jsonEncode(plan.toJson()), jsonEncode(plan.toJson()));
      },
    );
  });
}
