/// Inline cross-device fleet diagnostics & remediation strip (UI Batch 35 + 36).
/// Read-only consumer of XD10 Batch 32 [ComputeSessionDiagnosticsFleetSummary]
/// and Batch 33 [ComputeSessionFleetRemediationPlan].
/// Pure Flutter + EditingBayTokens; web-safe, zero modal popups, zero timers.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';
import 'package:studio_peer_ui/compute_session_fleet_audit_trail.dart';
import 'package:studio_peer_ui/compute_session_fleet_control_loop.dart';
import 'package:studio_peer_ui/compute_session_fleet_live_transport_bridge.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';
import 'package:studio_peer_ui/compute_session_fleet_wire_mesh.dart';
import 'package:studio_peer_ui/compute_session_fleet_remediation_coordinator_bridge.dart';

enum _FleetPeerFilter { all, anomalies }

enum _RemediationSeverityFilter { all, critical, warning }

enum _ExecutionOutcomeFilter { all, applied, pending }

enum _SyncRecordFilter { all, rebalanced, fallback }

/// High-contrast dark workbench strip displaying multi-device compute session
/// fleet health, liveness counts, policy violation fail-closed cues, inline
/// expandable peer rows sorted by senderPeerId, and deterministic remediation
/// readiness + actions from [ComputeSessionFleetRemediationPlan].
class CrossDeviceFleetDiagnosticsStrip extends StatefulWidget {
  const CrossDeviceFleetDiagnosticsStrip({
    required this.summary,
    this.initiallyExpanded = false,
    this.remediationPlan,
    this.initiallyRemediationExpanded = false,
    this.onSelectAction,
    this.executionReport,
    this.initiallyExecutionExpanded = false,
    this.onReleaseQuarantine,
    this.coordinatorSyncReport,
    this.initiallySyncExpanded = false,
    this.onInspectJob,
    this.controlLoopSnapshot,
    this.liveTransportBridge,
    this.initiallyTransportExpanded = false,
    this.auditTrail,
    this.initiallyAuditTrailExpanded = false,
    this.wireMesh,
    this.initiallyWireMeshExpanded = false,
    this.chaosReport,
    this.initiallyChaosReportExpanded = false,
    super.key,
  });

  static const Key stripKey = Key('cross-device-fleet-diagnostics-strip');
  static const Key toggleKey = Key('cross-device-fleet-diagnostics-toggle');
  static const Key filterAllKey = Key(
    'cross-device-fleet-diagnostics-filter-all',
  );
  static const Key filterAnomalyKey = Key(
    'cross-device-fleet-diagnostics-filter-anomaly',
  );

  static const Key remediationSectionKey = Key(
    'cross-device-fleet-remediation-section',
  );
  static const Key remediationToggleKey = Key(
    'cross-device-fleet-remediation-toggle',
  );
  static const Key remediationFilterAllKey = Key(
    'cross-device-fleet-remediation-filter-all',
  );
  static const Key remediationFilterCriticalKey = Key(
    'cross-device-fleet-remediation-filter-critical',
  );
  static const Key remediationFilterWarningKey = Key(
    'cross-device-fleet-remediation-filter-warning',
  );

  static const Key executionSectionKey = Key(
    'cross-device-fleet-execution-section',
  );
  static const Key executionToggleKey = Key(
    'cross-device-fleet-execution-toggle',
  );
  static const Key executionFilterAllKey = Key(
    'cross-device-fleet-execution-filter-all',
  );
  static const Key executionFilterAppliedKey = Key(
    'cross-device-fleet-execution-filter-applied',
  );
  static const Key executionFilterPendingKey = Key(
    'cross-device-fleet-execution-filter-pending',
  );

  static const Key syncSectionKey = Key('cross-device-fleet-sync-section');
  static const Key syncToggleKey = Key('cross-device-fleet-sync-toggle');
  static const Key transportSectionKey = Key(
    'cross-device-fleet-transport-section',
  );
  static const Key transportToggleKey = Key(
    'cross-device-fleet-transport-toggle',
  );
  static const Key auditTrailSectionKey = Key(
    'cross-device-fleet-audit-trail-section',
  );
  static const Key auditTrailToggleKey = Key(
    'cross-device-fleet-audit-trail-toggle',
  );
  static const Key wireMeshSectionKey = Key(
    'cross-device-fleet-wire-mesh-section',
  );
  static const Key wireMeshToggleKey = Key(
    'cross-device-fleet-wire-mesh-toggle',
  );
  static const Key chaosReportSectionKey = Key(
    'cross-device-fleet-chaos-report-section',
  );
  static const Key chaosReportToggleKey = Key(
    'cross-device-fleet-chaos-report-toggle',
  );
  static const Key syncFilterAllKey = Key(
    'cross-device-fleet-sync-filter-all',
  );
  static const Key syncFilterRebalancedKey = Key(
    'cross-device-fleet-sync-filter-rebalanced',
  );
  static const Key syncFilterFallbackKey = Key(
    'cross-device-fleet-sync-filter-fallback',
  );

  static const Key statusBadgeKey = Key(
    'cross-device-fleet-diagnostics-status-badge',
  );
  static const Key copySummaryKey = Key(
    'cross-device-fleet-diagnostics-copy-summary',
  );
  static const Key copiedBadgeKey = Key(
    'cross-device-fleet-diagnostics-copied-badge',
  );

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'physicalDeviceVerified=false',
    'previewExportConsistent=false',
  ];

  /// Pure static, zero-clock deterministic fleet diagnostics summary.
  static String buildDeterministicFleetSummary(
    ComputeSessionDiagnosticsFleetSummary summary,
  ) {
    final lines = <String>[
      'XD10 Same-Session Cross-Device Fleet Diagnostics',
      'sessionId=${summary.sessionId}',
      'fleetHealth=${summary.fleetHealth.name} '
          'receiverClosed=${summary.receiverClosed}',
      'peers total=${summary.totalPeerCount} '
          'fresh=${summary.freshPeerCount} '
          'stale=${summary.stalePeerCount} '
          'clockSkewed=${summary.clockSkewedPeerCount} '
          'policyViolations=${summary.policyViolationCount}',
      'envelopes accepted=${summary.acceptedEnvelopeCount} '
          'rejected=${summary.rejectedEnvelopeCount}',
      'summaryDigest=${summary.summaryDigest}',
      'honestyLocks=${permanentHonestyLocks.join(", ")}',
    ];
    return lines.join('\n');
  }

  static const String directRtcLockLabel = '直接 RTC 不可用（托管网络策略）';
  static const String linuxScopeLockLabel = '仅限云端 Linux 本机验证';

  final ComputeSessionDiagnosticsFleetSummary? summary;
  final bool initiallyExpanded;
  final ComputeSessionFleetRemediationPlan? remediationPlan;
  final bool initiallyRemediationExpanded;
  final ValueChanged<ComputeFleetRemediationAction>? onSelectAction;
  final ComputeSessionFleetRemediationExecutionReport? executionReport;
  final bool initiallyExecutionExpanded;
  final ValueChanged<String>? onReleaseQuarantine;
  final ComputeSessionFleetCoordinatorSyncReport? coordinatorSyncReport;
  final bool initiallySyncExpanded;
  final ValueChanged<String>? onInspectJob;
  final ComputeSessionFleetControlLoopSnapshot? controlLoopSnapshot;
  final ComputeSessionFleetLiveTransportBridge? liveTransportBridge;
  final bool initiallyTransportExpanded;
  final ComputeSessionFleetAuditTrail? auditTrail;
  final bool initiallyAuditTrailExpanded;
  final ComputeSessionFleetWireMesh? wireMesh;
  final bool initiallyWireMeshExpanded;
  final ComputeSessionFleetChaosReport? chaosReport;
  final bool initiallyChaosReportExpanded;

  @override
  State<CrossDeviceFleetDiagnosticsStrip> createState() =>
      _CrossDeviceFleetDiagnosticsStripState();
}

class _CrossDeviceFleetDiagnosticsStripState
    extends State<CrossDeviceFleetDiagnosticsStrip> {
  static const ComputeSessionDiagnosticsFleetRemediationPlanner _planner =
      ComputeSessionDiagnosticsFleetRemediationPlanner();

  late bool _expanded;
  bool _copiedSummary = false;
  late bool _remediationExpanded;
  late bool _executionExpanded;
  late bool _syncExpanded;
  late bool _transportExpanded;
  StreamSubscription<ComputeSessionFleetControlLoopSnapshot>?
      _transportSubscription;
  late bool _auditTrailExpanded;
  StreamSubscription<ComputeSessionFleetAuditEntry>? _auditTrailSubscription;
  late bool _wireMeshExpanded;
  late bool _chaosReportExpanded;
  _FleetPeerFilter _filter = _FleetPeerFilter.all;
  _RemediationSeverityFilter _remediationFilter =
      _RemediationSeverityFilter.all;
  _ExecutionOutcomeFilter _executionFilter = _ExecutionOutcomeFilter.all;
  _SyncRecordFilter _syncFilter = _SyncRecordFilter.all;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
    _remediationExpanded = widget.initiallyRemediationExpanded;
    _executionExpanded = widget.initiallyExecutionExpanded;
    _syncExpanded = widget.initiallySyncExpanded;
    _transportExpanded = widget.initiallyTransportExpanded;
    _auditTrailExpanded = widget.initiallyAuditTrailExpanded;
    _wireMeshExpanded = widget.initiallyWireMeshExpanded;
    _chaosReportExpanded = widget.initiallyChaosReportExpanded;
    _attachTransportSubscription(widget.liveTransportBridge);
    _attachAuditTrailSubscription(widget.auditTrail);
  }

  void _attachTransportSubscription(
    ComputeSessionFleetLiveTransportBridge? bridge,
  ) {
    _transportSubscription?.cancel();
    _transportSubscription = null;
    if (bridge == null) return;
    _transportSubscription = bridge.snapshots.listen((_) {
      if (mounted) {
        setState(() => _copiedSummary = false);
      }
    });
  }

  void _attachAuditTrailSubscription(
    ComputeSessionFleetAuditTrail? trail,
  ) {
    _auditTrailSubscription?.cancel();
    _auditTrailSubscription = null;
    if (trail == null) return;
    _auditTrailSubscription = trail.onEntryRecorded.listen((_) {
      if (mounted) {
        setState(() => _copiedSummary = false);
      }
    });
  }

  Future<void> _copySummary(
    ComputeSessionDiagnosticsFleetSummary summary,
  ) async {
    final text =
        CrossDeviceFleetDiagnosticsStrip.buildDeterministicFleetSummary(
          summary,
        );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedSummary = true);
  }

  @override
  void didUpdateWidget(covariant CrossDeviceFleetDiagnosticsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.summary != widget.summary) {
      _copiedSummary = false;
    }
    if (oldWidget.initiallyExpanded != widget.initiallyExpanded) {
      _expanded = widget.initiallyExpanded;
    }
    if (oldWidget.initiallyRemediationExpanded !=
        widget.initiallyRemediationExpanded) {
      _remediationExpanded = widget.initiallyRemediationExpanded;
    }
    if (oldWidget.initiallyExecutionExpanded !=
        widget.initiallyExecutionExpanded) {
      _executionExpanded = widget.initiallyExecutionExpanded;
    }
    if (oldWidget.initiallySyncExpanded != widget.initiallySyncExpanded) {
      _syncExpanded = widget.initiallySyncExpanded;
    }
    if (oldWidget.initiallyTransportExpanded !=
        widget.initiallyTransportExpanded) {
      _transportExpanded = widget.initiallyTransportExpanded;
    }
    if (oldWidget.initiallyAuditTrailExpanded !=
        widget.initiallyAuditTrailExpanded) {
      _auditTrailExpanded = widget.initiallyAuditTrailExpanded;
    }
    if (oldWidget.initiallyWireMeshExpanded !=
        widget.initiallyWireMeshExpanded) {
      _wireMeshExpanded = widget.initiallyWireMeshExpanded;
    }
    if (oldWidget.initiallyChaosReportExpanded !=
        widget.initiallyChaosReportExpanded) {
      _chaosReportExpanded = widget.initiallyChaosReportExpanded;
    }
    if (!identical(oldWidget.liveTransportBridge, widget.liveTransportBridge)) {
      _attachTransportSubscription(widget.liveTransportBridge);
    }
    if (!identical(oldWidget.auditTrail, widget.auditTrail)) {
      _attachAuditTrailSubscription(widget.auditTrail);
    }
  }

  @override
  void dispose() {
    _transportSubscription?.cancel();
    _transportSubscription = null;
    _auditTrailSubscription?.cancel();
    _auditTrailSubscription = null;
    super.dispose();
  }

  String _shortDigest(String digest) {
    if (digest.length <= 12) return digest;
    return digest.substring(0, 12);
  }

  bool _isAnomaly(ComputePeerDiagnosticsSummary peer) {
    return peer.hasPolicyViolation ||
        peer.liveness != ComputePeerDiagnosticsLiveness.fresh;
  }

  (String, Color, IconData) _livenessMeta(
    ComputePeerDiagnosticsLiveness liveness,
  ) {
    return switch (liveness) {
      ComputePeerDiagnosticsLiveness.fresh => (
        '在线',
        const Color(EditingBayTokens.statusOk),
        Icons.check_circle_outline,
      ),
      ComputePeerDiagnosticsLiveness.stale => (
        '已过期',
        const Color(EditingBayTokens.statusWarn),
        Icons.schedule_outlined,
      ),
      ComputePeerDiagnosticsLiveness.clockSkewed => (
        '时钟偏移',
        const Color(EditingBayTokens.statusError),
        Icons.warning_amber_outlined,
      ),
    };
  }

  (String, Color, IconData) _readinessMeta(
    ComputeFleetRemediationReadiness readiness,
  ) {
    return switch (readiness) {
      ComputeFleetRemediationReadiness.idle => (
        '空闲（无节点）',
        const Color(EditingBayTokens.textSecondary),
        Icons.hourglass_empty_outlined,
      ),
      ComputeFleetRemediationReadiness.ready => (
        '就绪（无需处置）',
        const Color(EditingBayTokens.statusOk),
        Icons.verified_outlined,
      ),
      ComputeFleetRemediationReadiness.actionRequired => (
        '需要处置',
        const Color(EditingBayTokens.statusWarn),
        Icons.build_circle_outlined,
      ),
      ComputeFleetRemediationReadiness.blockedByPolicy => (
        '策略阻断（fail-closed）',
        const Color(EditingBayTokens.statusError),
        Icons.gpp_bad_outlined,
      ),
    };
  }

  (String, Color, IconData) _severityMeta(
    ComputeFleetRemediationSeverity severity,
  ) {
    return switch (severity) {
      ComputeFleetRemediationSeverity.critical => (
        '严重',
        const Color(EditingBayTokens.statusError),
        Icons.error_outline,
      ),
      ComputeFleetRemediationSeverity.warning => (
        '警告',
        const Color(EditingBayTokens.statusWarn),
        Icons.warning_amber_outlined,
      ),
      ComputeFleetRemediationSeverity.info => (
        '提示',
        const Color(EditingBayTokens.statusInfo),
        Icons.info_outline,
      ),
    };
  }

  String _actionKindLabel(ComputeFleetRemediationActionKind kind) {
    return switch (kind) {
      ComputeFleetRemediationActionKind.quarantinePolicyViolator => '隔离策略违例节点',
      ComputeFleetRemediationActionKind.rebuildReceiver => '重建远端接收器',
      ComputeFleetRemediationActionKind.resyncPeerClock => '重新校准节点时钟',
      ComputeFleetRemediationActionKind.evictOrProbeStalePeer => '探测或驱逐过期节点',
    };
  }

  Widget _buildFleetStatusBadge(ComputeSessionDiagnosticsFleetSummary? s) {
    final String label;
    final Color color;
    if (s == null) {
      label = '状态：暂无集群摘要';
      color = const Color(EditingBayTokens.textSecondary);
    } else if (s.policyViolationCount > 0) {
      label = '状态：策略违例阻断';
      color = const Color(EditingBayTokens.statusError);
    } else if (s.fleetHealth == ComputeSessionFleetHealth.degraded) {
      label = '状态：集群降级';
      color = const Color(EditingBayTokens.statusWarn);
    } else if (s.fleetHealth == ComputeSessionFleetHealth.healthy) {
      label = '状态：集群健康';
      color = const Color(EditingBayTokens.statusOk);
    } else {
      label = '状态：集群空载';
      color = const Color(EditingBayTokens.textSecondary);
    }
    return Semantics(
      key: CrossDeviceFleetDiagnosticsStrip.statusBadgeKey,
      liveRegion: true,
      child: _badge(label: label, color: color),
    );
  }

  Widget _buildCopySummaryButton(
    ComputeSessionDiagnosticsFleetSummary summary,
  ) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: _copiedSummary,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: InkWell(
            key: CrossDeviceFleetDiagnosticsStrip.copySummaryKey,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            onTap: () => _copySummary(summary),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _copiedSummary
                    ? const Color(EditingBayTokens.accent)
                    : const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: _copiedSummary
                      ? const Color(EditingBayTokens.accent)
                      : const Color(EditingBayTokens.hairline),
                ),
              ),
              child: Text(
                '复制集群摘要',
                style: TextStyle(
                  color: _copiedSummary
                      ? const Color(EditingBayTokens.onAccent)
                      : const Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge({
    required String label,
    required Color color,
    IconData? icon,
    Key? key,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(EditingBayTokens.textPrimary),
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _filterButton({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            onTap: () {
              if (_copiedSummary) {
                setState(() => _copiedSummary = false);
              }
              onTap();
            },
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? const Color(EditingBayTokens.accent)
                : const Color(EditingBayTokens.surfaceRaised),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(
              color: selected
                  ? const Color(EditingBayTokens.accent)
                  : const Color(EditingBayTokens.hairline),
            ),
          ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected
                      ? const Color(EditingBayTokens.onAccent)
                      : const Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPeerRow(ComputePeerDiagnosticsSummary peer) {
    final (livenessLabel, livenessColor, livenessIcon) = _livenessMeta(
      peer.liveness,
    );
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: peer.hasPolicyViolation
              ? const Color(EditingBayTokens.statusError)
              : const Color(EditingBayTokens.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                peer.senderPeerId,
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: livenessLabel,
                color: livenessColor,
                icon: livenessIcon,
              ),
              if (peer.hasPolicyViolation)
                _badge(
                  label: 'POLICY_VIOLATION',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.gpp_bad_outlined,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'seq #${peer.sequenceNumber}',
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 11,
                ),
              ),
              Text(
                'age ${peer.ageMs}ms',
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 11,
                ),
              ),
              Text(
                'snap ${_shortDigest(peer.snapshotDigest)}',
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRemediationActionRow(ComputeFleetRemediationAction action) {
    final (sevLabel, sevColor, sevIcon) = _severityMeta(action.severity);
    final scopeLabel =
        action.targetPeerId == null ? '会话级' : '节点: ${action.targetPeerId}';
    final onSelect = widget.onSelectAction;

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: action.severity == ComputeFleetRemediationSeverity.critical
              ? const Color(EditingBayTokens.statusError)
              : const Color(EditingBayTokens.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _badge(label: sevLabel, color: sevColor, icon: sevIcon),
              Text(
                _actionKindLabel(action.actionKind),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _metricPill(scopeLabel),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                action.reasonCode,
                style: TextStyle(
                  color: sevColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                action.recommendedDirective,
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 11,
                ),
              ),
              if (action.observedSequenceNumber != null)
                Text(
                  'seq #${action.observedSequenceNumber}',
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 11,
                  ),
                ),
              if (action.observedAgeMs != null)
                Text(
                  'age ${action.observedAgeMs}ms',
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 11,
                  ),
                ),
            ],
          ),
          if (onSelect != null) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                onTap: () => onSelect(action),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.accent),
                    ),
                  ),
                  child: const Text(
                    '选择处置',
                    style: TextStyle(
                      color: Color(EditingBayTokens.accent),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRemediationSection({
    required ComputeSessionFleetRemediationPlan plan,
    required bool digestMismatch,
    required bool standaloneView,
  }) {
    final (readinessLabel, readinessColor, readinessIcon) = _readinessMeta(
      plan.readiness,
    );
    final criticalActions = plan.actions
        .where((a) => a.severity == ComputeFleetRemediationSeverity.critical)
        .toList(growable: false);
    final warningActions = plan.actions
        .where((a) => a.severity == ComputeFleetRemediationSeverity.warning)
        .toList(growable: false);
    final visibleActions = switch (_remediationFilter) {
      _RemediationSeverityFilter.all => plan.actions,
      _RemediationSeverityFilter.critical => criticalActions,
      _RemediationSeverityFilter.warning => warningActions,
    };

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.remediationSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: plan.readiness ==
                  ComputeFleetRemediationReadiness.blockedByPolicy
              ? const Color(EditingBayTokens.statusError)
              : const Color(EditingBayTokens.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '车队处置计划',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: readinessLabel,
                color: readinessColor,
                icon: readinessIcon,
              ),
              if (standaloneView)
                _badge(
                  label: '仅处置计划视图',
                  color: const Color(EditingBayTokens.statusInfo),
                  icon: Icons.visibility_outlined,
                ),
              if (digestMismatch)
                _badge(
                  label: '摘要不匹配（非当前车队快照）',
                  color: const Color(EditingBayTokens.statusWarn),
                  icon: Icons.sync_problem_outlined,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metricPill('严重: ${plan.criticalActionCount}'),
              _metricPill('警告: ${plan.warningActionCount}'),
              _metricPill('总动作: ${plan.totalActionCount}'),
              _metricPill('计划摘要 ${_shortDigest(plan.planDigest)}'),
            ],
          ),
          if (plan.actions.isNotEmpty) ...[
            const SizedBox(height: 8),
            MergeSemantics(
  child: Semantics(
    button: true,
    selected: _remediationExpanded,
    child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: InkWell(
                key: CrossDeviceFleetDiagnosticsStrip.remediationToggleKey,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                onTap: () => setState(() {
                  _remediationExpanded = !_remediationExpanded;
                  _copiedSummary = false;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.hairline),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _remediationExpanded
                            ? Icons.expand_less_outlined
                            : Icons.expand_more_outlined,
                        size: 16,
                        color: const Color(EditingBayTokens.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _remediationExpanded
                            ? '收起处置动作（${plan.actions.length}）'
                            : '展开处置动作（${plan.actions.length}）',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
  ),
),
            if (_remediationExpanded) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .remediationFilterAllKey,
                    label: '全部（${plan.actions.length}）',
                    selected:
                        _remediationFilter == _RemediationSeverityFilter.all,
                    onTap: () => setState(
                      () => _remediationFilter = _RemediationSeverityFilter.all,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .remediationFilterCriticalKey,
                    label: '严重（${criticalActions.length}）',
                    selected: _remediationFilter ==
                        _RemediationSeverityFilter.critical,
                    onTap: () => setState(
                      () => _remediationFilter =
                          _RemediationSeverityFilter.critical,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .remediationFilterWarningKey,
                    label: '警告（${warningActions.length}）',
                    selected: _remediationFilter ==
                        _RemediationSeverityFilter.warning,
                    onTap: () => setState(
                      () => _remediationFilter =
                          _RemediationSeverityFilter.warning,
                    ),
                  ),
                ],
              ),
              if (visibleActions.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WorkbenchStateView.empty(
                    title: '当前筛选无匹配处置动作',
                    detail: '可切换至「全部」查看其余确定性处置项',
                    compact: true,
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final action in visibleActions)
                      _buildRemediationActionRow(action),
                  ],
                ),
            ],
          ],
        ],
      ),
    );
  }

  (String, Color, IconData) _outcomeMeta(
    ComputeRemediationActionOutcome outcome,
  ) {
    return switch (outcome) {
      ComputeRemediationActionOutcome.applied => (
        '已执行',
        const Color(EditingBayTokens.statusOk),
        Icons.check_circle_outline,
      ),
      ComputeRemediationActionOutcome.skippedAlreadyApplied => (
        '已跳过（重复）',
        const Color(EditingBayTokens.textSecondary),
        Icons.fast_forward_outlined,
      ),
      ComputeRemediationActionOutcome.deferred => (
        '已延后',
        const Color(EditingBayTokens.statusWarn),
        Icons.schedule_outlined,
      ),
      ComputeRemediationActionOutcome.advisoryOnly => (
        '仅建议',
        const Color(EditingBayTokens.statusInfo),
        Icons.info_outline,
      ),
      ComputeRemediationActionOutcome.requiresSessionRebuild => (
        '需重建接收器',
        const Color(EditingBayTokens.statusError),
        Icons.restart_alt_outlined,
      ),
    };
  }

  bool _isPendingOutcome(ComputeRemediationActionOutcome outcome) {
    return outcome == ComputeRemediationActionOutcome.deferred ||
        outcome == ComputeRemediationActionOutcome.advisoryOnly ||
        outcome == ComputeRemediationActionOutcome.requiresSessionRebuild;
  }

  Widget _buildExecutionRecordRow(
    ComputeFleetRemediationExecutionRecord record,
  ) {
    final (outLabel, outColor, outIcon) = _outcomeMeta(record.outcome);
    final scopeLabel =
        record.targetPeerId == null ? '会话级' : '节点: ${record.targetPeerId}';

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: record.outcome ==
                  ComputeRemediationActionOutcome.requiresSessionRebuild
              ? const Color(EditingBayTokens.statusError)
              : const Color(EditingBayTokens.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _badge(label: outLabel, color: outColor, icon: outIcon),
              Text(
                _actionKindLabel(record.actionKind),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _metricPill(scopeLabel),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              Text(
                record.reasonCode,
                style: TextStyle(
                  color: outColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (record.evictedFromReceiver) _metricPill('已从接收器驱逐'),
              if (record.replayWatermarkPreserved) _metricPill('保留防重放水位'),
              if (record.quarantined)
                _badge(
                  label: '已隔离',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.gpp_bad_outlined,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExecutionSection({
    required ComputeSessionFleetRemediationExecutionReport report,
    required bool planDigestMismatch,
    required bool summaryDigestMismatch,
    required bool standaloneView,
  }) {
    final appliedRecords = report.records
        .where((r) => r.outcome == ComputeRemediationActionOutcome.applied)
        .toList(growable: false);
    final pendingRecords = report.records
        .where((r) => _isPendingOutcome(r.outcome))
        .toList(growable: false);
    final visibleRecords = switch (_executionFilter) {
      _ExecutionOutcomeFilter.all => report.records,
      _ExecutionOutcomeFilter.applied => appliedRecords,
      _ExecutionOutcomeFilter.pending => pendingRecords,
    };
    final onRelease = widget.onReleaseQuarantine;

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.executionSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: report.requiresRebuildCount > 0
              ? const Color(EditingBayTokens.statusError)
              : const Color(EditingBayTokens.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '处置执行报告',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (report.requiresRebuildCount > 0)
                _badge(
                  label: '需要重建会话接收器',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.restart_alt_outlined,
                ),
              if (standaloneView)
                _badge(
                  label: '仅执行报告视图',
                  color: const Color(EditingBayTokens.statusInfo),
                  icon: Icons.visibility_outlined,
                ),
              if (planDigestMismatch)
                _badge(
                  label: '计划摘要不匹配（非当前处置计划）',
                  color: const Color(EditingBayTokens.statusWarn),
                  icon: Icons.sync_problem_outlined,
                ),
              if (summaryDigestMismatch)
                _badge(
                  label: '摘要不匹配（非当前车队快照）',
                  color: const Color(EditingBayTokens.statusWarn),
                  icon: Icons.sync_problem_outlined,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metricPill('已执行: ${report.appliedCount}'),
              _metricPill('已跳过: ${report.skippedCount}'),
              _metricPill('已延后: ${report.deferredCount}'),
              _metricPill('仅建议: ${report.advisoryCount}'),
              _metricPill('需重建: ${report.requiresRebuildCount}'),
              _metricPill(
                '自动驱逐过期: ${report.allowAutoEvictStale ? '开启' : '关闭'}',
              ),
              _metricPill('报告摘要 ${_shortDigest(report.reportDigest)}'),
            ],
          ),
          if (report.quarantinedPeerIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  '隔离节点清单',
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final peerId in report.quarantinedPeerIds) ...[
                  _metricPill(peerId),
                  _badge(
                    label: '已隔离',
                    color: const Color(EditingBayTokens.statusError),
                    icon: Icons.gpp_bad_outlined,
                  ),
                  if (onRelease != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        onTap: () => onRelease(peerId),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(EditingBayTokens.surface),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: const Color(EditingBayTokens.accent),
                            ),
                          ),
                          child: const Text(
                            '解除隔离',
                            style: TextStyle(
                              color: Color(EditingBayTokens.accent),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ],
          if (report.records.isNotEmpty) ...[
            const SizedBox(height: 8),
            MergeSemantics(
  child: Semantics(
    button: true,
    selected: _executionExpanded,
    child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: InkWell(
                key: CrossDeviceFleetDiagnosticsStrip.executionToggleKey,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                onTap: () => setState(() {
                  _executionExpanded = !_executionExpanded;
                  _copiedSummary = false;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.hairline),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _executionExpanded
                            ? Icons.expand_less_outlined
                            : Icons.expand_more_outlined,
                        size: 16,
                        color: const Color(EditingBayTokens.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _executionExpanded
                            ? '收起执行明细（${report.records.length}）'
                            : '展开执行明细（${report.records.length}）',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
  ),
),
            if (_executionExpanded) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip.executionFilterAllKey,
                    label: '全部（${report.records.length}）',
                    selected: _executionFilter == _ExecutionOutcomeFilter.all,
                    onTap: () => setState(
                      () => _executionFilter = _ExecutionOutcomeFilter.all,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .executionFilterAppliedKey,
                    label: '已执行（${appliedRecords.length}）',
                    selected:
                        _executionFilter == _ExecutionOutcomeFilter.applied,
                    onTap: () => setState(
                      () => _executionFilter = _ExecutionOutcomeFilter.applied,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .executionFilterPendingKey,
                    label: '待处理（${pendingRecords.length}）',
                    selected:
                        _executionFilter == _ExecutionOutcomeFilter.pending,
                    onTap: () => setState(
                      () => _executionFilter = _ExecutionOutcomeFilter.pending,
                    ),
                  ),
                ],
              ),
              if (visibleRecords.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WorkbenchStateView.empty(
                    title: '当前筛选无匹配执行记录',
                    detail: '可切换至「全部」查看其余确定性执行明细',
                    compact: true,
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final record in visibleRecords)
                      _buildExecutionRecordRow(record),
                  ],
                ),
            ],
          ],
        ],
      ),
    );
  }


  String _syncTriggerLabel(ComputeCoordinatorOfflineTrigger trigger) {
    return switch (trigger) {
      ComputeCoordinatorOfflineTrigger.quarantined => '隔离触发',
      ComputeCoordinatorOfflineTrigger.evictedStale => '过期驱逐',
    };
  }

  (String, Color, IconData) _syncOutcomeMeta(
    ComputeCoordinatorSyncOutcome outcome,
  ) {
    return switch (outcome) {
      ComputeCoordinatorSyncOutcome.markedOfflineAndRebalanced => (
        '已下线并重平衡',
        const Color(EditingBayTokens.statusOk),
        Icons.swap_horiz_outlined,
      ),
      ComputeCoordinatorSyncOutcome.markedOfflineNoActiveJobs => (
        '已下线（无在途作业）',
        const Color(EditingBayTokens.statusInfo),
        Icons.power_settings_new_outlined,
      ),
      ComputeCoordinatorSyncOutcome.alreadyOffline => (
        '原本已离线',
        const Color(EditingBayTokens.textSecondary),
        Icons.cloud_off_outlined,
      ),
      ComputeCoordinatorSyncOutcome.peerNotInCoordinator => (
        '调度器未登记',
        const Color(EditingBayTokens.statusWarn),
        Icons.help_outline,
      ),
    };
  }

  Widget _buildSyncJobChip({
    required String jobId,
    required String prefix,
    required Color accentColor,
  }) {
    final onInspect = widget.onInspectJob;
    if (onInspect == null) {
      return _badge(label: '$prefix $jobId', color: accentColor);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      child: InkWell(
        key: Key('cross-device-fleet-sync-inspect-job-$jobId'),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        onTap: () => onInspect(jobId),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(EditingBayTokens.surface),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: accentColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.manage_search_outlined, size: 14, color: accentColor),
              const SizedBox(width: 4),
              Text(
                '$prefix $jobId',
                style: TextStyle(
                  color: accentColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSyncRecordRow(ComputeCoordinatorPeerSyncRecord record) {
    final (outcomeLabel, outcomeColor, outcomeIcon) = _syncOutcomeMeta(
      record.outcome,
    );
    return Container(
      key: Key('cross-device-fleet-sync-record-${record.peerId}'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: outcomeColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                record.peerId,
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: _syncTriggerLabel(record.trigger),
                color: const Color(EditingBayTokens.statusInfo),
              ),
              _badge(
                label: outcomeLabel,
                color: outcomeColor,
                icon: outcomeIcon,
              ),
            ],
          ),
          if (record.rebalancedJobIds.isNotEmpty ||
              record.fallbackToLocalJobIds.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final jobId in record.rebalancedJobIds)
                  _buildSyncJobChip(
                    jobId: jobId,
                    prefix: '重平衡',
                    accentColor: const Color(EditingBayTokens.statusOk),
                  ),
                for (final jobId in record.fallbackToLocalJobIds)
                  _buildSyncJobChip(
                    jobId: jobId,
                    prefix: '本地回退',
                    accentColor: const Color(EditingBayTokens.statusWarn),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCoordinatorSyncSection({
    required ComputeSessionFleetCoordinatorSyncReport syncReport,
    required bool reportDigestMismatch,
    required bool planDigestMismatch,
    required bool summaryDigestMismatch,
    required bool standaloneView,
  }) {
    final rebalancedRecords = syncReport.records
        .where((r) => r.rebalancedJobIds.isNotEmpty)
        .toList(growable: false);
    final fallbackRecords = syncReport.records
        .where((r) => r.fallbackToLocalJobIds.isNotEmpty)
        .toList(growable: false);
    final visibleRecords = switch (_syncFilter) {
      _SyncRecordFilter.all => syncReport.records,
      _SyncRecordFilter.rebalanced => rebalancedRecords,
      _SyncRecordFilter.fallback => fallbackRecords,
    };

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.syncSectionKey,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(
          color: syncReport.sessionRebuildRequired
              ? const Color(EditingBayTokens.statusError)
              : const Color(EditingBayTokens.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '调度器同步结果',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (standaloneView)
                _badge(
                  label: '仅调度同步视图',
                  color: const Color(EditingBayTokens.statusInfo),
                  icon: Icons.visibility_outlined,
                ),
              if (syncReport.sessionRebuildRequired)
                _badge(
                  label: '调度会话需重建（未静默清空）',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.restart_alt_outlined,
                ),
              if (reportDigestMismatch)
                _badge(
                  label: '执行报告摘要不匹配（非当前执行报告）',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.sync_problem_outlined,
                ),
              if (planDigestMismatch)
                _badge(
                  label: '计划摘要不匹配（非当前处置计划）',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.sync_problem_outlined,
                ),
              if (summaryDigestMismatch)
                _badge(
                  label: '摘要不匹配（非当前车队快照）',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.sync_problem_outlined,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metricPill('新下线: ${syncReport.offlinedPeerCount}'),
              _metricPill('已离线: ${syncReport.alreadyOfflinePeerCount}'),
              _metricPill('未注册: ${syncReport.unknownPeerCount}'),
              _metricPill('重平衡作业: ${syncReport.totalRebalancedJobCount}'),
              _metricPill('本地回退: ${syncReport.totalLocalFallbackJobCount}'),
              _metricPill('同步摘要 ${_shortDigest(syncReport.syncDigest)}'),
              if (syncReport.activeQuarantinedPeerIds.isNotEmpty)
                _metricPill(
                  '生效隔离节点: ${syncReport.activeQuarantinedPeerIds.join(', ')}',
                ),
            ],
          ),
          if (syncReport.records.isNotEmpty) ...[
            const SizedBox(height: 8),
            MergeSemantics(
  child: Semantics(
    button: true,
    selected: _syncExpanded,
    child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: InkWell(
                key: CrossDeviceFleetDiagnosticsStrip.syncToggleKey,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                onTap: () => setState(() {
                  _syncExpanded = !_syncExpanded;
                  _copiedSummary = false;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.hairline),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _syncExpanded
                            ? Icons.expand_less_outlined
                            : Icons.expand_more_outlined,
                        size: 16,
                        color: const Color(EditingBayTokens.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _syncExpanded
                            ? '收起调度同步明细（${syncReport.records.length}）'
                            : '展开调度同步明细（${syncReport.records.length}）',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
  ),
),
            if (_syncExpanded) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip.syncFilterAllKey,
                    label: '全部（${syncReport.records.length}）',
                    selected: _syncFilter == _SyncRecordFilter.all,
                    onTap: () => setState(
                      () => _syncFilter = _SyncRecordFilter.all,
                    ),
                  ),
                  _filterButton(
                    key:
                        CrossDeviceFleetDiagnosticsStrip.syncFilterRebalancedKey,
                    label: '含重平衡（${rebalancedRecords.length}）',
                    selected: _syncFilter == _SyncRecordFilter.rebalanced,
                    onTap: () => setState(
                      () => _syncFilter = _SyncRecordFilter.rebalanced,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip.syncFilterFallbackKey,
                    label: '含本地回退（${fallbackRecords.length}）',
                    selected: _syncFilter == _SyncRecordFilter.fallback,
                    onTap: () => setState(
                      () => _syncFilter = _SyncRecordFilter.fallback,
                    ),
                  ),
                ],
              ),
              if (visibleRecords.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WorkbenchStateView.empty(
                    title: '当前筛选无匹配同步记录',
                    detail: '可切换至「全部」查看其余确定性节点同步明细',
                    compact: true,
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final record in visibleRecords)
                      _buildSyncRecordRow(record),
                  ],
                ),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final explicitPlan = widget.remediationPlan;
    final execReport = widget.executionReport;
    final syncReport = widget.coordinatorSyncReport;
    final ComputeSessionFleetRemediationPlan? effectivePlan =
        explicitPlan ?? (s != null ? _planner.plan(s) : null);
    final digestMismatch = s != null &&
        explicitPlan != null &&
        explicitPlan.sourceSummaryDigest != s.summaryDigest;
    final execPlanDigestMismatch = execReport != null &&
        effectivePlan != null &&
        execReport.sourcePlanDigest != effectivePlan.planDigest;
    final execSummaryDigestMismatch = execReport != null &&
        s != null &&
        execReport.sourceSummaryDigest != s.summaryDigest;
    final syncReportDigestMismatch = syncReport != null &&
        execReport != null &&
        syncReport.sourceReportDigest != execReport.reportDigest;
    final syncPlanDigestMismatch = syncReport != null &&
        effectivePlan != null &&
        syncReport.sourcePlanDigest != effectivePlan.planDigest;
    final syncSummaryDigestMismatch = syncReport != null &&
        s != null &&
        syncReport.sourceSummaryDigest != s.summaryDigest;

    final isSummaryEmpty =
        s == null || s.fleetHealth == ComputeSessionFleetHealth.empty;
    final showRemediation = effectivePlan != null &&
        (explicitPlan != null ||
            !isSummaryEmpty ||
            (s?.receiverClosed ?? false) ||
            effectivePlan.actions.isNotEmpty);

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.stripKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '多端诊断车队摘要',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: CrossDeviceFleetDiagnosticsStrip.directRtcLockLabel,
                color: const Color(EditingBayTokens.statusWarn),
                icon: Icons.lock_outline,
              ),
              _badge(
                label: CrossDeviceFleetDiagnosticsStrip.linuxScopeLockLabel,
                color: const Color(EditingBayTokens.statusInfo),
                icon: Icons.verified_outlined,
              ),
              _buildFleetStatusBadge(s),
              if (s != null) _buildCopySummaryButton(s),
              if (s != null && _copiedSummary)
                Semantics(
                  key: CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey,
                  liveRegion: true,
                  child: _badge(
                    label: '已复制集群摘要',
                    color: const Color(EditingBayTokens.statusOk),
                    icon: Icons.check_circle_outline,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (isSummaryEmpty &&
              explicitPlan == null &&
              execReport == null &&
              syncReport == null &&
              widget.controlLoopSnapshot == null &&
              widget.liveTransportBridge == null &&
              widget.auditTrail == null &&
              widget.wireMesh == null &&
              widget.chaosReport == null)
            const WorkbenchStateView.empty(
              title: '暂无多端车队诊断摘要',
              detail: '尚未接收到远端节点诊断信封；未伪造任何在线节点或心跳数据',
              compact: true,
            )
          else if (!isSummaryEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (s.fleetHealth == ComputeSessionFleetHealth.healthy)
                  _badge(
                    label: '正常',
                    color: const Color(EditingBayTokens.statusOk),
                    icon: Icons.check_circle_outline,
                  )
                else
                  _badge(
                    label: '降级',
                    color: const Color(EditingBayTokens.statusError),
                    icon: Icons.error_outline,
                  ),
                if (s.policyViolationCount > 0)
                  _badge(
                    label: 'POLICY_VIOLATION',
                    color: const Color(EditingBayTokens.statusError),
                    icon: Icons.gpp_bad_outlined,
                  ),
                if (s.policyViolationCount > 0)
                  _badge(
                    label: '违例节点: ${s.policyViolationCount}',
                    color: const Color(EditingBayTokens.statusError),
                  ),
                if (s.receiverClosed)
                  _badge(
                    label: '接收器已关闭',
                    color: const Color(EditingBayTokens.statusWarn),
                    icon: Icons.portable_wifi_off_outlined,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _metricPill('会话 ${s.sessionId}'),
                _metricPill(
                  '节点 ${s.totalPeerCount}（在线 ${s.freshPeerCount} / 过期 ${s.stalePeerCount} / 偏移 ${s.clockSkewedPeerCount}）',
                ),
                _metricPill(
                  '信封 接收 ${s.acceptedEnvelopeCount} / 拒绝 ${s.rejectedEnvelopeCount}',
                ),
                _metricPill('SHA-256 ${_shortDigest(s.summaryDigest)}'),
              ],
            ),
            const SizedBox(height: 8),
            MergeSemantics(
              child: Semantics(
                button: true,
                selected: _expanded,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: InkWell(
                    key: CrossDeviceFleetDiagnosticsStrip.toggleKey,
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    onTap: () => setState(() {
                      _expanded = !_expanded;
                      _copiedSummary = false;
                    }),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.hairline),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _expanded
                            ? Icons.expand_less_outlined
                            : Icons.expand_more_outlined,
                        size: 16,
                        color: const Color(EditingBayTokens.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _expanded
                            ? '收起节点明细（${s.peers.length}）'
                            : '展开节点明细（${s.peers.length}）',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
            if (_expanded) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip.filterAllKey,
                    label: '全部（${s.peers.length}）',
                    selected: _filter == _FleetPeerFilter.all,
                    onTap: () => setState(() => _filter = _FleetPeerFilter.all),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip.filterAnomalyKey,
                    label: '异常（${s.peers.where(_isAnomaly).length}）',
                    selected: _filter == _FleetPeerFilter.anomalies,
                    onTap: () =>
                        setState(() => _filter = _FleetPeerFilter.anomalies),
                  ),
                ],
              ),
              Builder(
                builder: (context) {
                  final visible = _filter == _FleetPeerFilter.all
                      ? s.peers
                      : s.peers.where(_isAnomaly).toList(growable: false);
                  if (visible.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: WorkbenchStateView.empty(
                        title: '当前筛选无异常节点',
                        detail: '车队内所有节点均处于在线且合规状态',
                        compact: true,
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final peer in visible) _buildPeerRow(peer)],
                  );
                },
              ),
            ],
          ],
          if (showRemediation)
            _buildRemediationSection(
              plan: effectivePlan,
              digestMismatch: digestMismatch,
              standaloneView: s == null && explicitPlan != null,
            ),
          if (execReport != null)
            _buildExecutionSection(
              report: execReport,
              planDigestMismatch: execPlanDigestMismatch,
              summaryDigestMismatch: execSummaryDigestMismatch,
              standaloneView: s == null && explicitPlan == null,
            ),
          if (syncReport != null)
            _buildCoordinatorSyncSection(
              syncReport: syncReport,
              reportDigestMismatch: syncReportDigestMismatch,
              planDigestMismatch: syncPlanDigestMismatch,
              summaryDigestMismatch: syncSummaryDigestMismatch,
              standaloneView:
                  s == null && explicitPlan == null && execReport == null,
            ),
          if (widget.controlLoopSnapshot != null ||
              widget.liveTransportBridge != null)
            _buildControlLoopAndTransportSection(
              snapshot:
                  widget.controlLoopSnapshot ??
                  widget.liveTransportBridge?.lastSnapshot,
              bridge: widget.liveTransportBridge,
            ),
          if (widget.auditTrail != null)
            _buildAuditTrailSection(widget.auditTrail!),
          if (widget.wireMesh != null)
            _buildWireMeshSection(widget.wireMesh!),
          if (widget.chaosReport != null)
            _buildChaosReportSection(widget.chaosReport!),
        ],
      ),
    );
  }

  Widget _buildControlLoopAndTransportSection({
    required ComputeSessionFleetControlLoopSnapshot? snapshot,
    required ComputeSessionFleetLiveTransportBridge? bridge,
  }) {
    final decodeResult = bridge?.lastInboundDecodeResult;
    final decodeError = decodeResult?.errorCode;
    final quarantined =
        snapshot?.quarantinedPeerIds ??
        bridge?.quarantinedPeerIds ??
        const <String>[];

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.transportSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '控制循环与传输桥',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (bridge != null)
                _badge(
                  label: bridge.isClosed ? '桥接已关闭' : '桥接运行中',
                  color: Color(
                    bridge.isClosed
                        ? EditingBayTokens.statusError
                        : EditingBayTokens.statusOk,
                  ),
                  icon:
                      bridge.isClosed
                          ? Icons.link_off_outlined
                          : Icons.hub_outlined,
                ),
              if (snapshot != null)
                _badge(
                  label: snapshot.receiverClosed ? '接收端已关闭' : '接收端正常',
                  color: Color(
                    snapshot.receiverClosed
                        ? EditingBayTokens.statusError
                        : EditingBayTokens.statusOk,
                  ),
                  icon:
                      snapshot.receiverClosed
                          ? Icons.portable_wifi_off_outlined
                          : Icons.check_circle_outline,
                ),
              MergeSemantics(
  child: Semantics(
    button: true,
    selected: _transportExpanded,
    child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: TextButton(
                  key: CrossDeviceFleetDiagnosticsStrip.transportToggleKey,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _transportExpanded = !_transportExpanded;
                      _copiedSummary = false;
                    });
                  },
                  child: Text(_transportExpanded ? '收起传输桥' : '展开传输桥'),
                ),
              ),
  ),
),
            ],
          ),
          if (_transportExpanded) ...[
            const SizedBox(height: 8),
            if (snapshot == null)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  '尚无控制循环快照（等待首次 runCycle；不伪造快照数据）',
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 12,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _metricPill('Cycle #${snapshot.cycleSequence}'),
                    _metricPill('Gen #${snapshot.receiverGeneration}'),
                    _metricPill('隔离节点 ${quarantined.length}'),
                    _metricPill(
                      'Loop ${_shortDigest(snapshot.loopDigest)}',
                    ),
                  ],
                ),
              ),
            if (bridge != null)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _metricPill('本端 ${bridge.localPeerId}'),
                  _metricPill('已发帧 ${bridge.publishedFrameCount}'),
                  _metricPill('入站接收 ${bridge.acceptedInboundFrameCount}'),
                  _metricPill('入站拒绝 ${bridge.rejectedInboundFrameCount}'),
                  _metricPill('入站流数 ${bridge.attachedInboundStreamCount}'),
                  if (decodeError != null)
                    _badge(
                      label: '最近拒绝: $decodeError',
                      color: const Color(EditingBayTokens.statusWarn),
                      icon: Icons.warning_amber_outlined,
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAuditTrailSection(ComputeSessionFleetAuditTrail trail) {
    final entries = trail.entries;
    final statusColor = trail.isClosed
        ? const Color(EditingBayTokens.textSecondary)
        : (trail.rejectedSessionMismatchCount > 0 ||
                  trail.nonMonotonicCycleCount > 0)
            ? const Color(EditingBayTokens.statusWarn)
            : const Color(EditingBayTokens.statusOk);
    final statusLabel = trail.isClosed ? '已关闭' : '记录中';

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.auditTrailSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '车队审计历史时间线',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: statusLabel,
                color: statusColor,
                icon: trail.isClosed
                    ? Icons.lock_outline
                    : Icons.history_outlined,
              ),
              _metricPill('${entries.length} / ${trail.maxEntries}'),
              _metricPill('Trail ${_shortDigest(trail.trailDigest)}'),
              if (trail.evictedCount > 0)
                _metricPill('已淘汰 ${trail.evictedCount}'),
              if (trail.rejectedSessionMismatchCount > 0)
                _badge(
                  label: '跨会话拒绝 ${trail.rejectedSessionMismatchCount}',
                  color: const Color(EditingBayTokens.statusWarn),
                  icon: Icons.warning_amber_outlined,
                ),
              if (trail.nonMonotonicCycleCount > 0)
                _badge(
                  label: '乱序周期 ${trail.nonMonotonicCycleCount}',
                  color: const Color(EditingBayTokens.statusWarn),
                  icon: Icons.swap_vert_outlined,
                ),
              MergeSemantics(
  child: Semantics(
    button: true,
    selected: _auditTrailExpanded,
    child: SizedBox(
                key: CrossDeviceFleetDiagnosticsStrip.auditTrailToggleKey,
                height: EditingBayTokens.minTouch,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _auditTrailExpanded = !_auditTrailExpanded;
                      _copiedSummary = false;
                    });
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    foregroundColor: const Color(EditingBayTokens.accent),
                  ),
                  icon: Icon(
                    _auditTrailExpanded
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 16,
                  ),
                  label: Text(
                    _auditTrailExpanded ? '收起审计历史' : '展开审计历史',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
  ),
),
            ],
          ),
          if (_auditTrailExpanded) ...[
            const SizedBox(height: 8),
            if (entries.isEmpty)
              const WorkbenchStateView.empty(
                title: '暂无审计周期记录',
                detail: '尚未录得车队控制循环快照；未伪造任何历史周期',
                compact: true,
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final entry in entries.reversed)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surface),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _metricPill('#${entry.sequenceIndex}'),
                          _metricPill(
                            'Cycle #${entry.snapshot.cycleSequence}',
                          ),
                          if (entry.delta.isBaseline)
                            _badge(
                              label: '基线',
                              color: const Color(EditingBayTokens.statusInfo),
                              icon: Icons.flag_outlined,
                            ),
                          if (!entry.delta.cycleSequenceMonotonic)
                            _badge(
                              label: '非单调',
                              color: const Color(EditingBayTokens.statusWarn),
                              icon: Icons.warning_amber_outlined,
                            ),
                          if (entry.delta.newlyQuarantinedPeerIds.isNotEmpty)
                            _badge(
                              label:
                                  '新增隔离 ${entry.delta.newlyQuarantinedPeerIds.join(", ")}',
                              color: const Color(EditingBayTokens.statusError),
                              icon: Icons.block_outlined,
                            ),
                          if (entry.delta.clearedQuarantinedPeerIds.isNotEmpty)
                            _badge(
                              label:
                                  '解除隔离 ${entry.delta.clearedQuarantinedPeerIds.join(", ")}',
                              color: const Color(EditingBayTokens.statusOk),
                              icon: Icons.verified_outlined,
                            ),
                          if (entry.delta.remediationActionCountDelta != 0)
                            _metricPill(
                              '动作差 ${entry.delta.remediationActionCountDelta > 0 ? "+" : ""}${entry.delta.remediationActionCountDelta}',
                            ),
                          if (entry.delta.receiverClosedTransition)
                            _badge(
                              label: '接收端关闭跃迁',
                              color: const Color(EditingBayTokens.statusWarn),
                              icon: Icons.portable_wifi_off_outlined,
                            ),
                          if (entry.delta.loopDigestChanged)
                            _metricPill(
                              'Loop ${_shortDigest(entry.snapshot.loopDigest)}',
                            ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildWireMeshSection(ComputeSessionFleetWireMesh mesh) {
    final attachedPeers = mesh.attachedPeerIds;
    final isolatedSet = mesh.isolatedPeerIds.toSet();
    final partitionedRoutes = mesh.partitionedRoutes;
    final heldRoutes = mesh.heldRoutes;
    final hasFaults =
        isolatedSet.isNotEmpty ||
        partitionedRoutes.isNotEmpty ||
        heldRoutes.isNotEmpty ||
        mesh.droppedByPartitionCount > 0 ||
        mesh.droppedByHoldOverflowCount > 0;
    final statusColor = mesh.isClosed
        ? const Color(EditingBayTokens.textSecondary)
        : hasFaults
            ? const Color(EditingBayTokens.statusWarn)
            : const Color(EditingBayTokens.statusOk);
    final statusLabel = mesh.isClosed
        ? '已关闭'
        : hasFaults
            ? '故障注入中'
            : '路由正常';

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.wireMeshSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '车队线缆路由与故障注入',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: statusLabel,
                color: statusColor,
                icon: mesh.isClosed
                    ? Icons.lock_outline
                    : hasFaults
                        ? Icons.warning_amber_outlined
                        : Icons.hub_outlined,
              ),
              _metricPill('节点 ${attachedPeers.length}'),
              _metricPill('Mesh ${_shortDigest(mesh.meshDigest)}'),
              if (isolatedSet.isNotEmpty)
                _badge(
                  label: '隔离 ${isolatedSet.length}',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.block_outlined,
                ),
              if (partitionedRoutes.isNotEmpty)
                _badge(
                  label: '分区路由 ${partitionedRoutes.length}',
                  color: const Color(EditingBayTokens.statusError),
                  icon: Icons.link_off_outlined,
                ),
              if (mesh.heldFrameCount > 0)
                _badge(
                  label: '暂存帧 ${mesh.heldFrameCount}',
                  color: const Color(EditingBayTokens.statusWarn),
                  icon: Icons.pause_circle_outline,
                ),
              if (mesh.reorderedFlushCount > 0)
                _metricPill('乱序冲刷 ${mesh.reorderedFlushCount}'),
              MergeSemantics(
  child: Semantics(
    button: true,
    selected: _wireMeshExpanded,
    child: SizedBox(
                key: CrossDeviceFleetDiagnosticsStrip.wireMeshToggleKey,
                height: EditingBayTokens.minTouch,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _wireMeshExpanded = !_wireMeshExpanded;
                      _copiedSummary = false;
                    });
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    foregroundColor: const Color(EditingBayTokens.accent),
                  ),
                  icon: Icon(
                    _wireMeshExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                  ),
                  label: Text(
                    _wireMeshExpanded ? '收起线缆拓扑' : '展开线缆拓扑',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
  ),
),
            ],
          ),
          if (_wireMeshExpanded) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _metricPill('已路由 ${mesh.routedFrameCount}'),
                _metricPill('已投递 ${mesh.deliveredFrameCount}'),
                _metricPill('暂存上限/路由 ${mesh.maxHeldPerRoute}'),
                _metricPill('分区丢弃 ${mesh.droppedByPartitionCount}'),
                _metricPill('溢流丢弃 ${mesh.droppedByHoldOverflowCount}'),
                _metricPill('乱序冲刷 ${mesh.reorderedFlushCount}'),
              ],
            ),
            const SizedBox(height: 8),
            if (attachedPeers.isEmpty)
              const WorkbenchStateView.empty(
                title: '暂无挂载线缆节点',
                detail: '当前线缆路由网未挂载同会话节点；未伪造任何连接拓扑',
                compact: true,
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final peerId in attachedPeers)
                    isolatedSet.contains(peerId)
                        ? _badge(
                            label: '$peerId · 已隔离',
                            color: const Color(EditingBayTokens.statusError),
                            icon: Icons.block_outlined,
                          )
                        : _metricPill(peerId),
                ],
              ),
            if (partitionedRoutes.isNotEmpty || heldRoutes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final route in partitionedRoutes)
                    _badge(
                      label: '${route.fromPeerId} → ${route.toPeerId} · 单向分区',
                      color: const Color(EditingBayTokens.statusError),
                      icon: Icons.link_off_outlined,
                    ),
                  for (final route in heldRoutes)
                    _badge(
                      label: '${route.fromPeerId} → ${route.toPeerId} · 暂存队列',
                      color: const Color(EditingBayTokens.statusWarn),
                      icon: Icons.pause_circle_outline,
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildChaosReportSection(ComputeSessionFleetChaosReport report) {
    final totalSteps = report.stepResults.length;
    final succeededSteps = report.stepResults.where((s) => s.succeeded).length;
    final allSucceeded = succeededSteps == totalSteps;
    final statusColor = allSucceeded
        ? const Color(EditingBayTokens.statusOk)
        : const Color(EditingBayTokens.statusWarn);
    final statusLabel = allSucceeded ? '演练通过' : '存在失败步进';

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '车队混沌演练审计报告',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: statusLabel,
                color: statusColor,
                icon: allSucceeded
                    ? Icons.check_circle_outline
                    : Icons.warning_amber_outlined,
              ),
              _metricPill(report.scenarioId),
              _metricPill('步进 $succeededSteps/$totalSteps'),
              _metricPill('报告 ${_shortDigest(report.reportDigest)}'),
              _badge(
                label: report.meshClosedAfterRun ? '网已回收' : '网未关闭',
                color: report.meshClosedAfterRun
                    ? const Color(EditingBayTokens.statusOk)
                    : const Color(EditingBayTokens.statusError),
                icon: report.meshClosedAfterRun
                    ? Icons.lock_outline
                    : Icons.lock_open_outlined,
              ),
              MergeSemantics(
  child: Semantics(
    button: true,
    selected: _chaosReportExpanded,
    child: SizedBox(
                key: CrossDeviceFleetDiagnosticsStrip.chaosReportToggleKey,
                height: EditingBayTokens.minTouch,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _chaosReportExpanded = !_chaosReportExpanded;
                      _copiedSummary = false;
                    });
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    foregroundColor: const Color(EditingBayTokens.accent),
                  ),
                  icon: Icon(
                    _chaosReportExpanded
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 16,
                  ),
                  label: Text(
                    _chaosReportExpanded ? '收起演练明细' : '展开演练明细',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
  ),
),
            ],
          ),
          if (_chaosReportExpanded) ...[
            const SizedBox(height: 8),
            if (report.peerSummaries.isEmpty)
              const WorkbenchStateView.empty(
                title: '暂无节点演练汇总',
                detail: '当前混沌报告未包含任何节点汇总数据',
                compact: true,
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final peer in report.peerSummaries)
                    _badge(
                      label:
                          '${peer.peerId} · 收${peer.acceptedInboundFrameCount}/拒${peer.rejectedInboundFrameCount} · 审${peer.auditTotalRecordedCount}(汰${peer.auditEvictedCount}) · ${_shortDigest(peer.auditTrailDigest)}',
                      color: peer.rejectedInboundFrameCount > 0
                          ? const Color(EditingBayTokens.statusWarn)
                          : const Color(EditingBayTokens.statusInfo),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            if (report.stepResults.isEmpty)
              const WorkbenchStateView.empty(
                title: '暂无演练步进记录',
                detail: '当前混沌报告未包含任何步进执行明细',
                compact: true,
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final step in report.stepResults)
                    _badge(
                      label:
                          '#${step.stepIndex} ${step.kind.name} (${step.affectedCount})${step.note.isEmpty ? '' : ' · ${step.note}'}',
                      color: step.succeeded
                          ? const Color(EditingBayTokens.statusOk)
                          : const Color(EditingBayTokens.statusError),
                      icon: step.succeeded
                          ? Icons.check_outlined
                          : Icons.error_outline,
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
