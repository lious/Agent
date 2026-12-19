/// Pure-Dart Web-safe passive host telemetry factory for wiring real
/// [ComputeSessionTelemetryInputs] into `StudioDesktopShellApp` across desktop
/// (`apps/studio_demo`) and Web (`apps/studio_web`) hosts.
///
/// Strictly passive & honest:
/// - Never fabricates remote peers, heartbeats, leases, or chaos drills.
/// - Never reads wall-clock time, creates timers, or opens
///   sockets/processes.
/// - Permanently locks `directRtcAvailable == false`,
///   `sixPlatformVerified == false`, `previewExportConsistent == false`, and
///   `verifiedOnLinuxOnly == true`.
library;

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
import 'compute_workload_chunk_assembler.dart';
import 'compute_workload_execution_finalizer.dart';
import 'compute_workload_partition_planner.dart';

/// Supported real application shell host targets for passive telemetry wiring.
enum ComputeShellHostKind { desktopDemo, webShell }

/// Immutable host telemetry projection bundle with hard-locked honesty flags.
final class ComputeShellHostTelemetryBundle {
  ComputeShellHostTelemetryBundle._({
    required this.hostKind,
    required List<String> pairedPeerIds,
    required this.telemetry,
    required this.hasAnyFleetArtifact,
  }) : pairedPeerIds = List<String>.unmodifiable(pairedPeerIds);

  final ComputeShellHostKind hostKind;
  final List<String> pairedPeerIds;
  final ComputeSessionTelemetryInputs? telemetry;
  final bool hasAnyFleetArtifact;

  bool get hasPairedRemotePeers => pairedPeerIds.isNotEmpty;

  // Hard-locked honesty invariants (never overridable).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;
  bool get verifiedOnLinuxOnly => true;
}

/// Pure-Dart Web-safe factory for building passive [ComputeSessionTelemetryInputs]
/// from real host state without inventing peers or running drills during UI build.
abstract final class ComputeSessionShellTelemetryFactory {
  static ComputeShellHostTelemetryBundle buildForHost({
    required ComputeShellHostKind hostKind,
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
    if (snapshotAtMs != null && snapshotAtMs < 0) {
      throw ArgumentError.value(
        snapshotAtMs,
        'snapshotAtMs',
        'snapshotAtMs must be non-negative',
      );
    }

    final normalizedPeers = pairedPeerIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    final hasAnyFleetArtifact =
        fleetSummary != null ||
        fleetRemediationPlan != null ||
        fleetExecutionReport != null ||
        fleetCoordinatorSyncReport != null ||
        controlLoopSnapshot != null ||
        liveTransportBridge != null ||
        auditTrail != null ||
        wireMesh != null ||
        chaosReport != null ||
        chaosSuiteReport != null ||
        chaosSuiteDiff != null;

    final hasAnyBaseArtifact =
        activePartitionPlan != null ||
        (prioritizedWorkloads != null && prioritizedWorkloads.isNotEmpty) ||
        activeAssemblyReport != null ||
        (peerHeartbeats != null && peerHeartbeats.isNotEmpty) ||
        (activeLeases != null && activeLeases.isNotEmpty) ||
        (finalizationReceipts != null && finalizationReceipts.isNotEmpty) ||
        baselineAuditBundle != null;

    final telemetry = (hasAnyBaseArtifact || hasAnyFleetArtifact)
        ? ComputeSessionTelemetryInputs(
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
          )
        : null;

    return ComputeShellHostTelemetryBundle._(
      hostKind: hostKind,
      pairedPeerIds: normalizedPeers,
      telemetry: telemetry,
      hasAnyFleetArtifact: hasAnyFleetArtifact,
    );
  }
}
