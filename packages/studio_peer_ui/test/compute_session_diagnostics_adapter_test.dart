import 'dart:convert';

import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _peerAdv({
  required String peerId,
  bool hardware = true,
  bool cpu = true,
  bool gplBlocked = false,
}) {
  final platforms = <Map<String, Object?>>[
    if (gplBlocked)
      const <String, Object?>{'lgplPolicyVerdict': 'gplForbidden'},
    if (hardware)
      const <String, Object?>{'lgplPolicyVerdict': 'lgplHardware'},
    if (cpu)
      const <String, Object?>{'lgplPolicyVerdict': 'lgplCpuFallback'},
  ];
  return <String, Object?>{
    'schema': 'studio.hwCodecCapability.v1',
    'deviceId': peerId,
    'directRtcAvailable': false,
    'hasAnyRealDeviceVerification': false,
    'platforms': platforms,
  };
}

void main() {
  group('XD10 Batch 25 ComputeSessionDiagnosticsAdapter (2026-12-19)', () {
    test('T1: standalone empty session produces honest empty/notCollected states without fabricating peers or jobs', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-local',
        localRole: ComputeSessionRole.standalone,
      );

      final snapshot = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
      );

      expect(snapshot.schemaVersion, ComputeSessionDiagnosticsSnapshot.schemaId);
      expect(snapshot.sessionId, 'sess-local');
      expect(snapshot.localRole, ComputeSessionRole.standalone);
      expect(snapshot.executionMode, ComputeExecutionMode.localFallback);
      expect(snapshot.peers, isEmpty);
      expect(snapshot.jobs, isEmpty);
      expect(snapshot.onlinePeerCount, 0);
      expect(snapshot.availableRemoteWorkerCount, 0);
      expect(snapshot.gplBlockedPeerCount, 0);
      expect(snapshot.queuedJobs, 0);
      expect(snapshot.runningJobs, 0);
      expect(snapshot.completedJobs, 0);
      expect(snapshot.cancelledJobs, 0);

      expect(
        snapshot.readinessFor(ComputeDiagnosticsDomain.sessionSchedule).state,
        ComputeDiagnosticsDataState.emptyNoPeers,
      );
      expect(
        snapshot.readinessFor(ComputeDiagnosticsDomain.workloadPartition).state,
        ComputeDiagnosticsDataState.emptyNoWorkloads,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.chunkAssemblyAndRetry)
            .state,
        ComputeDiagnosticsDataState.notCollected,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine)
            .state,
        ComputeDiagnosticsDataState.notCollected,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.auditBundleAndHandoff)
            .state,
        ComputeDiagnosticsDataState.notCollected,
      );
      for (final entry in snapshot.domainReadiness) {
        expect(entry.itemCount, 0);
        expect(entry.reason.trim(), isNotEmpty);
      }
    });

    test('T2: real remote peers and submitted jobs flip schedule & partition live while uncollected telemetry stays notCollected', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-live',
        localRole: ComputeSessionRole.coordinator,
      );
      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-lgpl-1', hardware: true, gplBlocked: false),
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 2,
      );
      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-gpl-2', hardware: false, gplBlocked: true),
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 1,
      );
      coordinator.submitJobs(const <ComputeJobRequirement>[
        ComputeJobRequirement(
          jobId: 'job-1',
          preferHardwareLane: true,
          allowCpuFallback: true,
        ),
      ]);

      final snapshot = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
      );

      expect(snapshot.peers.length, 2);
      expect(snapshot.onlinePeerCount, 2);
      expect(snapshot.availableRemoteWorkerCount, 1);
      expect(snapshot.gplBlockedPeerCount, 1);
      expect(snapshot.jobs.length, 1);
      expect(snapshot.queuedJobs, 1);
      expect(snapshot.executionMode, ComputeExecutionMode.peerOffload);

      final scheduleReadiness = snapshot.readinessFor(
        ComputeDiagnosticsDomain.sessionSchedule,
      );
      expect(scheduleReadiness.state, ComputeDiagnosticsDataState.live);
      expect(scheduleReadiness.itemCount, 2);

      final partitionReadiness = snapshot.readinessFor(
        ComputeDiagnosticsDomain.workloadPartition,
      );
      expect(partitionReadiness.state, ComputeDiagnosticsDataState.live);
      expect(partitionReadiness.itemCount, 1);

      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.chunkAssemblyAndRetry)
            .state,
        ComputeDiagnosticsDataState.notCollected,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine)
            .state,
        ComputeDiagnosticsDataState.notCollected,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.auditBundleAndHandoff)
            .state,
        ComputeDiagnosticsDataState.notCollected,
      );
    });

    test('T3: real telemetry inputs flip matching domains to live with exact item counts', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-telemetry',
        localRole: ComputeSessionRole.coordinator,
      );
      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-1'),
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 2,
      );

      final partitionPlan = ComputeWorkloadPartitionPlanner.plan(
        sessionId: 'sess-telemetry',
        localRole: ComputeSessionRole.coordinator,
        request: const ComputeWorkloadPartitionRequest(
          workloadId: 'wl-1',
          kind: ComputeWorkloadKind.proxyTranscode,
          totalDurationUs: 4000000,
          targetChunkDurationUs: 2000000,
        ),
        peers: coordinator.peers,
      );
      final assembler = ComputeWorkloadChunkAssembler.fromPlan(partitionPlan);
      final assemblyReport = assembler.buildReport();
      final receipt = ComputeWorkloadExecutionFinalizer.finalize(
        partitionPlan: partitionPlan,
        assemblyReport: assemblyReport,
      );

      final snapshot = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
        telemetry: ComputeSessionTelemetryInputs(
          activePartitionPlan: partitionPlan,
          activeAssemblyReport: assemblyReport,
          peerHeartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-1', lastHeartbeatMs: 9000),
          ],
          activeLeases: const <ComputeChunkLeaseSample>[
            ComputeChunkLeaseSample(
              jobId: 'wl-1#chunk-0',
              assignedPeerId: 'peer-1',
              leasedAtMs: 8500,
            ),
          ],
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
          snapshotAtMs: 10000,
        ),
      );

      expect(
        snapshot.readinessFor(ComputeDiagnosticsDomain.workloadPartition).state,
        ComputeDiagnosticsDataState.live,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.chunkAssemblyAndRetry)
            .state,
        ComputeDiagnosticsDataState.live,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.chunkAssemblyAndRetry)
            .itemCount,
        assemblyReport.totalChunkCount,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine)
            .state,
        ComputeDiagnosticsDataState.live,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine)
            .itemCount,
        1,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.auditBundleAndHandoff)
            .state,
        ComputeDiagnosticsDataState.live,
      );
      expect(
        snapshot
            .readinessFor(ComputeDiagnosticsDomain.auditBundleAndHandoff)
            .itemCount,
        1,
      );
    });

    test('T4: watchdog domain stays notCollected fail-closed when snapshotAtMs is omitted', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-no-clock',
        localRole: ComputeSessionRole.coordinator,
      );

      final snapshot = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
        telemetry: const ComputeSessionTelemetryInputs(
          peerHeartbeats: <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-1', lastHeartbeatMs: 1000),
          ],
          activeLeases: <ComputeChunkLeaseSample>[
            ComputeChunkLeaseSample(
              jobId: 'job-0',
              assignedPeerId: 'peer-1',
              leasedAtMs: 900,
            ),
          ],
        ),
      );

      final watchdog = snapshot.readinessFor(
        ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine,
      );
      expect(watchdog.state, ComputeDiagnosticsDataState.notCollected);
      expect(watchdog.itemCount, 0);
      expect(watchdog.reason, contains('snapshotAtMs'));
    });

    test('T5: cross-session liveScheduleOverride and negative counters fail closed with ArgumentError', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-a',
        localRole: ComputeSessionRole.standalone,
      );
      final wrongSessionOverride = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-b',
        localRole: ComputeSessionRole.standalone,
        connectedPeerCount: 0,
        jobs: const <ComputeScheduledJobView>[],
      );

      expect(
        () => ComputeSessionDiagnosticsAdapter.project(
          coordinator: coordinator,
          liveScheduleOverride: wrongSessionOverride,
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeSessionDiagnosticsAdapter.project(
          coordinator: coordinator,
          rejectedLiveEventCount: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => ComputeSessionDiagnosticsAdapter.project(
          coordinator: coordinator,
          telemetry: const ComputeSessionTelemetryInputs(snapshotAtMs: -5),
        ),
        throwsArgumentError,
      );
    });

    test('T6: live-stream diagnostics counters and error codes pass through faithfully', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-live-diag',
        localRole: ComputeSessionRole.standalone,
      );

      final snapshot = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
        rejectedLiveEventCount: 3,
        lastLiveErrorCode: 'COMPUTE_LIVE_SNAPSHOT_INVALID',
      );

      expect(snapshot.rejectedLiveEventCount, 3);
      expect(snapshot.lastLiveErrorCode, 'COMPUTE_LIVE_SNAPSHOT_INVALID');
      final json = snapshot.toJson();
      expect(json['rejectedLiveEventCount'], 3);
      expect(json['lastLiveErrorCode'], 'COMPUTE_LIVE_SNAPSHOT_INVALID');
    });

    test('T7: three honesty invariants remain hard-locked across all projection modes', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-locks',
        localRole: ComputeSessionRole.coordinator,
      );
      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-1'),
        online: true,
        acceptsRemoteJobs: true,
      );
      final override = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-locks',
        localRole: ComputeSessionRole.coordinator,
        connectedPeerCount: 1,
        availableRemoteWorkerCount: 1,
        jobs: const <ComputeScheduledJobView>[],
      );

      final snapshot = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
        liveScheduleOverride: override,
        telemetry: const ComputeSessionTelemetryInputs(
          baselineAuditBundle: ComputeSessionAuditBundle(
            sessionId: 'sess-locks',
            auditStatus: ComputeSessionAuditStatus.allReadyToCommit,
            scheduleSha256: null,
            workloadSummaries: <ComputeSessionAuditWorkloadSummary>[],
            drainPlanSha256List: <String>[],
            checkpointSha256List: <String>[],
            resumePlanSha256List: <String>[],
            totalWorkloadCount: 0,
            readyWorkloadCount: 0,
            blockedWorkloadCount: 0,
            totalRemoteCompletedChunks: 0,
            totalLocalFallbackCompletedChunks: 0,
            totalDrainedPeerCount: 0,
            totalResumedChunkCount: 0,
            bundleSha256: '0123456789abcdef',
          ),
        ),
      );

      expect(snapshot.directRtcAvailable, isFalse);
      expect(
        snapshot.directRtcPolicyReason,
        ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
      );
      expect(snapshot.verifiedOnLinuxOnly, isTrue);
      expect(snapshot.sixPlatformHardwareVerified, isFalse);

      final json = snapshot.toJson();
      expect(json['directRtcAvailable'], isFalse);
      expect(json['verifiedOnLinuxOnly'], isTrue);
      expect(json['sixPlatformHardwareVerified'], isFalse);
    });

    test('T8: toJson and snapshotDigest are deterministic and sensitive to real state changes', () {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-det',
        localRole: ComputeSessionRole.coordinator,
      );

      final first = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
      );
      final second = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
      );

      expect(first.snapshotDigest, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(first.snapshotDigest, second.snapshotDigest);
      expect(jsonEncode(first.toJson()), jsonEncode(second.toJson()));

      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-new'),
        online: true,
        acceptsRemoteJobs: true,
      );
      final third = ComputeSessionDiagnosticsAdapter.project(
        coordinator: coordinator,
      );
      expect(third.snapshotDigest, isNot(first.snapshotDigest));
    });
  });
}
