import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  ComputePeerCapabilityProfile makePeer(
    String id, {
    int maxConcurrentJobs = 2,
    bool online = true,
  }) {
    return ComputePeerCapabilityProfile(
      peerId: id,
      online: online,
      acceptsRemoteJobs: true,
      hasLgplHardwareLane: true,
      hasLgplCpuLane: true,
      gplBlocked: false,
      activeJobs: 0,
      maxConcurrentJobs: maxConcurrentJobs,
      realDeviceVerified: false,
    );
  }

  ComputeWorkloadPartitionPlan buildPlan(
    List<ComputePeerCapabilityProfile> peers, {
    String sessionId = 'sess-watchdog-23',
    String workloadId = 'wl-watchdog-1',
    int totalDurationUs = 3000000,
  }) {
    return ComputeWorkloadPartitionPlanner.plan(
      sessionId: sessionId,
      localRole: ComputeSessionRole.coordinator,
      peers: peers,
      request: ComputeWorkloadPartitionRequest(
        workloadId: workloadId,
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: totalDurationUs,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 500000,
        maxChunks: 4,
      ),
    );
  }

  group('ComputeSessionLeaseWatchdog (Batch 23 TDD)', () {
    test(
      'T1: all healthy peers & fresh leases produce zero evacuations, deterministic watchdogSha256, and honesty locks',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a'),
          makePeer('peer-b'),
          makePeer('peer-c'),
        ];
        final plan = buildPlan(peers);
        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        final report = assembler.buildReport();

        final heartbeats = <ComputePeerHeartbeatSample>[
          const ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 9500),
          const ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 9800),
          const ComputePeerHeartbeatSample(peerId: 'peer-c', lastHeartbeatMs: 9900),
        ];
        final leases = <ComputeChunkLeaseSample>[
          for (final chunk in plan.chunks)
            ComputeChunkLeaseSample(
              jobId: chunk.jobId,
              assignedPeerId: chunk.decision.selectedPeerId!,
              leasedAtMs: 8500,
            ),
        ];

        final r1 = ComputeSessionLeaseWatchdog.evaluate(
          partitionPlan: plan,
          assemblyReport: report,
          peers: peers,
          heartbeats: heartbeats,
          activeLeases: leases,
          nowMs: 10000,
          heartbeatTimeoutMs: 1000,
          chunkLeaseTtlMs: 3000,
        );
        final r2 = ComputeSessionLeaseWatchdog.evaluate(
          partitionPlan: plan,
          assemblyReport: report,
          peers: peers,
          heartbeats: heartbeats.reversed.toList(),
          activeLeases: leases.reversed.toList(),
          nowMs: 10000,
          heartbeatTimeoutMs: 1000,
          chunkLeaseTtlMs: 3000,
        );

        expect(
          ComputeSessionLeaseWatchdogReport.schemaId,
          'studio.computeSessionLeaseWatchdogReport.v1',
        );
        expect(r1.evacuatedPeerIds, isEmpty);
        expect(r1.expiredLeaseJobIds, isEmpty);
        expect(r1.drainPlan.evacuatedAssignments, isEmpty);
        expect(
          r1.peerVerdicts.every((v) => v.health == ComputePeerLeaseHealth.healthy),
          isTrue,
        );
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(r1.watchdogSha256), isTrue);
        expect(r1.watchdogSha256, r2.watchdogSha256);
        expect(r1.directRtcAvailable, isFalse);
        expect(r1.verifiedOnLinuxOnly, isTrue);
        expect(r1.sixPlatformHardwareVerified, isFalse);
      },
    );

    test(
      'T2: detects stale heartbeat & expired pending lease and evacuates affected pending chunks via drain planner while preserving completed chunks',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 1),
          makePeer('peer-b', maxConcurrentJobs: 1),
          makePeer('peer-c', maxConcurrentJobs: 3),
        ];
        final plan = buildPlan(peers, totalDurationUs: 3000000);
        final chunkA = plan.chunks.firstWhere(
          (c) => c.decision.selectedPeerId == 'peer-a',
        );
        final chunkB = plan.chunks.firstWhere(
          (c) => c.decision.selectedPeerId == 'peer-b',
        );
        final chunkC = plan.chunks.firstWhere(
          (c) => c.decision.selectedPeerId == 'peer-c',
        );

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        // Complete chunkC so it must be preserved.
        assembler.recordChunkSuccess(
          jobId: chunkC.jobId,
          startUs: chunkC.startUs,
          endUs: chunkC.endUs,
          artifactDigest: 'a' * 64,
          producedByPeerId: 'peer-c',
          executedViaLocalFallback: false,
        );
        final report = assembler.buildReport();

        final result = ComputeSessionLeaseWatchdog.evaluate(
          partitionPlan: plan,
          assemblyReport: report,
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            // peer-a stale (age 5000 > 2000)
            ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 5000),
            // peer-b heartbeat fresh (age 200 <= 2000), but its lease expired
            ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 9800),
            // peer-c healthy
            ComputePeerHeartbeatSample(peerId: 'peer-c', lastHeartbeatMs: 9900),
          ],
          activeLeases: <ComputeChunkLeaseSample>[
            ComputeChunkLeaseSample(
              jobId: chunkA.jobId,
              assignedPeerId: 'peer-a',
              leasedAtMs: 9000,
            ),
            ComputeChunkLeaseSample(
              jobId: chunkB.jobId,
              assignedPeerId: 'peer-b',
              leasedAtMs: 4000, // age 6000 > 3000 => leaseExpired
            ),
          ],
          nowMs: 10000,
          heartbeatTimeoutMs: 2000,
          chunkLeaseTtlMs: 3000,
        );

        final verdictById = {
          for (final v in result.peerVerdicts) v.peerId: v,
        };
        expect(
          verdictById['peer-a']!.health,
          ComputePeerLeaseHealth.staleHeartbeat,
        );
        expect(
          verdictById['peer-b']!.health,
          ComputePeerLeaseHealth.leaseExpired,
        );
        expect(
          verdictById['peer-c']!.health,
          ComputePeerLeaseHealth.healthy,
        );
        expect(result.evacuatedPeerIds, <String>['peer-a', 'peer-b']);
        expect(result.expiredLeaseJobIds, <String>[chunkB.jobId]);
        expect(result.drainPlan.preservedCompletedChunkCount, 1);
        expect(result.drainPlan.evacuatedAssignments.length, 2);
        expect(
          result.drainPlan.evacuatedAssignments.every(
            (e) => e.decision.selectedPeerId == 'peer-c',
          ),
          isTrue,
        );
      },
    );

    test(
      'T3: standalone role forces localFallback on evacuation and ignores expired leases for already-completed chunks',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 1),
          makePeer('peer-b', maxConcurrentJobs: 2),
        ];
        final plan = buildPlan(peers, totalDurationUs: 2000000);
        final chunkA = plan.chunks.firstWhere(
          (c) => c.decision.selectedPeerId == 'peer-a',
        );
        final chunkB = plan.chunks.firstWhere(
          (c) => c.decision.selectedPeerId == 'peer-b',
        );

        final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
        // chunkA is already completed, even though its old lease timestamp is very old!
        assembler.recordChunkSuccess(
          jobId: chunkA.jobId,
          startUs: chunkA.startUs,
          endUs: chunkA.endUs,
          artifactDigest: 'b' * 64,
          producedByPeerId: 'peer-a',
          executedViaLocalFallback: false,
        );
        final report = assembler.buildReport();

        final result = ComputeSessionLeaseWatchdog.evaluate(
          partitionPlan: plan,
          assemblyReport: report,
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 9900),
            ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 1000),
          ],
          activeLeases: <ComputeChunkLeaseSample>[
            ComputeChunkLeaseSample(
              jobId: chunkA.jobId,
              assignedPeerId: 'peer-a',
              leasedAtMs: 100, // old, but chunkA already completed -> ignored
            ),
            ComputeChunkLeaseSample(
              jobId: chunkB.jobId,
              assignedPeerId: 'peer-b',
              leasedAtMs: 200, // stale + leaseExpired
            ),
          ],
          nowMs: 10000,
          heartbeatTimeoutMs: 2000,
          chunkLeaseTtlMs: 3000,
          localRoleOverride: ComputeSessionRole.standalone,
        );

        final verdictById = {
          for (final v in result.peerVerdicts) v.peerId: v,
        };
        expect(verdictById['peer-a']!.health, ComputePeerLeaseHealth.healthy);
        expect(
          verdictById['peer-b']!.health,
          ComputePeerLeaseHealth.staleAndLeaseExpired,
        );
        expect(result.evacuatedPeerIds, <String>['peer-b']);
        expect(result.expiredLeaseJobIds, <String>[chunkB.jobId]);
        expect(result.drainPlan.evacuatedToLocalFallbackCount, 1);
        expect(result.drainPlan.preservedCompletedChunkCount, 1);
      },
    );

    test(
      'T4: fails closed with ArgumentError on negative clock, non-positive thresholds, future timestamps, duplicates, or unknown jobId',
      () {
        final peers = <ComputePeerCapabilityProfile>[makePeer('peer-a')];
        final plan = buildPlan(peers, totalDurationUs: 1000000);
        final report = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();
        final validJob = plan.chunks.first.jobId;

        expect(
          () => ComputeSessionLeaseWatchdog.evaluate(
            partitionPlan: plan,
            assemblyReport: report,
            peers: peers,
            heartbeats: const <ComputePeerHeartbeatSample>[],
            activeLeases: const <ComputeChunkLeaseSample>[],
            nowMs: -1,
            heartbeatTimeoutMs: 1000,
            chunkLeaseTtlMs: 1000,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionLeaseWatchdog.evaluate(
            partitionPlan: plan,
            assemblyReport: report,
            peers: peers,
            heartbeats: const <ComputePeerHeartbeatSample>[],
            activeLeases: const <ComputeChunkLeaseSample>[],
            nowMs: 1000,
            heartbeatTimeoutMs: 0,
            chunkLeaseTtlMs: 1000,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionLeaseWatchdog.evaluate(
            partitionPlan: plan,
            assemblyReport: report,
            peers: peers,
            heartbeats: const <ComputePeerHeartbeatSample>[
              ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 2000),
            ],
            activeLeases: const <ComputeChunkLeaseSample>[],
            nowMs: 1000,
            heartbeatTimeoutMs: 500,
            chunkLeaseTtlMs: 1000,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionLeaseWatchdog.evaluate(
            partitionPlan: plan,
            assemblyReport: report,
            peers: peers,
            heartbeats: const <ComputePeerHeartbeatSample>[
              ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 900),
              ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 950),
            ],
            activeLeases: const <ComputeChunkLeaseSample>[],
            nowMs: 1000,
            heartbeatTimeoutMs: 500,
            chunkLeaseTtlMs: 1000,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionLeaseWatchdog.evaluate(
            partitionPlan: plan,
            assemblyReport: report,
            peers: peers,
            heartbeats: const <ComputePeerHeartbeatSample>[
              ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 900),
            ],
            activeLeases: <ComputeChunkLeaseSample>[
              const ComputeChunkLeaseSample(
                jobId: 'unknown-job',
                assignedPeerId: 'peer-a',
                leasedAtMs: 500,
              ),
            ],
            nowMs: 1000,
            heartbeatTimeoutMs: 500,
            chunkLeaseTtlMs: 1000,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionLeaseWatchdog.evaluate(
            partitionPlan: plan,
            assemblyReport: report,
            peers: peers,
            heartbeats: const <ComputePeerHeartbeatSample>[
              ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 900),
            ],
            activeLeases: <ComputeChunkLeaseSample>[
              ComputeChunkLeaseSample(
                jobId: validJob,
                assignedPeerId: 'peer-a',
                leasedAtMs: 1500,
              ),
            ],
            nowMs: 1000,
            heartbeatTimeoutMs: 500,
            chunkLeaseTtlMs: 1000,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
