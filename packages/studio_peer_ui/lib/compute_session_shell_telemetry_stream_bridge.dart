/// Pure-Dart Web-safe reactive host telemetry stream bridge for wiring real
/// [ComputeSessionTelemetryInputs] updates into `StudioDesktopShellApp` across
/// desktop (`apps/studio_demo`) and Web (`apps/studio_web`) hosts.
///
/// Strictly passive & honest:
/// - Never fabricates remote peers, heartbeats, leases, or chaos drills.
/// - Never reads wall-clock time, creates timers, or opens sockets/processes.
/// - Permanently locks `directRtcAvailable == false`,
///   `sixPlatformVerified == false`, `previewExportConsistent == false`, and
///   `verifiedOnLinuxOnly == true`.
library;

import 'dart:async';

import 'compute_session_audit_bundle_builder.dart';
import 'compute_session_diagnostics_adapter.dart';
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
import 'compute_session_lease_watchdog.dart';
import 'compute_session_multi_workload_scheduler.dart';
import 'compute_session_shell_telemetry_factory.dart';
import 'compute_workload_chunk_assembler.dart';
import 'compute_workload_execution_finalizer.dart';
import 'compute_workload_partition_planner.dart';

/// Reactive pure-Dart stream bridge that projects real host compute snapshots
/// into [ComputeSessionTelemetryInputs] events for `StudioDesktopShellApp`.
final class ComputeSessionShellTelemetryStreamBridge {
  ComputeSessionShellTelemetryStreamBridge({
    required this.hostKind,
    List<String> initialPairedPeerIds = const <String>[],
  }) : _currentBundle = ComputeSessionShellTelemetryFactory.buildForHost(
         hostKind: hostKind,
         pairedPeerIds: initialPairedPeerIds,
       );

  final ComputeShellHostKind hostKind;
  final StreamController<ComputeSessionTelemetryInputs?> _controller =
      StreamController<ComputeSessionTelemetryInputs?>.broadcast();

  ComputeShellHostTelemetryBundle _currentBundle;
  int _emittedCount = 0;
  bool _disposed = false;

  /// Broadcast stream of projected shell telemetry updates (`null` indicates
  /// an honest standalone / no-artifact state).
  Stream<ComputeSessionTelemetryInputs?> get events => _controller.stream;

  /// Most recent immutable host telemetry bundle.
  ComputeShellHostTelemetryBundle get currentBundle => _currentBundle;

  /// Most recent projected telemetry inputs, or `null` when standalone/empty.
  ComputeSessionTelemetryInputs? get latestTelemetry =>
      _currentBundle.telemetry;

  /// Total number of updates emitted via [publishSnapshot] or
  /// [resetToStandalone].
  int get emittedCount => _emittedCount;

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;

  // Hard-locked honesty invariants (never overridable).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;
  bool get verifiedOnLinuxOnly => true;

  /// Projects real host telemetry inputs through
  /// [ComputeSessionShellTelemetryFactory.buildForHost] and emits the result
  /// on [events].
  ///
  /// Fails closed:
  /// - Throws [StateError] if [isDisposed] is `true`.
  /// - Throws [ArgumentError] (without mutating state) if `snapshotAtMs < 0`.
  ComputeShellHostTelemetryBundle publishSnapshot({
    required List<String> pairedPeerIds,
    ComputeWorkloadPartitionPlan? activePartitionPlan,
    List<ComputePrioritizedWorkloadSpec>? prioritizedWorkloads,
    ComputeWorkloadAssemblyReport? activeAssemblyReport,
    List<ComputePeerHeartbeatSample>? peerHeartbeats,
    List<ComputeChunkLeaseSample>? activeLeases,
    List<ComputeWorkloadFinalizationReceipt>? finalizationReceipts,
    ComputeSessionAuditBundle? baselineAuditBundle,
    int? snapshotAtMs,
    ComputeSessionDiagnosticsFleetSummary? fleetSummary,
    ComputeSessionFleetRemediationPlan? fleetRemediationPlan,
    ComputeSessionFleetRemediationExecutionReport? fleetExecutionReport,
    ComputeSessionFleetCoordinatorSyncReport? fleetCoordinatorSyncReport,
    ComputeSessionFleetControlLoopSnapshot? controlLoopSnapshot,
    ComputeSessionFleetLiveTransportBridge? liveTransportBridge,
    ComputeSessionFleetAuditTrail? auditTrail,
    ComputeSessionFleetWireMesh? wireMesh,
    ComputeSessionFleetChaosReport? chaosReport,
    ComputeSessionFleetChaosSuiteReport? chaosSuiteReport,
    ComputeSessionFleetChaosSuiteDiff? chaosSuiteDiff,
  }) {
    if (_disposed) {
      throw StateError(
        'Cannot publish snapshot on a disposed ComputeSessionShellTelemetryStreamBridge',
      );
    }

    final bundle = ComputeSessionShellTelemetryFactory.buildForHost(
      hostKind: hostKind,
      pairedPeerIds: pairedPeerIds,
      activePartitionPlan: activePartitionPlan,
      prioritizedWorkloads: prioritizedWorkloads,
      activeAssemblyReport: activeAssemblyReport,
      peerHeartbeats: peerHeartbeats,
      activeLeases: activeLeases,
      finalizationReceipts: finalizationReceipts,
      baselineAuditBundle: baselineAuditBundle,
      snapshotAtMs: snapshotAtMs,
      fleetSummary: fleetSummary,
      fleetRemediationPlan: fleetRemediationPlan,
      fleetExecutionReport: fleetExecutionReport,
      fleetCoordinatorSyncReport: fleetCoordinatorSyncReport,
      controlLoopSnapshot: controlLoopSnapshot,
      liveTransportBridge: liveTransportBridge,
      auditTrail: auditTrail,
      wireMesh: wireMesh,
      chaosReport: chaosReport,
      chaosSuiteReport: chaosSuiteReport,
      chaosSuiteDiff: chaosSuiteDiff,
    );

    _currentBundle = bundle;
    _emittedCount += 1;
    _controller.add(bundle.telemetry);
    return bundle;
  }

  /// Resets the bridge to an honest standalone empty state and emits `null`.
  ///
  /// Throws [StateError] if [isDisposed] is `true`.
  ComputeShellHostTelemetryBundle resetToStandalone() {
    if (_disposed) {
      throw StateError(
        'Cannot reset a disposed ComputeSessionShellTelemetryStreamBridge',
      );
    }

    final bundle = ComputeSessionShellTelemetryFactory.buildForHost(
      hostKind: hostKind,
      pairedPeerIds: const <String>[],
    );
    _currentBundle = bundle;
    _emittedCount += 1;
    _controller.add(null);
    return bundle;
  }

  /// Idempotently closes the broadcast stream controller and prevents further
  /// emissions.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _controller.close();
  }
}
