/// Pure-Dart Web-safe XD10 same-session diagnostics read-only aggregation
/// adapter (`studio.computeSessionDiagnosticsSnapshot.v1`).
///
/// Projects real [ComputeSessionCoordinator], [ComputeSessionScheduleSnapshot],
/// live-stream error counters, and optional real runtime telemetry inputs into
/// a single immutable snapshot with explicit honest empty / `notCollected`
/// states for main-shell mounting (P0-A Batch 26) without fabricating demo
/// peers, jobs, heartbeats, leases, or audit receipts.
///
/// Honesty invariants (hard-locked, never overridable):
/// - `directRtcAvailable == false` (direct RTC candidates remain unavailable
///   under hosted network policy; never retried or bypassed).
/// - `verifiedOnLinuxOnly == true`
/// - `sixPlatformHardwareVerified == false`
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';
import 'compute_session_audit_bundle_builder.dart';
import 'compute_session_coordinator.dart';
import 'compute_session_dispatcher.dart';
import 'compute_session_lease_watchdog.dart';
import 'compute_session_multi_workload_scheduler.dart';
import 'compute_workload_chunk_assembler.dart';
import 'compute_session_diagnostics_fleet_aggregator.dart';
import 'compute_session_diagnostics_fleet_remediation_executor.dart';
import 'compute_session_diagnostics_fleet_remediation_planner.dart';
import 'compute_session_fleet_audit_trail.dart';
import 'compute_session_fleet_chaos_regression_suite.dart';
import 'compute_session_fleet_chaos_scenario_runner.dart';
import 'compute_session_fleet_control_loop.dart';
import 'compute_session_fleet_live_transport_bridge.dart';
import 'compute_session_fleet_remediation_coordinator_bridge.dart';
import 'compute_session_fleet_wire_mesh.dart';
import 'compute_workload_execution_finalizer.dart';
import 'compute_workload_partition_planner.dart';

/// Honest availability state for a main-shell cross-device diagnostic domain.
enum ComputeDiagnosticsDataState {
  live,
  emptyNoPeers,
  emptyNoWorkloads,
  notCollected,
}

/// Five main-shell diagnostic domains projected from real XD10 session state.
enum ComputeDiagnosticsDomain {
  sessionSchedule,
  workloadPartition,
  chunkAssemblyAndRetry,
  leaseWatchdogAndQuarantine,
  auditBundleAndHandoff,
}

/// Immutable per-domain readiness record with a human-readable honest reason.
final class ComputeDiagnosticsDomainReadiness {
  const ComputeDiagnosticsDomainReadiness({
    required this.domain,
    required this.state,
    required this.reason,
    required this.itemCount,
  });

  final ComputeDiagnosticsDomain domain;
  final ComputeDiagnosticsDataState state;
  final String reason;
  final int itemCount;

  bool get isLive => state == ComputeDiagnosticsDataState.live;

  Map<String, Object?> toJson() => <String, Object?>{
    'domain': domain.name,
    'state': state.name,
    'reason': reason,
    'itemCount': itemCount,
  };
}

/// Optional real runtime telemetry supplied by the host when collected.
///
/// Any omitted (`null`) field stays honestly marked as `notCollected`; the
/// adapter never synthesizes fallback heartbeats, leases, or receipts and
/// never reads wall-clock time.
final class ComputeSessionTelemetryInputs {
  const ComputeSessionTelemetryInputs({
    this.activePartitionPlan,
    this.prioritizedWorkloads,
    this.activeAssemblyReport,
    this.peerHeartbeats,
    this.activeLeases,
    this.finalizationReceipts,
    this.baselineAuditBundle,
    this.snapshotAtMs,
    this.fleetSummary,
    this.fleetRemediationPlan,
    this.fleetExecutionReport,
    this.fleetCoordinatorSyncReport,
    this.controlLoopSnapshot,
    this.liveTransportBridge,
    this.auditTrail,
    this.wireMesh,
    this.chaosReport,
    this.chaosSuiteReport,
    this.chaosSuiteDiff,
  });

  final ComputeWorkloadPartitionPlan? activePartitionPlan;
  final List<ComputePrioritizedWorkloadSpec>? prioritizedWorkloads;
  final ComputeWorkloadAssemblyReport? activeAssemblyReport;
  final List<ComputePeerHeartbeatSample>? peerHeartbeats;
  final List<ComputeChunkLeaseSample>? activeLeases;
  final List<ComputeWorkloadFinalizationReceipt>? finalizationReceipts;
  final ComputeSessionAuditBundle? baselineAuditBundle;
  final int? snapshotAtMs;
  final ComputeSessionDiagnosticsFleetSummary? fleetSummary;
  final ComputeSessionFleetRemediationPlan? fleetRemediationPlan;
  final ComputeSessionFleetRemediationExecutionReport? fleetExecutionReport;
  final ComputeSessionFleetCoordinatorSyncReport? fleetCoordinatorSyncReport;
  final ComputeSessionFleetControlLoopSnapshot? controlLoopSnapshot;
  final ComputeSessionFleetLiveTransportBridge? liveTransportBridge;
  final ComputeSessionFleetAuditTrail? auditTrail;
  final ComputeSessionFleetWireMesh? wireMesh;
  final ComputeSessionFleetChaosReport? chaosReport;
  final ComputeSessionFleetChaosSuiteReport? chaosSuiteReport;
  final ComputeSessionFleetChaosSuiteDiff? chaosSuiteDiff;
}

/// Immutable read-only XD10 session diagnostics projection for main-shell UI.
final class ComputeSessionDiagnosticsSnapshot {
  static const String schemaId = 'studio.computeSessionDiagnosticsSnapshot.v1';

  ComputeSessionDiagnosticsSnapshot._({
    required this.sessionId,
    required this.localRole,
    required this.executionMode,
    required this.fallbackReason,
    required this.scheduleSnapshot,
    required List<ComputePeerCapabilityProfile> peers,
    required this.onlinePeerCount,
    required this.availableRemoteWorkerCount,
    required this.gplBlockedPeerCount,
    required List<ComputeDispatchedJob> jobs,
    required this.queuedJobs,
    required this.runningJobs,
    required this.completedJobs,
    required this.cancelledJobs,
    required this.rejectedLiveEventCount,
    required this.lastLiveErrorCode,
    required List<ComputeDiagnosticsDomainReadiness> domainReadiness,
    required this.snapshotAtMs,
    required this.snapshotDigest,
  }) : peers = List<ComputePeerCapabilityProfile>.unmodifiable(peers),
       jobs = List<ComputeDispatchedJob>.unmodifiable(jobs),
       domainReadiness = List<ComputeDiagnosticsDomainReadiness>.unmodifiable(
         domainReadiness,
       ),
       directRtcAvailable = false,
       directRtcPolicyReason =
           ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
       verifiedOnLinuxOnly = true,
       sixPlatformHardwareVerified = false;

  String get schemaVersion => schemaId;

  final String sessionId;
  final ComputeSessionRole localRole;
  final ComputeExecutionMode executionMode;
  final String? fallbackReason;
  final ComputeSessionScheduleSnapshot scheduleSnapshot;

  final List<ComputePeerCapabilityProfile> peers;
  final int onlinePeerCount;
  final int availableRemoteWorkerCount;
  final int gplBlockedPeerCount;

  final List<ComputeDispatchedJob> jobs;
  final int queuedJobs;
  final int runningJobs;
  final int completedJobs;
  final int cancelledJobs;

  final int rejectedLiveEventCount;
  final String? lastLiveErrorCode;
  final List<ComputeDiagnosticsDomainReadiness> domainReadiness;
  final int? snapshotAtMs;
  final String snapshotDigest;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;
  final String directRtcPolicyReason;

  /// Always `true`: verification is strictly cloud Linux local only.
  final bool verifiedOnLinuxOnly;

  /// Always `false`: six-platform real-device verification has not been run.
  final bool sixPlatformHardwareVerified;

  bool get hasLiveRemotePeers => onlinePeerCount > 0;
  bool get hasActiveWorkloads => jobs.isNotEmpty;
  bool get isStandaloneEmpty => peers.isEmpty && jobs.isEmpty;

  ComputeDiagnosticsDomainReadiness readinessFor(
    ComputeDiagnosticsDomain domain,
  ) {
    return domainReadiness[domain.index];
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaId,
    'sessionId': sessionId,
    'localRole': localRole.name,
    'executionMode': executionMode.name,
    'fallbackReason': fallbackReason,
    'directRtcAvailable': directRtcAvailable,
    'directRtcPolicyReason': directRtcPolicyReason,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
    'onlinePeerCount': onlinePeerCount,
    'availableRemoteWorkerCount': availableRemoteWorkerCount,
    'gplBlockedPeerCount': gplBlockedPeerCount,
    'peerIds': <String>[for (final p in peers) p.peerId],
    'queuedJobs': queuedJobs,
    'runningJobs': runningJobs,
    'completedJobs': completedJobs,
    'cancelledJobs': cancelledJobs,
    'jobIds': <String>[for (final j in jobs) j.requirement.jobId],
    'rejectedLiveEventCount': rejectedLiveEventCount,
    'lastLiveErrorCode': lastLiveErrorCode,
    'snapshotAtMs': snapshotAtMs,
    'domainReadiness': <Map<String, Object?>>[
      for (final d in domainReadiness) d.toJson(),
    ],
    'snapshotDigest': snapshotDigest,
  };
}

/// Stateless pure-Dart projector from live XD10 coordinator state and optional
/// runtime telemetry to [ComputeSessionDiagnosticsSnapshot].
abstract final class ComputeSessionDiagnosticsAdapter {
  static ComputeSessionDiagnosticsSnapshot project({
    required ComputeSessionCoordinator coordinator,
    ComputeSessionScheduleSnapshot? liveScheduleOverride,
    int rejectedLiveEventCount = 0,
    String? lastLiveErrorCode,
    ComputeSessionTelemetryInputs telemetry =
        const ComputeSessionTelemetryInputs(),
  }) {
    if (rejectedLiveEventCount < 0) {
      throw ArgumentError.value(
        rejectedLiveEventCount,
        'rejectedLiveEventCount',
        'rejectedLiveEventCount must be >= 0',
      );
    }
    if (telemetry.snapshotAtMs != null && telemetry.snapshotAtMs! < 0) {
      throw ArgumentError.value(
        telemetry.snapshotAtMs,
        'telemetry.snapshotAtMs',
        'snapshotAtMs must be >= 0',
      );
    }
    if (liveScheduleOverride != null &&
        liveScheduleOverride.sessionId != coordinator.sessionId) {
      throw ArgumentError.value(
        liveScheduleOverride.sessionId,
        'liveScheduleOverride.sessionId',
        'Cross-session schedule override rejected: expected '
            '${coordinator.sessionId}, got ${liveScheduleOverride.sessionId}',
      );
    }

    final schedule = liveScheduleOverride ?? coordinator.toScheduleSnapshot();
    final peers = List<ComputePeerCapabilityProfile>.from(coordinator.peers)
      ..sort((a, b) => a.peerId.compareTo(b.peerId));
    final jobs = List<ComputeDispatchedJob>.from(coordinator.jobs);

    var onlinePeers = 0;
    var availableWorkers = 0;
    var gplBlockedPeers = 0;
    for (final peer in peers) {
      if (peer.online) {
        onlinePeers += 1;
      }
      if (peer.gplBlocked) {
        gplBlockedPeers += 1;
      }
      if (peer.online &&
          peer.acceptsRemoteJobs &&
          !peer.gplBlocked &&
          (peer.hasLgplHardwareLane || peer.hasLgplCpuLane) &&
          peer.maxConcurrentJobs > 0) {
        availableWorkers += 1;
      }
    }

    final normalizedErrorCode = lastLiveErrorCode?.trim().isEmpty == true
        ? null
        : lastLiveErrorCode?.trim();

    final readiness = _buildDomainReadiness(
      schedule: schedule,
      peers: peers,
      onlinePeers: onlinePeers,
      jobs: jobs,
      telemetry: telemetry,
    );

    final canonicalPayload = <String, Object?>{
      'schemaVersion': ComputeSessionDiagnosticsSnapshot.schemaId,
      'sessionId': coordinator.sessionId,
      'localRole': schedule.localRole.name,
      'executionMode': schedule.executionMode.name,
      'fallbackReason': schedule.fallbackReason,
      'directRtcAvailable': false,
      'directRtcPolicyReason':
          ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
      'onlinePeerCount': onlinePeers,
      'availableRemoteWorkerCount': availableWorkers,
      'gplBlockedPeerCount': gplBlockedPeers,
      'peerIds': <String>[for (final p in peers) p.peerId],
      'queuedJobs': schedule.queuedJobs,
      'runningJobs': schedule.runningJobs,
      'completedJobs': schedule.completedJobs,
      'cancelledJobs': schedule.cancelledJobs,
      'jobIds': <String>[for (final j in jobs) j.requirement.jobId],
      'rejectedLiveEventCount': rejectedLiveEventCount,
      'lastLiveErrorCode': normalizedErrorCode,
      'snapshotAtMs': telemetry.snapshotAtMs,
      'domainReadiness': <Map<String, Object?>>[
        for (final d in readiness) d.toJson(),
      ],
    };
    final digest = crypto.sha256
        .convert(utf8.encode(jsonEncode(canonicalPayload)))
        .toString();

    return ComputeSessionDiagnosticsSnapshot._(
      sessionId: coordinator.sessionId,
      localRole: schedule.localRole,
      executionMode: schedule.executionMode,
      fallbackReason: schedule.fallbackReason,
      scheduleSnapshot: schedule,
      peers: peers,
      onlinePeerCount: onlinePeers,
      availableRemoteWorkerCount: availableWorkers,
      gplBlockedPeerCount: gplBlockedPeers,
      jobs: jobs,
      queuedJobs: schedule.queuedJobs,
      runningJobs: schedule.runningJobs,
      completedJobs: schedule.completedJobs,
      cancelledJobs: schedule.cancelledJobs,
      rejectedLiveEventCount: rejectedLiveEventCount,
      lastLiveErrorCode: normalizedErrorCode,
      domainReadiness: readiness,
      snapshotAtMs: telemetry.snapshotAtMs,
      snapshotDigest: digest,
    );
  }

  static List<ComputeDiagnosticsDomainReadiness> _buildDomainReadiness({
    required ComputeSessionScheduleSnapshot schedule,
    required List<ComputePeerCapabilityProfile> peers,
    required int onlinePeers,
    required List<ComputeDispatchedJob> jobs,
    required ComputeSessionTelemetryInputs telemetry,
  }) {
    // 1. sessionSchedule
    final ComputeDiagnosticsDomainReadiness sessionSchedule;
    if (peers.isEmpty && schedule.connectedPeerCount == 0) {
      sessionSchedule = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.sessionSchedule,
        state: ComputeDiagnosticsDataState.emptyNoPeers,
        reason:
            schedule.fallbackReason ??
            'No remote peers registered in this session; running in local fallback.',
        itemCount: 0,
      );
    } else {
      final count = peers.isNotEmpty ? peers.length : schedule.connectedPeerCount;
      sessionSchedule = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.sessionSchedule,
        state: ComputeDiagnosticsDataState.live,
        reason:
            '$onlinePeers online peer(s) registered in session ${schedule.sessionId}.',
        itemCount: count,
      );
    }

    // 2. workloadPartition
    final ComputeDiagnosticsDomainReadiness workloadPartition;
    final prioritized = telemetry.prioritizedWorkloads;
    if (telemetry.activePartitionPlan != null) {
      workloadPartition = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.workloadPartition,
        state: ComputeDiagnosticsDataState.live,
        reason:
            'Active partition plan ${telemetry.activePartitionPlan!.workloadId} ready.',
        itemCount: telemetry.activePartitionPlan!.chunks.length,
      );
    } else if (prioritized != null && prioritized.isNotEmpty) {
      workloadPartition = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.workloadPartition,
        state: ComputeDiagnosticsDataState.live,
        reason: '${prioritized.length} prioritized workload(s) queued.',
        itemCount: prioritized.length,
      );
    } else if (jobs.isNotEmpty) {
      workloadPartition = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.workloadPartition,
        state: ComputeDiagnosticsDataState.live,
        reason: '${jobs.length} dispatched compute job(s) recorded in session.',
        itemCount: jobs.length,
      );
    } else {
      workloadPartition = const ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.workloadPartition,
        state: ComputeDiagnosticsDataState.emptyNoWorkloads,
        reason:
            'No compute workloads or partition plans active in this session.',
        itemCount: 0,
      );
    }

    // 3. chunkAssemblyAndRetry
    final ComputeDiagnosticsDomainReadiness chunkAssemblyAndRetry;
    if (telemetry.activeAssemblyReport != null) {
      chunkAssemblyAndRetry = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.chunkAssemblyAndRetry,
        state: ComputeDiagnosticsDataState.live,
        reason:
            'Chunk assembly report collected for ${telemetry.activeAssemblyReport!.workloadId}.',
        itemCount: telemetry.activeAssemblyReport!.totalChunkCount,
      );
    } else {
      chunkAssemblyAndRetry = const ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.chunkAssemblyAndRetry,
        state: ComputeDiagnosticsDataState.notCollected,
        reason:
            'Chunk assembly and retry telemetry has not been collected in this session.',
        itemCount: 0,
      );
    }

    // 4. leaseWatchdogAndQuarantine
    final ComputeDiagnosticsDomainReadiness leaseWatchdogAndQuarantine;
    final heartbeats = telemetry.peerHeartbeats;
    final leases = telemetry.activeLeases;
    if (heartbeats != null &&
        heartbeats.isNotEmpty &&
        leases != null &&
        telemetry.snapshotAtMs != null) {
      leaseWatchdogAndQuarantine = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine,
        state: ComputeDiagnosticsDataState.live,
        reason:
            'Heartbeat (${heartbeats.length}) and lease (${leases.length}) telemetry collected at ${telemetry.snapshotAtMs}ms.',
        itemCount: heartbeats.length,
      );
    } else if ((heartbeats != null && heartbeats.isNotEmpty) ||
        (leases != null && leases.isNotEmpty)) {
      leaseWatchdogAndQuarantine = const ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine,
        state: ComputeDiagnosticsDataState.notCollected,
        reason:
            'Lease watchdog requires heartbeats, activeLeases, and explicit snapshotAtMs (wall clock forbidden).',
        itemCount: 0,
      );
    } else {
      leaseWatchdogAndQuarantine = const ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine,
        state: ComputeDiagnosticsDataState.notCollected,
        reason:
            'Peer heartbeat and chunk lease telemetry has not been collected in this session.',
        itemCount: 0,
      );
    }

    // 5. auditBundleAndHandoff
    final ComputeDiagnosticsDomainReadiness auditBundleAndHandoff;
    final receipts = telemetry.finalizationReceipts;
    if (receipts != null && receipts.isNotEmpty) {
      auditBundleAndHandoff = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.auditBundleAndHandoff,
        state: ComputeDiagnosticsDataState.live,
        reason:
            '${receipts.length} workload finalization receipt(s) collected for session audit.',
        itemCount: receipts.length,
      );
    } else if (telemetry.baselineAuditBundle != null) {
      auditBundleAndHandoff = ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.auditBundleAndHandoff,
        state: ComputeDiagnosticsDataState.live,
        reason:
            'Baseline session audit bundle ${telemetry.baselineAuditBundle!.sessionId} available.',
        itemCount: telemetry.baselineAuditBundle!.totalWorkloadCount,
      );
    } else {
      auditBundleAndHandoff = const ComputeDiagnosticsDomainReadiness(
        domain: ComputeDiagnosticsDomain.auditBundleAndHandoff,
        state: ComputeDiagnosticsDataState.notCollected,
        reason:
            'No workload finalization receipts or baseline audit bundle collected yet.',
        itemCount: 0,
      );
    }

    return <ComputeDiagnosticsDomainReadiness>[
      sessionSchedule,
      workloadPartition,
      chunkAssemblyAndRetry,
      leaseWatchdogAndQuarantine,
      auditBundleAndHandoff,
    ];
  }
}
