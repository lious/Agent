import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

void main() {
  ComputePeerCapabilityProfile makePeer(
    String id, {
    int maxConcurrentJobs = 4,
    bool online = true,
    bool acceptsRemoteJobs = true,
    bool hasLgplHardwareLane = true,
    bool hasLgplCpuLane = true,
    bool gplBlocked = false,
    int activeJobs = 0,
    bool realDeviceVerified = false,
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
      realDeviceVerified: realDeviceVerified,
    );
  }

  ComputeSessionLeaseWatchdogReport buildWatchdogReport({
    required List<ComputePeerCapabilityProfile> peers,
    required Map<String, int> heartbeatByPeerId,
    required int nowMs,
    int heartbeatTimeoutMs = 1000,
    int chunkLeaseTtlMs = 5000,
  }) {
    final plan = ComputeWorkloadPartitionPlanner.plan(
      sessionId: 'sess-quarantine-24',
      localRole: ComputeSessionRole.coordinator,
      peers: peers,
      request: const ComputeWorkloadPartitionRequest(
        workloadId: 'wl-quarantine-1',
        kind: ComputeWorkloadKind.renderSegment,
        totalDurationUs: 2000000,
        targetChunkDurationUs: 1000000,
        minChunkDurationUs: 500000,
        maxChunks: 4,
      ),
    );
    final assembly = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();
    final heartbeats = <ComputePeerHeartbeatSample>[
      for (final entry in heartbeatByPeerId.entries)
        ComputePeerHeartbeatSample(
          peerId: entry.key,
          lastHeartbeatMs: entry.value,
        ),
    ];
    final leases = <ComputeChunkLeaseSample>[
      for (final chunk in plan.chunks)
        ComputeChunkLeaseSample(
          jobId: chunk.jobId,
          assignedPeerId: chunk.decision.selectedPeerId!,
          leasedAtMs: nowMs - 100,
        ),
    ];
    return ComputeSessionLeaseWatchdog.evaluate(
      partitionPlan: plan,
      assemblyReport: assembly,
      peers: peers,
      heartbeats: heartbeats,
      activeLeases: leases,
      nowMs: nowMs,
      heartbeatTimeoutMs: heartbeatTimeoutMs,
      chunkLeaseTtlMs: chunkLeaseTtlMs,
    );
  }

  group('ComputeSessionPeerQuarantinePlanner (Batch 24 TDD)', () {
    const defaultPolicy = ComputePeerQuarantinePolicy(
      baseCooldownMs: 10000,
      maxCooldownMs: 60000,
      requiredHealthyHeartbeatsForReadmission: 2,
      maxEvacuationsBeforeManualHold: 3,
      probationMaxConcurrentJobs: 1,
    );

    test(
      'T1: healthy baseline keeps all peers eligible, idempotent on same tick, deterministic quarantineSha256 & honesty locks',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-b', maxConcurrentJobs: 3, activeJobs: 1),
          makePeer('peer-a', maxConcurrentJobs: 4, hasLgplHardwareLane: false),
        ];
        final watchdog = buildWatchdogReport(
          peers: peers,
          heartbeatByPeerId: <String, int>{'peer-a': 9800, 'peer-b': 9900},
          nowMs: 10000,
        );

        final r1 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers,
          policy: defaultPolicy,
        );
        final r2 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers.reversed.toList(),
          policy: defaultPolicy,
        );

        expect(
          ComputeSessionPeerQuarantineReport.schemaId,
          'studio.computeSessionPeerQuarantineReport.v1',
        );
        expect(r1.sessionId, 'sess-quarantine-24');
        expect(r1.workloadId, 'wl-quarantine-1');
        expect(r1.nowMs, 10000);
        expect(r1.sourceWatchdogSha256, watchdog.watchdogSha256);
        expect(r1.eligiblePeerIds, <String>['peer-a', 'peer-b']);
        expect(r1.probationPeerIds, isEmpty);
        expect(r1.quarantinedPeerIds, isEmpty);
        expect(r1.manualHoldPeerIds, isEmpty);
        expect(r1.schedulablePeers.map((p) => p.peerId).toList(), <String>[
          'peer-a',
          'peer-b',
        ]);
        expect(r1.schedulablePeers[0].maxConcurrentJobs, 4);
        expect(r1.schedulablePeers[0].hasLgplHardwareLane, isFalse);
        expect(r1.schedulablePeers[1].maxConcurrentJobs, 3);
        expect(r1.schedulablePeers[1].activeJobs, 1);

        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(r1.quarantineSha256), isTrue);
        expect(r1.quarantineSha256, r2.quarantineSha256);
        expect(r1.toJson(), r2.toJson());

        expect(r1.directRtcAvailable, isFalse);
        expect(r1.verifiedOnLinuxOnly, isTrue);
        expect(r1.sixPlatformHardwareVerified, isFalse);
        expect(r1.toJson()['directRtcAvailable'], isFalse);
        expect(r1.toJson()['verifiedOnLinuxOnly'], isTrue);
        expect(r1.toJson()['sixPlatformHardwareVerified'], isFalse);
      },
    );

    test(
      'T2: single evacuation -> cooldown quarantine -> probation with capped concurrency & preserved capability fields -> graduation to eligible',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          makePeer(
            'peer-a',
            maxConcurrentJobs: 4,
            hasLgplHardwareLane: false,
            hasLgplCpuLane: true,
            activeJobs: 1,
            realDeviceVerified: false,
          ),
          makePeer('peer-b', maxConcurrentJobs: 2),
        ];

        // Tick 1 (nowMs = 10000): peer-a stale heartbeat -> evacuated -> quarantined until 20000.
        final w1 = buildWatchdogReport(
          peers: peers,
          heartbeatByPeerId: <String, int>{'peer-a': 5000, 'peer-b': 9800},
          nowMs: 10000,
        );
        final r1 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: w1,
          peers: peers,
          policy: defaultPolicy,
        );
        expect(r1.quarantinedPeerIds, <String>['peer-a']);
        expect(r1.eligiblePeerIds, <String>['peer-b']);
        expect(r1.schedulablePeers.map((p) => p.peerId).toList(), <String>[
          'peer-b',
        ]);
        final d1a = r1.decisions.firstWhere((d) => d.peerId == 'peer-a');
        expect(d1a.state, ComputePeerAdmissionState.quarantined);
        expect(d1a.consecutiveEvacuations, 1);
        expect(d1a.quarantinedUntilMs, 20000);
        expect(d1a.remainingCooldownMs, 10000);
        expect(d1a.effectiveMaxConcurrentJobs, 0);

        // Tick 2 (nowMs = 15000): peer-a healthy during cooldown -> stays quarantined, healthy count stays 0.
        final w2 = buildWatchdogReport(
          peers: peers,
          heartbeatByPeerId: <String, int>{'peer-a': 14900, 'peer-b': 14900},
          nowMs: 15000,
        );
        final r2 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: w2,
          peers: peers,
          priorHistories: r1.nextHistories,
          policy: defaultPolicy,
        );
        expect(r2.quarantinedPeerIds, <String>['peer-a']);
        final d2a = r2.decisions.firstWhere((d) => d.peerId == 'peer-a');
        expect(d2a.remainingCooldownMs, 5000);
        expect(d2a.consecutiveHealthyHeartbeats, 0);
        expect(d2a.effectiveMaxConcurrentJobs, 0);

        // Tick 3 (nowMs = 20000): cooldown expired + 1st healthy heartbeat -> probation (capped to 1 job, all other capability fields preserved).
        final w3 = buildWatchdogReport(
          peers: peers,
          heartbeatByPeerId: <String, int>{'peer-a': 19900, 'peer-b': 19900},
          nowMs: 20000,
        );
        final r3 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: w3,
          peers: peers,
          priorHistories: r2.nextHistories,
          policy: defaultPolicy,
        );
        expect(r3.probationPeerIds, <String>['peer-a']);
        expect(r3.eligiblePeerIds, <String>['peer-b']);
        final d3a = r3.decisions.firstWhere((d) => d.peerId == 'peer-a');
        expect(d3a.state, ComputePeerAdmissionState.probation);
        expect(d3a.consecutiveHealthyHeartbeats, 1);
        expect(d3a.remainingCooldownMs, 0);
        expect(d3a.effectiveMaxConcurrentJobs, 1);

        final schedA = r3.schedulablePeers.firstWhere(
          (p) => p.peerId == 'peer-a',
        );
        expect(schedA.maxConcurrentJobs, 1);
        expect(schedA.online, isTrue);
        expect(schedA.acceptsRemoteJobs, isTrue);
        expect(schedA.hasLgplHardwareLane, isFalse);
        expect(schedA.hasLgplCpuLane, isTrue);
        expect(schedA.gplBlocked, isFalse);
        expect(schedA.activeJobs, 1);
        expect(schedA.realDeviceVerified, isFalse);

        // Tick 4 (nowMs = 25000): 2nd consecutive healthy heartbeat -> graduated back to eligible with full capacity.
        final w4 = buildWatchdogReport(
          peers: peers,
          heartbeatByPeerId: <String, int>{'peer-a': 24900, 'peer-b': 24900},
          nowMs: 25000,
        );
        final r4 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: w4,
          peers: peers,
          priorHistories: r3.nextHistories,
          policy: defaultPolicy,
        );
        expect(r4.eligiblePeerIds, <String>['peer-a', 'peer-b']);
        expect(r4.probationPeerIds, isEmpty);
        final d4a = r4.decisions.firstWhere((d) => d.peerId == 'peer-a');
        expect(d4a.state, ComputePeerAdmissionState.eligible);
        expect(d4a.consecutiveEvacuations, 0);
        expect(d4a.consecutiveHealthyHeartbeats, 0);
        expect(d4a.effectiveMaxConcurrentJobs, 4);
        final schedA4 = r4.schedulablePeers.firstWhere(
          (p) => p.peerId == 'peer-a',
        );
        expect(schedA4.maxConcurrentJobs, 4);
      },
    );

    test(
      'T3: exponential backoff caps at maxCooldownMs and repeated evacuations lock manualHold permanently against auto healthy heartbeats',
      () {
        const cappedPolicy = ComputePeerQuarantinePolicy(
          baseCooldownMs: 10000,
          maxCooldownMs: 15000,
          requiredHealthyHeartbeatsForReadmission: 2,
          maxEvacuationsBeforeManualHold: 3,
          probationMaxConcurrentJobs: 1,
        );
        final peers = <ComputePeerCapabilityProfile>[
          makePeer('peer-a', maxConcurrentJobs: 3),
          makePeer('peer-b', maxConcurrentJobs: 2),
        ];

        // 1st evacuation -> cooldown = 10000
        final r1 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: buildWatchdogReport(
            peers: peers,
            heartbeatByPeerId: <String, int>{'peer-a': 5000, 'peer-b': 9800},
            nowMs: 10000,
          ),
          peers: peers,
          policy: cappedPolicy,
        );
        expect(
          r1.decisions.firstWhere((d) => d.peerId == 'peer-a').remainingCooldownMs,
          10000,
        );

        // 2nd evacuation -> 20000 capped at maxCooldownMs = 15000
        final r2 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: buildWatchdogReport(
            peers: peers,
            heartbeatByPeerId: <String, int>{'peer-a': 15000, 'peer-b': 24800},
            nowMs: 25000,
          ),
          peers: peers,
          priorHistories: r1.nextHistories,
          policy: cappedPolicy,
        );
        final d2a = r2.decisions.firstWhere((d) => d.peerId == 'peer-a');
        expect(d2a.state, ComputePeerAdmissionState.quarantined);
        expect(d2a.consecutiveEvacuations, 2);
        expect(d2a.remainingCooldownMs, 15000);
        expect(d2a.quarantinedUntilMs, 40000);

        // 3rd evacuation -> manualHold
        final r3 = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: buildWatchdogReport(
            peers: peers,
            heartbeatByPeerId: <String, int>{'peer-a': 30000, 'peer-b': 44800},
            nowMs: 45000,
          ),
          peers: peers,
          priorHistories: r2.nextHistories,
          policy: cappedPolicy,
        );
        expect(r3.manualHoldPeerIds, <String>['peer-a']);
        expect(r3.schedulablePeers.map((p) => p.peerId).toList(), <String>[
          'peer-b',
        ]);
        final d3a = r3.decisions.firstWhere((d) => d.peerId == 'peer-a');
        expect(d3a.state, ComputePeerAdmissionState.manualHold);
        expect(d3a.quarantinedUntilMs, isNull);
        expect(d3a.effectiveMaxConcurrentJobs, 0);

        // Subsequent healthy ticks MUST NOT auto-clear manualHold.
        var histories = r3.nextHistories;
        for (final tickNow in <int>[60000, 75000, 90000]) {
          final rNext = ComputeSessionPeerQuarantinePlanner.evaluate(
            watchdogReport: buildWatchdogReport(
              peers: peers,
              heartbeatByPeerId: <String, int>{
                'peer-a': tickNow - 100,
                'peer-b': tickNow - 100,
              },
              nowMs: tickNow,
            ),
            peers: peers,
            priorHistories: histories,
            policy: cappedPolicy,
          );
          expect(rNext.manualHoldPeerIds, <String>['peer-a']);
          expect(rNext.schedulablePeers.map((p) => p.peerId).toList(), <String>[
            'peer-b',
          ]);
          histories = rNext.nextHistories;
        }
      },
    );

    test('T4: fails closed on invalid policy, peers, and priorHistories', () {
      final peers = <ComputePeerCapabilityProfile>[
        makePeer('peer-a'),
        makePeer('peer-b'),
      ];
      final watchdog = buildWatchdogReport(
        peers: peers,
        heartbeatByPeerId: <String, int>{'peer-a': 9800, 'peer-b': 9800},
        nowMs: 10000,
      );

      // Invalid policy values
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers,
          policy: const ComputePeerQuarantinePolicy(
            baseCooldownMs: 0,
            maxCooldownMs: 10000,
            requiredHealthyHeartbeatsForReadmission: 1,
            maxEvacuationsBeforeManualHold: 3,
            probationMaxConcurrentJobs: 1,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers,
          policy: const ComputePeerQuarantinePolicy(
            baseCooldownMs: 20000,
            maxCooldownMs: 10000,
            requiredHealthyHeartbeatsForReadmission: 1,
            maxEvacuationsBeforeManualHold: 3,
            probationMaxConcurrentJobs: 1,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers,
          policy: const ComputePeerQuarantinePolicy(
            baseCooldownMs: 10000,
            maxCooldownMs: 20000,
            requiredHealthyHeartbeatsForReadmission: 1,
            maxEvacuationsBeforeManualHold: 3,
            probationMaxConcurrentJobs: 0,
          ),
        ),
        throwsArgumentError,
      );

      // Empty or duplicate peers
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: const <ComputePeerCapabilityProfile>[],
          policy: defaultPolicy,
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: <ComputePeerCapabilityProfile>[
            makePeer('peer-a'),
            makePeer('peer-a'),
          ],
          policy: defaultPolicy,
        ),
        throwsArgumentError,
      );

      // Unknown prior history peerId
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers,
          priorHistories: const <ComputePeerQuarantineHistory>[
            ComputePeerQuarantineHistory(
              peerId: 'peer-ghost',
              consecutiveEvacuations: 1,
              consecutiveHealthyHeartbeats: 0,
              quarantinedUntilMs: 20000,
              lastEvacuatedAtMs: 9000,
            ),
          ],
          policy: defaultPolicy,
        ),
        throwsArgumentError,
      );

      // Backwards clock (lastEvacuatedAtMs > watchdogReport.nowMs)
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers,
          priorHistories: const <ComputePeerQuarantineHistory>[
            ComputePeerQuarantineHistory(
              peerId: 'peer-a',
              consecutiveEvacuations: 1,
              consecutiveHealthyHeartbeats: 0,
              quarantinedUntilMs: 20000,
              lastEvacuatedAtMs: 10001,
            ),
          ],
          policy: defaultPolicy,
        ),
        throwsArgumentError,
      );

      // Negative count
      expect(
        () => ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: watchdog,
          peers: peers,
          priorHistories: const <ComputePeerQuarantineHistory>[
            ComputePeerQuarantineHistory(
              peerId: 'peer-a',
              consecutiveEvacuations: -1,
              consecutiveHealthyHeartbeats: 0,
              quarantinedUntilMs: null,
              lastEvacuatedAtMs: null,
            ),
          ],
          policy: defaultPolicy,
        ),
        throwsArgumentError,
      );
    });
  });
}
