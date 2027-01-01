/// P0-A UI Batch 26: Main-shell inline collapsible host for all 11 XD10
/// cross-device compute dispatch & audit strips. Pure Flutter Web-safe;
/// permanently displays 3 non-dismissible honesty lock badges; honest
/// standalone/uncollected empty state when no live session telemetry exists.
library;

import 'dart:async';
import 'dart:convert';

import 'package:studio_editor_ui/workbench_shell_modelpack_dock_host_hub_5panels_i18n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_panels_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_editor_ui/cross_device_audit_handoff_comparator_strip.dart';
import 'package:studio_editor_ui/cross_device_chunk_assembly_strip.dart';
import 'package:studio_editor_ui/cross_device_chunk_retry_orchestrator_strip.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/cross_device_lease_watchdog_strip.dart';
import 'package:studio_editor_ui/cross_device_multi_workload_scheduler_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_drain_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_quarantine_strip.dart';
import 'package:studio_editor_ui/cross_device_session_audit_bundle_strip.dart';
import 'package:studio_editor_ui/cross_device_workload_checkpoint_resume_strip.dart';
import 'package:studio_editor_ui/cross_device_workload_partition_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_chunk_retry_orchestrator.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';
import 'package:studio_peer_ui/compute_session_fleet_audit_trail.dart';
import 'package:studio_peer_ui/compute_session_fleet_control_loop.dart';
import 'package:studio_peer_ui/compute_session_fleet_live_transport_bridge.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';
import 'package:studio_peer_ui/compute_session_fleet_wire_mesh.dart';
import 'package:studio_peer_ui/compute_session_fleet_remediation_coordinator_bridge.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_stream_bridge.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

/// Optional real XD10 cross-device session telemetry / artifacts injected from
/// the host or `ComputeSessionDiagnosticsAdapter`. Omitted fields remain
/// unrendered (honest standalone / notCollected state; never faked).
class CrossDeviceDiagnosticsData {
  const CrossDeviceDiagnosticsData({
    this.initialRole = ComputeSessionRole.standalone,
    this.peers = const <ComputePeerCapabilityProfile>[],
    this.partitionRequest,
    this.chunkAssembler,
    this.partitionPlan,
    this.assemblyReport,
    this.retryPlan,
    this.heartbeats,
    this.activeLeases,
    this.watchdogNowMs,
    this.heartbeatTimeoutMs = 5000,
    this.chunkLeaseTtlMs = 15000,
    this.multiWorkloads,
    this.finalizationReceipts,
    this.baselineAuditBundle,
    this.candidateAuditBundle,
    this.watchdogReport,
    this.quarantinePolicy,
    this.fleetSummary,
    this.fleetRemediationPlan,
    this.fleetExecutionReport,
    this.fleetCoordinatorSyncReport,
    this.controlLoopSnapshot,
    this.liveTransportBridge,
    this.auditTrail,
    this.wireMesh,
    this.chaosReport,
  });

  final ComputeSessionRole initialRole;
  final List<ComputePeerCapabilityProfile> peers;
  final ComputeWorkloadPartitionRequest? partitionRequest;
  final ComputeWorkloadChunkAssembler? chunkAssembler;
  final ComputeWorkloadPartitionPlan? partitionPlan;
  final ComputeWorkloadAssemblyReport? assemblyReport;
  final ComputeChunkRetryPlan? retryPlan;
  final List<ComputePeerHeartbeatSample>? heartbeats;
  final List<ComputeChunkLeaseSample>? activeLeases;
  final int? watchdogNowMs;
  final int heartbeatTimeoutMs;
  final int chunkLeaseTtlMs;
  final List<ComputePrioritizedWorkloadSpec>? multiWorkloads;
  final List<ComputeWorkloadFinalizationReceipt>? finalizationReceipts;
  final ComputeSessionAuditBundle? baselineAuditBundle;
  final ComputeSessionAuditBundle? candidateAuditBundle;
  final ComputeSessionLeaseWatchdogReport? watchdogReport;
  final ComputePeerQuarantinePolicy? quarantinePolicy;
  final ComputeSessionDiagnosticsFleetSummary? fleetSummary;
  final ComputeSessionFleetRemediationPlan? fleetRemediationPlan;
  final ComputeSessionFleetRemediationExecutionReport? fleetExecutionReport;
  final ComputeSessionFleetCoordinatorSyncReport? fleetCoordinatorSyncReport;
  final ComputeSessionFleetControlLoopSnapshot? controlLoopSnapshot;
  final ComputeSessionFleetLiveTransportBridge? liveTransportBridge;
  final ComputeSessionFleetAuditTrail? auditTrail;
  final ComputeSessionFleetWireMesh? wireMesh;
  final ComputeSessionFleetChaosReport? chaosReport;

  bool get hasAnyArtifact =>
      partitionRequest != null ||
      chunkAssembler != null ||
      (partitionPlan != null && assemblyReport != null) ||
      (multiWorkloads != null && multiWorkloads!.isNotEmpty) ||
      (finalizationReceipts != null && finalizationReceipts!.isNotEmpty) ||
      (baselineAuditBundle != null && candidateAuditBundle != null) ||
      (watchdogReport != null && quarantinePolicy != null) ||
      fleetSummary != null ||
      fleetRemediationPlan != null ||
      fleetExecutionReport != null ||
      fleetCoordinatorSyncReport != null ||
      controlLoopSnapshot != null ||
      liveTransportBridge != null ||
      auditTrail != null ||
      wireMesh != null ||
      chaosReport != null;

  List<String> get activeStripIds => <String>[
    if (partitionRequest != null) 'workload_partition',
    if (chunkAssembler != null) 'chunk_assembly',
    if (partitionPlan != null && assemblyReport != null) 'chunk_retry_orchestrator',
    if (retryPlan != null) 'workload_checkpoint_resume',
    if (heartbeats != null || activeLeases != null) 'lease_watchdog',
    if (multiWorkloads != null && multiWorkloads!.isNotEmpty) 'multi_workload_scheduler',
    if (finalizationReceipts != null && finalizationReceipts!.isNotEmpty) 'execution_finalizer',
    if (baselineAuditBundle != null && candidateAuditBundle != null) 'audit_handoff_comparator',
    if (watchdogReport != null && quarantinePolicy != null) 'peer_quarantine',
    if (fleetSummary != null ||
        fleetRemediationPlan != null ||
        fleetExecutionReport != null ||
        fleetCoordinatorSyncReport != null ||
        controlLoopSnapshot != null ||
        liveTransportBridge != null ||
        auditTrail != null ||
        wireMesh != null ||
        chaosReport != null)
      'fleet_diagnostics',
  ];

  Map<String, Object?> toDeterministicEvidenceMap({
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    bool liveBound = false,
  }) => CrossDeviceDispatchDiagnosticsDock.buildDeterministicEvidenceMap(
    this,
    diagnosticsSnapshot: diagnosticsSnapshot,
    liveBound: liveBound,
  );

  String toDeterministicEvidenceJson({
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    bool liveBound = false,
  }) => CrossDeviceDispatchDiagnosticsDock.buildDeterministicEvidenceJson(
    this,
    diagnosticsSnapshot: diagnosticsSnapshot,
    liveBound: liveBound,
  );

  static const ComputePeerQuarantinePolicy _defaultQuarantinePolicy =
      ComputePeerQuarantinePolicy(
        baseCooldownMs: 5000,
        maxCooldownMs: 60000,
        requiredHealthyHeartbeatsForReadmission: 2,
        maxEvacuationsBeforeManualHold: 3,
        probationMaxConcurrentJobs: 1,
      );

  /// Purely projects real [ComputeSessionTelemetryInputs] into a
  /// [CrossDeviceDiagnosticsData] for the main-shell 11-strip dock.
  ///
  /// Returns `null` when [telemetry] is `null` or contains no real renderable
  /// artifact (preserving the honest empty state). Deterministic only: never
  /// reads wall-clock time or creates timers. Throws [ArgumentError] on
  /// malformed telemetry so callers can fail closed.
  static CrossDeviceDiagnosticsData? fromSessionTelemetry({
    required String sessionId,
    required ComputeSessionRole localRole,
    required List<ComputePeerCapabilityProfile> peers,
    required ComputeSessionTelemetryInputs? telemetry,
    int heartbeatTimeoutMs = 5000,
    int chunkLeaseTtlMs = 15000,
  }) {
    if (telemetry == null) return null;

    final plan = telemetry.activePartitionPlan;
    final assembly = telemetry.activeAssemblyReport;
    final heartbeats =
        telemetry.peerHeartbeats ?? const <ComputePeerHeartbeatSample>[];
    final leases =
        telemetry.activeLeases ?? const <ComputeChunkLeaseSample>[];
    final nowMs = telemetry.snapshotAtMs;
    final workloads =
        telemetry.prioritizedWorkloads ??
        const <ComputePrioritizedWorkloadSpec>[];
    final receipts =
        telemetry.finalizationReceipts ??
        const <ComputeWorkloadFinalizationReceipt>[];
    final baselineBundle = telemetry.baselineAuditBundle;

    if (nowMs != null && nowMs < 0) {
      throw ArgumentError.value(
        nowMs,
        'snapshotAtMs',
        'snapshotAtMs must be non-negative',
      );
    }

    ComputeSessionLeaseWatchdogReport? watchdogReport;
    ComputePeerQuarantinePolicy? quarantinePolicy;
    if (plan != null &&
        assembly != null &&
        heartbeats.isNotEmpty &&
        leases.isNotEmpty &&
        nowMs != null) {
      watchdogReport = ComputeSessionLeaseWatchdog.evaluate(
        partitionPlan: plan,
        assemblyReport: assembly,
        peers: peers,
        heartbeats: heartbeats,
        activeLeases: leases,
        nowMs: nowMs,
        heartbeatTimeoutMs: heartbeatTimeoutMs,
        chunkLeaseTtlMs: chunkLeaseTtlMs,
        localRoleOverride: localRole,
      );
      quarantinePolicy = _defaultQuarantinePolicy;
    }

    ComputeSessionAuditBundle? candidateBundle;
    if (receipts.isNotEmpty && baselineBundle != null) {
      candidateBundle = ComputeSessionAuditBundleBuilder.build(
        sessionId: sessionId,
        finalizationReceipts: receipts,
      );
    }

    final projected = CrossDeviceDiagnosticsData(
      initialRole: localRole,
      peers: List<ComputePeerCapabilityProfile>.unmodifiable(peers),
      partitionPlan: plan,
      assemblyReport: assembly,
      heartbeats: heartbeats.isEmpty
          ? null
          : List<ComputePeerHeartbeatSample>.unmodifiable(heartbeats),
      activeLeases: leases.isEmpty
          ? null
          : List<ComputeChunkLeaseSample>.unmodifiable(leases),
      watchdogNowMs: nowMs,
      heartbeatTimeoutMs: heartbeatTimeoutMs,
      chunkLeaseTtlMs: chunkLeaseTtlMs,
      multiWorkloads: workloads.isEmpty
          ? null
          : List<ComputePrioritizedWorkloadSpec>.unmodifiable(workloads),
      finalizationReceipts: receipts.isEmpty
          ? null
          : List<ComputeWorkloadFinalizationReceipt>.unmodifiable(receipts),
      baselineAuditBundle: baselineBundle,
      candidateAuditBundle: candidateBundle,
      watchdogReport: watchdogReport,
      quarantinePolicy: quarantinePolicy,
      fleetSummary: telemetry.fleetSummary,
      fleetRemediationPlan: telemetry.fleetRemediationPlan,
      fleetExecutionReport: telemetry.fleetExecutionReport,
      fleetCoordinatorSyncReport: telemetry.fleetCoordinatorSyncReport,
      controlLoopSnapshot: telemetry.controlLoopSnapshot,
      liveTransportBridge: telemetry.liveTransportBridge,
      auditTrail: telemetry.auditTrail,
      wireMesh: telemetry.wireMesh,
      chaosReport: telemetry.chaosReport,
    );
    return projected.hasAnyArtifact ? projected : null;
  }
}

/// Immutable reactive telemetry bundle consumed by
/// [CrossDeviceDispatchDiagnosticsDock.bundleListenable].
final class CrossDeviceDispatchLiveBundle {
  const CrossDeviceDispatchLiveBundle({
    this.data,
    this.diagnosticsSnapshot,
    this.connectedPeerCountOverride,
    this.localRoleOverride,
    this.lastErrorCode,
    this.rejectedUpdateCount = 0,
  });

  final CrossDeviceDiagnosticsData? data;
  final ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot;
  final int? connectedPeerCountOverride;
  final ComputeSessionRole? localRoleOverride;
  final String? lastErrorCode;
  final int rejectedUpdateCount;

  // Hard-locked honesty invariants (never overridable).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;
  bool get verifiedOnLinuxOnly => true;
}

/// 100% Web-safe fail-closed live session controller bridging real host
/// [ComputeSessionTelemetryInputs] (or [ComputeSessionShellTelemetryStreamBridge])
/// into [CrossDeviceDispatchDiagnosticsDock.bundleListenable].
final class CrossDeviceDispatchLiveSessionController {
  CrossDeviceDispatchLiveSessionController({
    required this.sessionId,
    this.initialRole = ComputeSessionRole.standalone,
    this.heartbeatTimeoutMs = 5000,
    this.chunkLeaseTtlMs = 15000,
  });

  final String sessionId;
  final ComputeSessionRole initialRole;
  final int heartbeatTimeoutMs;
  final int chunkLeaseTtlMs;

  final ValueNotifier<CrossDeviceDispatchLiveBundle?> _notifier =
      ValueNotifier<CrossDeviceDispatchLiveBundle?>(null);
  StreamSubscription<ComputeSessionTelemetryInputs?>? _streamSubscription;

  int _acceptedUpdateCount = 0;
  int _rejectedUpdateCount = 0;
  String? _lastErrorCode;
  bool _disposed = false;

  ValueListenable<CrossDeviceDispatchLiveBundle?> get bundleListenable =>
      _notifier;
  int get acceptedUpdateCount => _acceptedUpdateCount;
  int get rejectedUpdateCount => _rejectedUpdateCount;
  String? get lastErrorCode => _lastErrorCode;
  bool get isDisposed => _disposed;

  // Hard-locked honesty invariants (never overridable).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;
  bool get verifiedOnLinuxOnly => true;

  /// Projects real host [telemetry] into [bundleListenable].
  ///
  /// Fail-closed:
  /// - If [isDisposed], records `CONTROLLER_DISPOSED` and returns `false`.
  /// - If projection throws [ArgumentError] (e.g., negative `snapshotAtMs`),
  ///   preserves the previous valid bundle without dirty notifications,
  ///   increments [rejectedUpdateCount], records `INVALID_TELEMETRY`, and
  ///   returns `false`.
  /// - If [telemetry] is `null` or produces no real artifact and
  ///   [diagnosticsSnapshot] is `null`, emits `null` (honest standalone empty).
  bool publishTelemetry({
    required List<ComputePeerCapabilityProfile> peers,
    required ComputeSessionTelemetryInputs? telemetry,
    ComputeSessionRole? localRole,
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
  }) {
    if (_disposed) {
      _lastErrorCode = 'CONTROLLER_DISPOSED';
      return false;
    }

    final effectiveRole = localRole ?? initialRole;
    final CrossDeviceDiagnosticsData? projected;
    try {
      projected = CrossDeviceDiagnosticsData.fromSessionTelemetry(
        sessionId: sessionId,
        localRole: effectiveRole,
        peers: peers,
        telemetry: telemetry,
        heartbeatTimeoutMs: heartbeatTimeoutMs,
        chunkLeaseTtlMs: chunkLeaseTtlMs,
      );
    } on ArgumentError {
      _rejectedUpdateCount += 1;
      _lastErrorCode = 'INVALID_TELEMETRY';
      return false;
    }

    _acceptedUpdateCount += 1;
    _lastErrorCode = null;
    if (projected == null && diagnosticsSnapshot == null) {
      _notifier.value = null;
      return true;
    }

    _notifier.value = CrossDeviceDispatchLiveBundle(
      data: projected,
      diagnosticsSnapshot: diagnosticsSnapshot,
      connectedPeerCountOverride: peers.length,
      localRoleOverride: effectiveRole,
      lastErrorCode: null,
      rejectedUpdateCount: _rejectedUpdateCount,
    );
    return true;
  }

  /// Subscribes to a [ComputeSessionShellTelemetryStreamBridge], projecting its
  /// current [ComputeSessionShellTelemetryStreamBridge.latestTelemetry] once
  /// and forwarding subsequent events (with fail-closed `onError` containment).
  bool attachStreamBridge(
    ComputeSessionShellTelemetryStreamBridge bridge, {
    required List<ComputePeerCapabilityProfile> peers,
    ComputeSessionRole? localRole,
  }) {
    if (_disposed) {
      _lastErrorCode = 'CONTROLLER_DISPOSED';
      return false;
    }
    publishTelemetry(
      peers: peers,
      telemetry: bridge.latestTelemetry,
      localRole: localRole,
    );
    return attachTelemetryStream(
      bridge.events,
      peers: peers,
      localRole: localRole,
    );
  }

  /// Subscribes to a raw [ComputeSessionTelemetryInputs] stream with
  /// fail-closed `onError` containment so stream faults never bubble to UI.
  bool attachTelemetryStream(
    Stream<ComputeSessionTelemetryInputs?> stream, {
    required List<ComputePeerCapabilityProfile> peers,
    ComputeSessionRole? localRole,
  }) {
    if (_disposed) {
      _lastErrorCode = 'CONTROLLER_DISPOSED';
      return false;
    }
    _streamSubscription?.cancel();
    final frozenPeers = List<ComputePeerCapabilityProfile>.unmodifiable(peers);
    _streamSubscription = stream.listen(
      (ComputeSessionTelemetryInputs? telemetry) {
        if (_disposed) return;
        publishTelemetry(
          peers: frozenPeers,
          telemetry: telemetry,
          localRole: localRole,
        );
      },
      onError: (Object _, StackTrace _) {
        if (_disposed) return;
        _rejectedUpdateCount += 1;
        _lastErrorCode = 'STREAM_ERROR';
      },
    );
    return true;
  }

  /// Resets live telemetry back to honest standalone empty state (`null`).
  /// Safe no-op after [dispose].
  void resetToStandalone() {
    if (_disposed) return;
    _lastErrorCode = null;
    _notifier.value = null;
  }

  /// Idempotent cleanup: cancels any stream subscription and disposes the
  /// internal notifier exactly once.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _streamSubscription?.cancel();
    _streamSubscription = null;
    _notifier.dispose();
  }
}

/// Inline collapsible cross-device dispatch & audit host mounted inside
/// `DevicePairingPanel`.
class CrossDeviceDispatchDiagnosticsDock extends StatefulWidget {
  static const technicalMetaLtrKey = Key('cross-device-dock-technical-meta-ltr');
  const CrossDeviceDispatchDiagnosticsDock({
    super.key,
    required this.sessionId,
    required this.localRole,
    required this.connectedPeerCount,
    this.data,
    this.diagnosticsSnapshot,
    this.bundleListenable,
    this.onResetLiveTelemetry,
    this.initiallyExpanded = false,
    this.batchProgressSnapshotJson,
  });

  static const int supportedStripCount = 11;
  static const Key dockKey = Key('cross-device-dispatch-diagnostics-dock');
  static const Key toggleHeaderKey = Key(
    'cross-device-dispatch-diagnostics-dock-toggle',
  );
  static const Key emptyStateKey = Key(
    'cross-device-dispatch-diagnostics-dock-empty',
  );
  static const Key readinessCardKey = Key(
    'cross-device-diagnostics-readiness-card',
  );
  static const Key digestToggleKey = Key(
    'cross-device-diagnostics-digest-toggle',
  );
  static const Key resetLiveButtonKey = Key(
    'cross-device-dispatch-live-reset-button',
  );
  static const Key evidenceToggleKey = Key(
    'cross-device-dispatch-evidence-json-toggle',
  );
  static const Key evidenceCopyButtonKey = Key(
    'cross-device-dispatch-evidence-json-copy-button',
  );
  static const Key batchProgressCardKey = Key(
    'cross-device-dispatch-batch-progress-card',
  );
  static const Key batchProgressPolicyAlertKey = Key(
    'cross-device-dispatch-batch-progress-policy-alert',
  );
  static const Key evidenceJsonPreviewKey = Key(
    'cross-device-dispatch-evidence-json-preview',
  );
  static const Key evidenceCopiedBadgeKey = Key(
    'cross-device-dispatch-evidence-json-copied-badge',
  );
  static const Key statusBadgeKey = Key('cross-device-dock-status-badge');
  static const Key copySummaryKey = Key('cross-device-dock-copy-summary');
  static const Key copiedBadgeKey = Key('cross-device-dock-copied-badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'physicalDeviceVerified=false',
    'previewExportConsistent=false',
  ];

  static String _resolveDockStatusLabel(
    CrossDeviceDiagnosticsData? data, {
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    ComputeSessionRole effectiveRole = ComputeSessionRole.standalone,
    int effectivePeerCount = 0,
    bool isLiveStreamBound = false,
    CrossDevicePanelsStrings? strings,
  }) {
    final s = strings ?? CrossDevicePanelsStrings.forLocale(StudioUiLocale.zhHans);
    final hasAlert =
        (data?.fleetSummary?.policyViolationCount ?? 0) > 0 ||
        data?.fleetSummary?.receiverClosed == true ||
        (data?.watchdogReport?.evacuatedPeerIds.isNotEmpty ?? false) ||
        (data?.watchdogReport?.expiredLeaseJobIds.isNotEmpty ?? false);
    if (hasAlert) {
      return s.dockStatusAlert;
    }
    final isLiveRunning =
        (isLiveStreamBound &&
            ((data?.hasAnyArtifact ?? false) || diagnosticsSnapshot != null)) ||
        data?.controlLoopSnapshot != null;
    if (isLiveRunning) {
      return s.dockStatusLive;
    }
    final isOnline =
        (data?.peers.isNotEmpty ?? false) ||
        (data?.hasAnyArtifact ?? false) ||
        effectivePeerCount > 0;
    if (isOnline) {
      return s.dockStatusOnline;
    }
    final isIdleReady =
        data != null &&
        (data.initialRole != ComputeSessionRole.standalone ||
            effectiveRole != ComputeSessionRole.standalone ||
            diagnosticsSnapshot != null);
    if (isIdleReady) {
      return s.dockStatusIdleReady;
    }
    return s.dockStatusStandalone;
  }

  static String buildDeterministicDockSummary(
    CrossDeviceDiagnosticsData data, {
    required bool isLiveStreamBound,
    required int activeStripCount,
  }) {
    final statusLabel = _resolveDockStatusLabel(
      data,
      effectiveRole: data.initialRole,
      effectivePeerCount: data.peers.length,
      isLiveStreamBound: isLiveStreamBound,
    );
    final buffer = StringBuffer()
      ..writeln('CrossDeviceDispatchDiagnosticsDockSummary')
      ..writeln('role=${data.initialRole.name}')
      ..writeln('peerCount=${data.peers.length}')
      ..writeln('activeStripCount=$activeStripCount')
      ..writeln('hasAnyArtifact=${data.hasAnyArtifact}')
      ..writeln('isLiveStreamBound=$isLiveStreamBound')
      ..writeln('statusLabel=$statusLabel');
    for (var i = 0; i < permanentHonestyLocks.length; i++) {
      final lock = permanentHonestyLocks[i];
      if (i == permanentHonestyLocks.length - 1) {
        buffer.write(lock);
      } else {
        buffer.writeln(lock);
      }
    }
    return buffer.toString();
  }

  static const String evidenceSchemaVersion =
      'studio.crossDeviceDispatchEvidenceSummary.v1';

  static Map<String, Object?> buildDeterministicEvidenceMap(
    CrossDeviceDiagnosticsData? data, {
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    bool liveBound = false,
  }) {
    final peers = data?.peers ?? const <ComputePeerCapabilityProfile>[];
    final onlinePeerCount = peers.where((p) => p.online).length;
    final acceptsRemotePeerCount = peers
        .where((p) => p.online && p.acceptsRemoteJobs)
        .length;
    return <String, Object?>{
      'schema': evidenceSchemaVersion,
      'liveBound': liveBound,
      'hasAnyArtifact': data?.hasAnyArtifact ?? false,
      'initialRole': (data?.initialRole ?? ComputeSessionRole.standalone).name,
      'peerCount': peers.length,
      'onlinePeerCount': onlinePeerCount,
      'acceptsRemotePeerCount': acceptsRemotePeerCount,
      'activeStripIds': data?.activeStripIds ?? const <String>[],
      'diagnosticsSnapshot': diagnosticsSnapshot == null
          ? null
          : <String, Object?>{
              'executionMode': diagnosticsSnapshot.executionMode.name,
              'onlinePeerCount': diagnosticsSnapshot.onlinePeerCount,
              'availableRemoteWorkerCount':
                  diagnosticsSnapshot.availableRemoteWorkerCount,
              'gplBlockedPeerCount': diagnosticsSnapshot.gplBlockedPeerCount,
              'queuedJobs': diagnosticsSnapshot.queuedJobs,
              'runningJobs': diagnosticsSnapshot.runningJobs,
              'completedJobs': diagnosticsSnapshot.completedJobs,
              'cancelledJobs': diagnosticsSnapshot.cancelledJobs,
              'rejectedLiveEventCount':
                  diagnosticsSnapshot.rejectedLiveEventCount,
              'lastLiveErrorCode': diagnosticsSnapshot.lastLiveErrorCode,
              'fallbackReason': diagnosticsSnapshot.fallbackReason,
              'snapshotDigest': diagnosticsSnapshot.snapshotDigest,
            },
      'honestyLocks': const <String, Object?>{
        'directRtcAvailable': false,
        'sixPlatformVerified': false,
        'previewExportConsistent': false,
        'physicalPresentationVerified': false,
        'verifiedOnCloudLinuxOnly': true,
        'i016ToI019Status': 'planned',
        'i020Status': 'partial',
      },
    };
  }

  static String buildDeterministicEvidenceJson(
    CrossDeviceDiagnosticsData? data, {
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    bool liveBound = false,
  }) => const JsonEncoder.withIndent('  ').convert(
    buildDeterministicEvidenceMap(
      data,
      diagnosticsSnapshot: diagnosticsSnapshot,
      liveBound: liveBound,
    ),
  );

  static const List<String> honestyLocks = m68DispatchDockHonestyLocksZh;

  final String sessionId;
  final ComputeSessionRole localRole;
  final int connectedPeerCount;
  final CrossDeviceDiagnosticsData? data;
  final ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot;
  final ValueListenable<CrossDeviceDispatchLiveBundle?>? bundleListenable;
  final VoidCallback? onResetLiveTelemetry;
  final bool initiallyExpanded;
  final Map<String, Object?>? batchProgressSnapshotJson;

  @override
  State<CrossDeviceDispatchDiagnosticsDock> createState() =>
      _CrossDeviceDispatchDiagnosticsDockState();
}

class _CrossDeviceDispatchDiagnosticsDockState
    extends State<CrossDeviceDispatchDiagnosticsDock> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDevicePanelsStrings get _s => CrossDevicePanelsStrings.of(context);

  late bool _expanded = widget.initiallyExpanded;
  bool _digestExpanded = false;
  bool _evidenceExpanded = false;
  bool _evidenceCopied = false;
  bool _summaryCopied = false;

  void _onLiveBundleChanged() {
    if (_summaryCopied && mounted) {
      setState(() => _summaryCopied = false);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.bundleListenable?.addListener(_onLiveBundleChanged);
  }

  @override
  void didUpdateWidget(covariant CrossDeviceDispatchDiagnosticsDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bundleListenable != oldWidget.bundleListenable) {
      oldWidget.bundleListenable?.removeListener(_onLiveBundleChanged);
      widget.bundleListenable?.addListener(_onLiveBundleChanged);
      _summaryCopied = false;
    }
    if (widget.data != oldWidget.data ||
        widget.diagnosticsSnapshot != oldWidget.diagnosticsSnapshot) {
      _summaryCopied = false;
    }
  }

  @override
  void dispose() {
    widget.bundleListenable?.removeListener(_onLiveBundleChanged);
    super.dispose();
  }

  Widget _buildEvidenceSection({
    required CrossDeviceDiagnosticsData? data,
    required ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    required bool liveBound,
  }) {
    final evidenceJson =
        CrossDeviceDispatchDiagnosticsDock.buildDeterministicEvidenceJson(
          data,
          diagnosticsSnapshot: diagnosticsSnapshot,
          liveBound: liveBound,
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            key: const Key('m68_dispatch_diagnostics_dock_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: Text(
              'RTC:FALSE · LOCKS:${CrossDeviceDispatchDiagnosticsDock.honestyLocks.length}',
              style: TextStyle(
                fontSize: 10,
                fontFamily: 'monospace',
                color: Color(EditingBayPalette.of(context).textSecondary),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MergeSemantics(
  child: Semantics(
    button: true,
    selected: _evidenceExpanded,
    child: InkWell(
                key: CrossDeviceDispatchDiagnosticsDock.evidenceToggleKey,
                onTap: () => setState(() { _evidenceExpanded = !_evidenceExpanded; _summaryCopied = false; }),
                borderRadius: BorderRadius.circular(6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_palette.surface),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Color(_palette.hairline),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _evidenceExpanded
                              ? Icons.expand_less
                              : Icons.data_object,
                          size: 16,
                          color: Color(_palette.textPrimary),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _evidenceExpanded ? _s.evidenceCollapse : _s.evidenceExpand,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(_palette.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
  ),
),
              MergeSemantics(
  child: Semantics(
    button: true,
    selected: _evidenceCopied,
    child: InkWell(
                key: CrossDeviceDispatchDiagnosticsDock.evidenceCopyButtonKey,
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: evidenceJson));
                  if (!mounted) return;
                  setState(() { _evidenceCopied = true; _summaryCopied = false; });
                },
                borderRadius: BorderRadius.circular(6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_palette.surface),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Color(_palette.hairline),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.copy,
                          size: 16,
                          color: Color(_palette.textPrimary),
                        ),
                        SizedBox(width: 6),
                        Text(
                          _s.copyEvidenceJson,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(_palette.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
  ),
),
              if (_evidenceCopied)
                Semantics(liveRegion: true, child: Container(
                  key: CrossDeviceDispatchDiagnosticsDock.evidenceCopiedBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Color(_palette.surface),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: Color(_palette.statusOk),
                    ),
                  ),
                  child: Text(
                    _s.copiedJson,
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(_palette.statusOk),
                    ),
                  ),
                )),
            ],
          ),
          if (_evidenceExpanded) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(_palette.surface),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: Color(_palette.hairline),
                ),
              ),
              child: SelectableText(
                evidenceJson,
                key: CrossDeviceDispatchDiagnosticsDock.evidenceJsonPreviewKey,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Color(_palette.textPrimary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  int _stateColor(ComputeDiagnosticsDataState state) => switch (state) {
    ComputeDiagnosticsDataState.live => _palette.statusOk,
    ComputeDiagnosticsDataState.emptyNoPeers => _palette.statusWarn,
    ComputeDiagnosticsDataState.emptyNoWorkloads => _palette.statusWarn,
    ComputeDiagnosticsDataState.notCollected => _palette.textSecondary,
  };

  Widget _buildReadinessCard(ComputeSessionDiagnosticsSnapshot snap) {
    final shortDigest = snap.snapshotDigest.length >= 16
        ? snap.snapshotDigest.substring(0, 16)
        : snap.snapshotDigest;
    return Container(
      key: CrossDeviceDispatchDiagnosticsDock.readinessCardKey,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(_palette.surface),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${_s.execModeLabel} ${snap.executionMode.name} · ${_s.onlinePeersLabel} ${snap.onlinePeerCount} · ${_s.availableWorkersLabel} ${snap.availableRemoteWorkerCount} · ${_s.gplBlockedLabel} ${snap.gplBlockedPeerCount}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(_palette.textPrimary),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${_s.jobsLabel} ${_s.queuedLabel} ${snap.queuedJobs} / ${_s.runningLabel} ${snap.runningJobs} / ${_s.completedLabel} ${snap.completedJobs} / ${_s.cancelledLabel} ${snap.cancelledJobs} · ${_s.rejectedLiveEventsLabel} ${snap.rejectedLiveEventCount}${snap.lastLiveErrorCode != null ? ' · ${_s.lastErrorLabel} ${snap.lastLiveErrorCode}' : ''}',
            style: TextStyle(
              fontSize: 11,
              color: Color(_palette.textSecondary),
            ),
          ),
          if (snap.fallbackReason != null && snap.fallbackReason!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '${_s.fallbackReasonLabel}${snap.fallbackReason}',
              style: TextStyle(
                fontSize: 11,
                color: Color(_palette.statusWarn),
              ),
            ),
          ],
          const SizedBox(height: 6),
          for (final entry in snap.domainReadiness)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_palette.canvas),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Color(_stateColor(entry.state))),
                    ),
                    child: Text(
                      '${entry.state.name} (${entry.itemCount})',
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(_stateColor(entry.state)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${entry.domain.name}：${entry.reason}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(_palette.textSecondary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          MergeSemantics(
  child: Semantics(
    button: true,
    selected: _digestExpanded,
    child: InkWell(
            key: CrossDeviceDispatchDiagnosticsDock.digestToggleKey,
            onTap: () => setState(() { _digestExpanded = !_digestExpanded; _summaryCopied = false; }),
            borderRadius: BorderRadius.circular(4),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _digestExpanded
                          ? _s.digestCollapse
                          : '${_s.digestExpandPrefix}$shortDigest${_s.digestExpandSuffix}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(_palette.textPrimary),
                      ),
                    ),
                    if (_digestExpanded) ...[
                      const SizedBox(height: 4),
                      Text(
                        snap.snapshotDigest,
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(_palette.textSecondary),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
  ),
),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Register direct Theme dependency so live skin/accent switches rebuild even inside ListenableBuilder/LayoutBuilder.
    EditingBayPalette.of(context);
    CrossDevicePanelsStrings.of(context);
    final listenable = widget.bundleListenable;
    if (listenable != null) {
      return ValueListenableBuilder<CrossDeviceDispatchLiveBundle?>(
        valueListenable: listenable,
        builder: (
          BuildContext context,
          CrossDeviceDispatchLiveBundle? bundle,
          Widget? _,
        ) {
          return _buildDockContent(
            d: bundle?.data,
            diagnosticsSnapshot: bundle?.diagnosticsSnapshot,
            effectiveRole: bundle?.localRoleOverride ?? widget.localRole,
            effectivePeerCount:
                bundle?.connectedPeerCountOverride ?? widget.connectedPeerCount,
          );
        },
      );
    }
    return _buildDockContent(
      d: widget.data,
      diagnosticsSnapshot: widget.diagnosticsSnapshot,
      effectiveRole: widget.localRole,
      effectivePeerCount: widget.connectedPeerCount,
    );
  }

  Widget _buildDockContent({
    required CrossDeviceDiagnosticsData? d,
    required ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    required ComputeSessionRole effectiveRole,
    required int effectivePeerCount,
  }) {
    final hasAny = d != null && d.hasAnyArtifact;
    return Container(
      key: CrossDeviceDispatchDiagnosticsDock.dockKey,
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: Color(_palette.canvas),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
  child: Semantics(
    button: true,
    selected: _expanded,
    child: InkWell(
            key: CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey,
            onTap: () => setState(() { _expanded = !_expanded; _summaryCopied = false; }),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.hub_outlined,
                      size: 18,
                      color: Color(_palette.textPrimary),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _s.dockTitle,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(_palette.textPrimary),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Directionality(
                            key: CrossDeviceDispatchDiagnosticsDock.technicalMetaLtrKey,
                            textDirection: TextDirection.ltr,
                            child: Text(
                              '${_s.sessionLabel} ${widget.sessionId} · ${_s.roleLabel} ${effectiveRole.name} · ${_s.onlineRemotePeersLabel} $effectivePeerCount',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(_palette.textSecondary),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: Color(_palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
  ),
),
          Builder(
            builder: (BuildContext context) {
              final isLiveBound = widget.bundleListenable != null;
              final statusLabel =
                  CrossDeviceDispatchDiagnosticsDock._resolveDockStatusLabel(
                d,
                diagnosticsSnapshot: diagnosticsSnapshot,
                effectiveRole: effectiveRole,
                effectivePeerCount: effectivePeerCount,
                isLiveStreamBound: isLiveBound,
                strings: _s,
              );
              final int statusColor;
              if (statusLabel == _s.dockStatusAlert) {
                statusColor = _palette.statusError;
              } else if (statusLabel == _s.dockStatusLive) {
                statusColor = _palette.statusOk;
              } else if (statusLabel == _s.dockStatusOnline) {
                statusColor = _palette.statusInfo;
              } else if (statusLabel == _s.dockStatusIdleReady) {
                statusColor = _palette.statusWarn;
              } else {
                statusColor = _palette.textSecondary;
              }
              final isStandaloneUncollected =
                  statusLabel == _s.dockStatusStandalone;
              final activeStripCount = d?.activeStripIds.length ?? 0;
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: CrossDeviceDispatchDiagnosticsDock.statusBadgeKey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Color(_palette.surfaceRaised),
                          borderRadius: BorderRadius.circular(
                            EditingBayTokens.cardRadius,
                          ),
                          border: Border.all(color: Color(statusColor)),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(statusColor),
                          ),
                        ),
                      ),
                    ),
                    if (!isStandaloneUncollected && d != null)
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          selected: _summaryCopied,
                          child: InkWell(
                            key: CrossDeviceDispatchDiagnosticsDock
                                .copySummaryKey,
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            onTap: () async {
                              final summaryText =
                                  CrossDeviceDispatchDiagnosticsDock
                                      .buildDeterministicDockSummary(
                                d,
                                isLiveStreamBound: isLiveBound,
                                activeStripCount: activeStripCount,
                              );
                              await Clipboard.setData(
                                ClipboardData(text: summaryText),
                              );
                              if (!mounted) return;
                              setState(() => _summaryCopied = true);
                            },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: EditingBayTokens.minTouch,
                                minHeight: EditingBayTokens.minTouch,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Color(_palette.surface),
                                  borderRadius: BorderRadius.circular(
                                    EditingBayTokens.cardRadius,
                                  ),
                                  border: Border.all(
                                    color: Color(
                                      _palette.hairline,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.copy_all_outlined,
                                      size: 16,
                                      color: Color(
                                        _palette.textPrimary,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      _s.copyDockSummary,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Color(
                                          _palette.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_summaryCopied)
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          key: CrossDeviceDispatchDiagnosticsDock.copiedBadgeKey,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Color(_palette.surface),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: Color(_palette.statusOk),
                            ),
                          ),
                          child: Text(
                            _s.copiedSummary,
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(_palette.statusOk),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_palette.surface),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: Color(_palette.statusWarn),
                      ),
                    ),
                    child: Text(
                      _s.translateDiagnosticsHonestyLock(lock),
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(_palette.statusWarn),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.onResetLiveTelemetry != null &&
                      (hasAny || diagnosticsSnapshot != null))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: MergeSemantics(
  child: Semantics(
    button: true,
    selected: false,
    child: InkWell(
                          key: CrossDeviceDispatchDiagnosticsDock
                              .resetLiveButtonKey,
                          onTap: () { if (_summaryCopied) { setState(() => _summaryCopied = false); } widget.onResetLiveTelemetry?.call(); },
                          borderRadius: BorderRadius.circular(6),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: 48,
                              minWidth: 48,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Color(_palette.surface),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: Color(_palette.hairline),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.refresh,
                                    size: 16,
                                    color: Color(_palette.textPrimary),
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    _s.resetLive,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(
                                        _palette.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
  ),
),
                      ),
                    ),
                  _buildEvidenceSection(
                    data: d,
                    diagnosticsSnapshot: diagnosticsSnapshot,
                    liveBound: widget.bundleListenable != null,
                  ),
                  if (diagnosticsSnapshot != null)
                    _buildReadinessCard(diagnosticsSnapshot),
                  if (widget.batchProgressSnapshotJson != null)
                    _buildBatchProgressTelemetryCard(
                      widget.batchProgressSnapshotJson!,
                    ),
                  !hasAny
                  ? Container(
                      key: CrossDeviceDispatchDiagnosticsDock.emptyStateKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Color(_palette.surface),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Color(_palette.hairline),
                        ),
                      ),
                      child: Text(
                        _s.standaloneEmptyNotice,
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(_palette.textSecondary),
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (d.partitionRequest != null) ...[
                          CrossDeviceWorkloadPartitionStrip(
                            sessionId: widget.sessionId,
                            initialRole: d.initialRole,
                            request: d.partitionRequest!,
                            peers: d.peers,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.chunkAssembler != null) ...[
                          CrossDeviceChunkAssemblyStrip(
                            assembler: d.chunkAssembler!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.partitionPlan != null &&
                            d.assemblyReport != null) ...[
                          CrossDeviceChunkRetryOrchestratorStrip(
                            partitionPlan: d.partitionPlan!,
                            assemblyReport: d.assemblyReport!,
                            localRole: d.initialRole,
                            availablePeers: d.peers,
                          ),
                          const SizedBox(height: 8),
                          CrossDeviceWorkloadCheckpointResumeStrip(
                            partitionPlan: d.partitionPlan!,
                            assemblyReport: d.assemblyReport!,
                            availablePeers: d.peers,
                            initialLocalRole: d.initialRole,
                          ),
                          const SizedBox(height: 8),
                          CrossDeviceExecutionFinalizerStrip(
                            partitionPlan: d.partitionPlan!,
                            assemblyReport: d.assemblyReport!,
                            retryPlan: d.retryPlan,
                          ),
                          const SizedBox(height: 8),
                          CrossDevicePeerDrainStrip(
                            partitionPlan: d.partitionPlan!,
                            assemblyReport: d.assemblyReport!,
                            availablePeers: d.peers,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.partitionPlan != null &&
                            d.assemblyReport != null &&
                            d.heartbeats != null &&
                            d.activeLeases != null &&
                            d.watchdogNowMs != null) ...[
                          CrossDeviceLeaseWatchdogStrip(
                            partitionPlan: d.partitionPlan!,
                            assemblyReport: d.assemblyReport!,
                            peers: d.peers,
                            heartbeats: d.heartbeats!,
                            activeLeases: d.activeLeases!,
                            nowMs: d.watchdogNowMs!,
                            heartbeatTimeoutMs: d.heartbeatTimeoutMs,
                            chunkLeaseTtlMs: d.chunkLeaseTtlMs,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.multiWorkloads != null &&
                            d.multiWorkloads!.isNotEmpty) ...[
                          CrossDeviceMultiWorkloadSchedulerStrip(
                            sessionId: widget.sessionId,
                            initialLocalRole: d.initialRole,
                            peers: d.peers,
                            workloads: d.multiWorkloads!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.finalizationReceipts != null &&
                            d.finalizationReceipts!.isNotEmpty) ...[
                          CrossDeviceSessionAuditBundleStrip(
                            sessionId: widget.sessionId,
                            finalizationReceipts: d.finalizationReceipts!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.baselineAuditBundle != null &&
                            d.candidateAuditBundle != null) ...[
                          CrossDeviceAuditHandoffComparatorStrip(
                            baseline: d.baselineAuditBundle!,
                            candidate: d.candidateAuditBundle!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.fleetSummary != null ||
                            d.fleetRemediationPlan != null ||
                            d.fleetExecutionReport != null ||
                            d.fleetCoordinatorSyncReport != null ||
                            d.controlLoopSnapshot != null ||
                            d.liveTransportBridge != null ||
                            d.auditTrail != null ||
                            d.wireMesh != null ||
                            d.chaosReport != null) ...[
                          CrossDeviceFleetDiagnosticsStrip(
                            summary:
                                d.fleetSummary ??
                                (d.controlLoopSnapshot ??
                                        d.liveTransportBridge?.lastSnapshot)
                                    ?.summary,
                            remediationPlan:
                                d.fleetRemediationPlan ??
                                (d.controlLoopSnapshot ??
                                        d.liveTransportBridge?.lastSnapshot)
                                    ?.remediationPlan,
                            executionReport:
                                d.fleetExecutionReport ??
                                (d.controlLoopSnapshot ??
                                        d.liveTransportBridge?.lastSnapshot)
                                    ?.executionReport,
                            coordinatorSyncReport:
                                d.fleetCoordinatorSyncReport ??
                                (d.controlLoopSnapshot ??
                                        d.liveTransportBridge?.lastSnapshot)
                                    ?.coordinatorSyncReport,
                            controlLoopSnapshot: d.controlLoopSnapshot,
                            liveTransportBridge: d.liveTransportBridge,
                            auditTrail: d.auditTrail,
                            wireMesh: d.wireMesh,
                            chaosReport: d.chaosReport,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.watchdogReport != null &&
                            d.quarantinePolicy != null)
                          CrossDevicePeerQuarantineStrip(
                            watchdogReport: d.watchdogReport!,
                            peers: d.peers,
                            policy: d.quarantinePolicy!,
                          ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBatchProgressTelemetryCard(Map<String, Object?> raw) {
    final directRtc = raw['directRtcAvailable'];
    if (directRtc == true) {
      return Semantics(
        liveRegion: true,
        child: Container(
          key: CrossDeviceDispatchDiagnosticsDock.batchProgressPolicyAlertKey,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Color(_palette.surfaceRaised),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: Color(_palette.statusError)),
          ),
          child: Text(
            _s.batchTelemetryBlockedRtc,
            style: TextStyle(
              color: Color(_palette.statusError),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final batchOpId = raw['batchOperationId'];
    final sequence = raw['sequence'];
    final totalChunks = raw['totalChunks'];
    final completedChunks = raw['completedChunks'];
    final failedChunks = raw['failedChunks'];
    final inFlightChunks = raw['inFlightChunks'];
    final cancelledChunks = raw['cancelledChunks'];
    final rawCircuits = raw['circuitStates'];
    final valid =
        directRtc == false &&
        batchOpId is String &&
        batchOpId.trim().isNotEmpty &&
        sequence is int &&
        sequence >= 1 &&
        totalChunks is int &&
        totalChunks >= 1 &&
        completedChunks is int &&
        completedChunks >= 0 &&
        failedChunks is int &&
        failedChunks >= 0 &&
        inFlightChunks is int &&
        inFlightChunks >= 0 &&
        cancelledChunks is int &&
        cancelledChunks >= 0 &&
        rawCircuits is Map;

    if (!valid) {
      return Semantics(
        liveRegion: true,
        child: Container(
          key: CrossDeviceDispatchDiagnosticsDock.batchProgressPolicyAlertKey,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Color(_palette.surfaceRaised),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: Color(_palette.statusWarn)),
          ),
          child: Text(
            _s.batchTelemetryMalformed,
            style: TextStyle(
              color: Color(_palette.statusWarn),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final circuitEntries = rawCircuits.entries
        .map((e) => '${e.key}: ${e.value}')
        .toList()
      ..sort();
    return Semantics(
      liveRegion: true,
      child: Container(
        key: CrossDeviceDispatchDiagnosticsDock.batchProgressCardKey,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Color(_palette.surfaceRaised),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: Color(_palette.hairline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_s.batchTelemetryTitlePrefix}$batchOpId${_s.batchTelemetrySeqPrefix}$sequence）',
              style: TextStyle(
                color: Color(_palette.textPrimary),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${_s.batchTelemetryCompletedLabel} $completedChunks/$totalChunks · ${_s.batchTelemetryInFlightLabel} $inFlightChunks · ${_s.batchTelemetryFailedLabel} $failedChunks · ${_s.batchTelemetryCancelledLabel} $cancelledChunks · ${_s.batchTelemetryDirectRtcDisabled}',
              style: TextStyle(
                color: Color(_palette.textSecondary),
                fontSize: 11,
              ),
            ),
            if (circuitEntries.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '${_s.batchTelemetryPeerCircuitLabel}${circuitEntries.join(' · ')}',
                style: TextStyle(
                  color: Color(_palette.textSecondary),
                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

}
