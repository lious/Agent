/// P0-A UI Batch 26: Main-shell inline collapsible host for all 11 XD10
/// cross-device compute dispatch & audit strips. Pure Flutter Web-safe;
/// permanently displays 3 non-dismissible honesty lock badges; honest
/// standalone/uncollected empty state when no live session telemetry exists.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_audit_handoff_comparator_strip.dart';
import 'package:studio_editor_ui/cross_device_chunk_assembly_strip.dart';
import 'package:studio_editor_ui/cross_device_chunk_retry_orchestrator_strip.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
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
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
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

  bool get hasAnyArtifact =>
      partitionRequest != null ||
      chunkAssembler != null ||
      (partitionPlan != null && assemblyReport != null) ||
      (multiWorkloads != null && multiWorkloads!.isNotEmpty) ||
      (finalizationReceipts != null && finalizationReceipts!.isNotEmpty) ||
      (baselineAuditBundle != null && candidateAuditBundle != null) ||
      (watchdogReport != null && quarantinePolicy != null);
}

/// Inline collapsible cross-device dispatch & audit host mounted inside
/// `DevicePairingPanel`.
class CrossDeviceDispatchDiagnosticsDock extends StatefulWidget {
  const CrossDeviceDispatchDiagnosticsDock({
    super.key,
    required this.sessionId,
    required this.localRole,
    required this.connectedPeerCount,
    this.data,
    this.initiallyExpanded = false,
  });

  static const int supportedStripCount = 11;
  static const Key dockKey = Key('cross-device-dispatch-diagnostics-dock');
  static const Key toggleHeaderKey = Key(
    'cross-device-dispatch-diagnostics-dock-toggle',
  );
  static const Key emptyStateKey = Key(
    'cross-device-dispatch-diagnostics-dock-empty',
  );

  static const List<String> honestyLocks = <String>[
    '直接 RTC 不可用（托管网络策略）',
    '仅限云端 Linux 本机验证',
    '未完成六端真机验收',
  ];

  final String sessionId;
  final ComputeSessionRole localRole;
  final int connectedPeerCount;
  final CrossDeviceDiagnosticsData? data;
  final bool initiallyExpanded;

  @override
  State<CrossDeviceDispatchDiagnosticsDock> createState() =>
      _CrossDeviceDispatchDiagnosticsDockState();
}

class _CrossDeviceDispatchDiagnosticsDockState
    extends State<CrossDeviceDispatchDiagnosticsDock> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final hasAny = d != null && d.hasAnyArtifact;
    return Container(
      key: CrossDeviceDispatchDiagnosticsDock.dockKey,
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.canvas),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey,
            onTap: () => setState(() => _expanded = !_expanded),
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
                    const Icon(
                      Icons.hub_outlined,
                      size: 18,
                      color: Color(EditingBayTokens.textPrimary),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '跨端 XD10 调度与审计诊断（11 项）',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(EditingBayTokens.textPrimary),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '会话 ${widget.sessionId} · 角色 ${widget.localRole.name} · 在线远端节点 ${widget.connectedPeerCount}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(EditingBayTokens.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: const Color(EditingBayTokens.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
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
                      color: const Color(EditingBayTokens.surface),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: const Color(EditingBayTokens.statusWarn),
                      ),
                    ),
                    child: Text(
                      lock,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(EditingBayTokens.statusWarn),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: !hasAny
                  ? Container(
                      key: CrossDeviceDispatchDiagnosticsDock.emptyStateKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surface),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: const Text(
                        '当前为单机本机回退或尚未采集到真实跨端分片/租约/审计遥测，不伪造远端节点或通过样例。',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(EditingBayTokens.textSecondary),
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
                        if (d.watchdogReport != null &&
                            d.quarantinePolicy != null)
                          CrossDevicePeerQuarantineStrip(
                            watchdogReport: d.watchdogReport!,
                            peers: d.peers,
                            policy: d.quarantinePolicy!,
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
