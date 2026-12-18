import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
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

ComputeWorkloadPartitionRequest _req(
  String workloadId, {
  ComputeWorkloadKind kind = ComputeWorkloadKind.proxyTranscode,
  int totalDurationUs = 2000000,
  int targetChunkDurationUs = 1000000,
}) {
  return ComputeWorkloadPartitionRequest(
    workloadId: workloadId,
    kind: kind,
    totalDurationUs: totalDurationUs,
    targetChunkDurationUs: targetChunkDurationUs,
    minChunkDurationUs: 1000000,
  );
}

void main() {
  group('ComputeSessionMultiWorkloadScheduler (Batch 19 TDD)', () {
    test(
      'T1: prioritizes critical > high > background, carries forward global peer slots without oversubscription, deterministic SHA-256 & honesty locks',
      () {
        // Total remote capacity: peer-a (2) + peer-b (1) = 3 slots.
        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-a', maxConcurrentJobs: 2),
          _peer('peer-b', maxConcurrentJobs: 1),
        ];

        // Submitted out of priority order: background (2 chunks), critical (2 chunks), high (2 chunks).
        final workloads = <ComputePrioritizedWorkloadSpec>[
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.background,
            submissionOrder: 0,
            request: _req('wl-bg', kind: ComputeWorkloadKind.proxyTranscode),
          ),
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.critical,
            submissionOrder: 2,
            request: _req('wl-crit', kind: ComputeWorkloadKind.renderSegment),
          ),
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.high,
            submissionOrder: 1,
            request: _req('wl-high', kind: ComputeWorkloadKind.audioWaveform),
          ),
        ];

        final s1 = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: 'sess-multi-01',
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          workloads: workloads,
        );
        final s2 = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: 'sess-multi-01',
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          workloads: workloads,
        );

        expect(
          ComputeSessionMultiWorkloadSchedule.schemaId,
          'studio.computeSessionMultiWorkloadSchedule.v1',
        );
        expect(s1.sessionId, 'sess-multi-01');
        expect(s1.localRole, ComputeSessionRole.coordinator);
        expect(s1.totalWorkloadCount, 3);
        expect(s1.totalChunkCount, 6);
        expect(s1.totalRemoteChunkCount, 3);
        expect(s1.totalLocalFallbackChunkCount, 3);

        // Strict dispatch order: critical -> high -> background.
        expect(
          s1.scheduledWorkloads.map((e) => e.partitionPlan.workloadId).toList(),
          <String>['wl-crit', 'wl-high', 'wl-bg'],
        );
        expect(
          s1.scheduledWorkloads.map((e) => e.dispatchRank).toList(),
          <int>[0, 1, 2],
        );

        // critical claims 2 remote slots; high claims remaining 1 remote + 1 fallback;
        // background gets 0 remote + 2 fallback.
        expect(s1.scheduledWorkloads[0].remoteChunkCount, 2);
        expect(s1.scheduledWorkloads[0].localFallbackChunkCount, 0);
        expect(s1.scheduledWorkloads[1].remoteChunkCount, 1);
        expect(s1.scheduledWorkloads[1].localFallbackChunkCount, 1);
        expect(s1.scheduledWorkloads[2].remoteChunkCount, 0);
        expect(s1.scheduledWorkloads[2].localFallbackChunkCount, 2);

        // Global peer slot budget never oversubscribed.
        expect(s1.peerSlotUsageByPeerId['peer-a'], 2);
        expect(s1.peerSlotUsageByPeerId['peer-b'], 1);

        // Deterministic 64-hex SHA-256 and honesty locks.
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(s1.scheduleSha256), isTrue);
        expect(s1.scheduleSha256, s2.scheduleSha256);
        expect(s1.directRtcAvailable, isFalse);
        expect(s1.verifiedOnLinuxOnly, isTrue);
        expect(s1.sixPlatformHardwareVerified, isFalse);

        final json = s1.toJson();
        expect(json['schemaId'], 'studio.computeSessionMultiWorkloadSchedule.v1');
        expect(json['scheduleSha256'], s1.scheduleSha256);
        expect(json['directRtcAvailable'], isFalse);
        expect(json['verifiedOnLinuxOnly'], isTrue);
        expect(json['sixPlatformHardwareVerified'], isFalse);
      },
    );

    test(
      'T2: deterministic tie-breaking by submissionOrder then workloadId, skips offline & gplBlocked peers',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-good', activeJobs: 1, maxConcurrentJobs: 3),
          _peer('peer-offline', online: false, maxConcurrentJobs: 2),
          _peer('peer-gpl', gplBlocked: true, maxConcurrentJobs: 2),
        ];

        final workloads = <ComputePrioritizedWorkloadSpec>[
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.normal,
            submissionOrder: 1,
            request: _req('wl-b', totalDurationUs: 1000000),
          ),
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.normal,
            submissionOrder: 1,
            request: _req('wl-a', totalDurationUs: 1000000),
          ),
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.normal,
            submissionOrder: 0,
            request: _req('wl-z', totalDurationUs: 1000000),
          ),
        ];

        final schedule = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: 'sess-multi-02',
          localRole: ComputeSessionRole.coordinator,
          peers: peers,
          workloads: workloads,
        );

        expect(
          schedule.scheduledWorkloads
              .map((e) => e.partitionPlan.workloadId)
              .toList(),
          <String>['wl-z', 'wl-a', 'wl-b'],
        );
        // peer-good had 1 active + 2 free = 2 remote chunks assigned (wl-z, wl-a); wl-b falls back.
        expect(schedule.totalRemoteChunkCount, 2);
        expect(schedule.totalLocalFallbackChunkCount, 1);
        expect(schedule.peerSlotUsageByPeerId['peer-good'], 3);
        expect(schedule.peerSlotUsageByPeerId['peer-offline'], 0);
        expect(schedule.peerSlotUsageByPeerId['peer-gpl'], 0);
      },
    );

    test(
      'T3: standalone role forces all workloads to localFallback without consuming peer slots',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-a', activeJobs: 1, maxConcurrentJobs: 4),
        ];
        final workloads = <ComputePrioritizedWorkloadSpec>[
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.critical,
            submissionOrder: 0,
            request: _req('wl-solo-1'),
          ),
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.normal,
            submissionOrder: 1,
            request: _req('wl-solo-2'),
          ),
        ];

        final schedule = ComputeSessionMultiWorkloadScheduler.schedule(
          sessionId: 'sess-multi-03',
          localRole: ComputeSessionRole.standalone,
          peers: peers,
          workloads: workloads,
        );

        expect(schedule.localRole, ComputeSessionRole.standalone);
        expect(schedule.totalRemoteChunkCount, 0);
        expect(schedule.totalLocalFallbackChunkCount, 4);
        expect(schedule.peerSlotUsageByPeerId['peer-a'], 1);
      },
    );

    test(
      'T4: fail-closed validation rejects blank sessionId, empty workloads, duplicate workloadId, negative submissionOrder, and bad peers',
      () {
        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-a', maxConcurrentJobs: 2),
        ];
        final validWorkloads = <ComputePrioritizedWorkloadSpec>[
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.normal,
            submissionOrder: 0,
            request: _req('wl-1'),
          ),
        ];

        expect(
          () => ComputeSessionMultiWorkloadScheduler.schedule(
            sessionId: '   ',
            localRole: ComputeSessionRole.coordinator,
            peers: peers,
            workloads: validWorkloads,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionMultiWorkloadScheduler.schedule(
            sessionId: 'sess-err',
            localRole: ComputeSessionRole.coordinator,
            peers: peers,
            workloads: const <ComputePrioritizedWorkloadSpec>[],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionMultiWorkloadScheduler.schedule(
            sessionId: 'sess-err',
            localRole: ComputeSessionRole.coordinator,
            peers: peers,
            workloads: <ComputePrioritizedWorkloadSpec>[
              ComputePrioritizedWorkloadSpec(
                priority: ComputeWorkloadPriority.high,
                submissionOrder: 0,
                request: _req('dup-wl'),
              ),
              ComputePrioritizedWorkloadSpec(
                priority: ComputeWorkloadPriority.normal,
                submissionOrder: 1,
                request: _req('dup-wl'),
              ),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionMultiWorkloadScheduler.schedule(
            sessionId: 'sess-err',
            localRole: ComputeSessionRole.coordinator,
            peers: peers,
            workloads: <ComputePrioritizedWorkloadSpec>[
              ComputePrioritizedWorkloadSpec(
                priority: ComputeWorkloadPriority.normal,
                submissionOrder: -1,
                request: _req('wl-neg'),
              ),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionMultiWorkloadScheduler.schedule(
            sessionId: 'sess-err',
            localRole: ComputeSessionRole.coordinator,
            peers: <ComputePeerCapabilityProfile>[
              _peer('peer-a'),
              _peer('peer-a'),
            ],
            workloads: validWorkloads,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionMultiWorkloadScheduler.schedule(
            sessionId: 'sess-err',
            localRole: ComputeSessionRole.coordinator,
            peers: <ComputePeerCapabilityProfile>[
              _peer('peer-a', maxConcurrentJobs: 0),
            ],
            workloads: validWorkloads,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
