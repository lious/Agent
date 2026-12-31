/// Inline cross-device fleet diagnostics & remediation strip (UI Batch 35 + 36).
/// Read-only consumer of XD10 Batch 32 [ComputeSessionDiagnosticsFleetSummary]
/// and Batch 33 [ComputeSessionFleetRemediationPlan].
/// Pure Flutter + EditingBayTokens; web-safe, zero modal popups, zero timers.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_final_4strips_i18n.dart';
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

  static const String directRtcLockLabel =
      CrossDeviceFinal4StripsStrings.zhHansDirectRtcLockLabel;
  static const String linuxScopeLockLabel =
      CrossDeviceFinal4StripsStrings.zhHansLinuxScopeLockLabel;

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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDeviceFinal4StripsStrings get _strings =>
      CrossDeviceFinal4StripsStrings.of(context);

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
        _strings.flOnline,
        Color(_palette.statusOk),
        Icons.check_circle_outline,
      ),
      ComputePeerDiagnosticsLiveness.stale => (
        _strings.flStale,
        Color(_palette.statusWarn),
        Icons.schedule_outlined,
      ),
      ComputePeerDiagnosticsLiveness.clockSkewed => (
        _strings.flClockSkew,
        Color(_palette.statusError),
        Icons.warning_amber_outlined,
      ),
    };
  }

  (String, Color, IconData) _readinessMeta(
    ComputeFleetRemediationReadiness readiness,
  ) {
    return switch (readiness) {
      ComputeFleetRemediationReadiness.idle => (
        _strings.flIdle,
        Color(_palette.textSecondary),
        Icons.hourglass_empty_outlined,
      ),
      ComputeFleetRemediationReadiness.ready => (
        _strings.flReadyNoAction,
        Color(_palette.statusOk),
        Icons.verified_outlined,
      ),
      ComputeFleetRemediationReadiness.actionRequired => (
        _strings.flActionRequired,
        Color(_palette.statusWarn),
        Icons.build_circle_outlined,
      ),
      ComputeFleetRemediationReadiness.blockedByPolicy => (
        _strings.flPolicyBlocked,
        Color(_palette.statusError),
        Icons.gpp_bad_outlined,
      ),
    };
  }

  (String, Color, IconData) _severityMeta(
    ComputeFleetRemediationSeverity severity,
  ) {
    return switch (severity) {
      ComputeFleetRemediationSeverity.critical => (
        _strings.flSeverityCritical,
        Color(_palette.statusError),
        Icons.error_outline,
      ),
      ComputeFleetRemediationSeverity.warning => (
        _strings.flSeverityWarning,
        Color(_palette.statusWarn),
        Icons.warning_amber_outlined,
      ),
      ComputeFleetRemediationSeverity.info => (
        _strings.flSeverityInfo,
        Color(_palette.statusInfo),
        Icons.info_outline,
      ),
    };
  }

  String _actionKindLabel(ComputeFleetRemediationActionKind kind) {
    return switch (kind) {
      ComputeFleetRemediationActionKind.quarantinePolicyViolator => _strings.flActQuarantine,
      ComputeFleetRemediationActionKind.rebuildReceiver => _strings.flActRebuildReceiver,
      ComputeFleetRemediationActionKind.resyncPeerClock => _strings.flActResyncClock,
      ComputeFleetRemediationActionKind.evictOrProbeStalePeer => _strings.flActEvictStale,
    };
  }

  Widget _buildFleetStatusBadge(ComputeSessionDiagnosticsFleetSummary? s) {
    final String label;
    final Color color;
    if (s == null) {
      label = _strings.flLiveNoSummary;
      color = Color(_palette.textSecondary);
    } else if (s.policyViolationCount > 0) {
      label = _strings.flLivePolicyBlocked;
      color = Color(_palette.statusError);
    } else if (s.fleetHealth == ComputeSessionFleetHealth.degraded) {
      label = _strings.flLiveDegraded;
      color = Color(_palette.statusWarn);
    } else if (s.fleetHealth == ComputeSessionFleetHealth.healthy) {
      label = _strings.flLiveHealthy;
      color = Color(_palette.statusOk);
    } else {
      label = _strings.flLiveEmpty;
      color = Color(_palette.textSecondary);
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
                    ? Color(_palette.accent)
                    : Color(_palette.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: _copiedSummary
                      ? Color(_palette.accent)
                      : Color(_palette.hairline),
                ),
              ),
              child: Text(
                _strings.flCopySummary,
                style: TextStyle(
                  color: _copiedSummary
                      ? Color(_palette.onAccent)
                      : Color(_palette.textPrimary),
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
        color: Color(_palette.surfaceRaised),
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
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: Color(_palette.textPrimary),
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
                ? Color(_palette.accent)
                : Color(_palette.surfaceRaised),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(
              color: selected
                  ? Color(_palette.accent)
                  : Color(_palette.hairline),
            ),
          ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected
                      ? Color(_palette.onAccent)
                      : Color(_palette.textPrimary),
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
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: peer.hasPolicyViolation
              ? Color(_palette.statusError)
              : Color(_palette.hairline),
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
                style: TextStyle(
                  color: Color(_palette.textPrimary),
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
                  color: Color(_palette.statusError),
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
                style: TextStyle(
                  color: Color(_palette.textSecondary),
                  fontSize: 11,
                ),
              ),
              Text(
                'age ${peer.ageMs}ms',
                style: TextStyle(
                  color: Color(_palette.textSecondary),
                  fontSize: 11,
                ),
              ),
              Text(
                'snap ${_shortDigest(peer.snapshotDigest)}',
                style: TextStyle(
                  color: Color(_palette.textSecondary),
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
        action.targetPeerId == null ? _strings.flSessionLevel : '${_strings.flPeerColonPrefix}${action.targetPeerId}';
    final onSelect = widget.onSelectAction;

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: action.severity == ComputeFleetRemediationSeverity.critical
              ? Color(_palette.statusError)
              : Color(_palette.hairline),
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
                style: TextStyle(
                  color: Color(_palette.textPrimary),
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
                style: TextStyle(
                  color: Color(_palette.textSecondary),
                  fontSize: 11,
                ),
              ),
              if (action.observedSequenceNumber != null)
                Text(
                  'seq #${action.observedSequenceNumber}',
                  style: TextStyle(
                    color: Color(_palette.textSecondary),
                    fontSize: 11,
                  ),
                ),
              if (action.observedAgeMs != null)
                Text(
                  'age ${action.observedAgeMs}ms',
                  style: TextStyle(
                    color: Color(_palette.textSecondary),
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
                    color: Color(_palette.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(_palette.accent),
                    ),
                  ),
                  child: Text(
                    _strings.flSelectAction,
                    style: TextStyle(
                      color: Color(_palette.accent),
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
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: plan.readiness ==
                  ComputeFleetRemediationReadiness.blockedByPolicy
              ? Color(_palette.statusError)
              : Color(_palette.hairline),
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
                _strings.flRemPlanTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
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
                  label: _strings.flRemPlanOnly,
                  color: Color(_palette.statusInfo),
                  icon: Icons.visibility_outlined,
                ),
              if (digestMismatch)
                _badge(
                  label: _strings.flDigestMismatchFleet,
                  color: Color(_palette.statusWarn),
                  icon: Icons.sync_problem_outlined,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metricPill('${_strings.flCritColonPrefix}${plan.criticalActionCount}'),
              _metricPill('${_strings.flWarnColonPrefix}${plan.warningActionCount}'),
              _metricPill('${_strings.flTotalActPrefix}${plan.totalActionCount}'),
              _metricPill('${_strings.flPlanDigestPrefix}${_shortDigest(plan.planDigest)}'),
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
                    color: Color(_palette.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(_palette.hairline),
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
                        color: Color(_palette.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Flexible(child: Text(
                        _remediationExpanded
                            ? '${_strings.flCollapseRemPrefix}${plan.actions.length}${_strings.flCloseParen}'
                            : '${_strings.flExpandRemPrefix}${plan.actions.length}${_strings.flCloseParen}',
                        style: TextStyle(
                          color: Color(_palette.textPrimary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      )),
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
                    label: '${_strings.allWord}${_strings.flOpenParen}${plan.actions.length}${_strings.flCloseParen}',
                    selected:
                        _remediationFilter == _RemediationSeverityFilter.all,
                    onTap: () => setState(
                      () => _remediationFilter = _RemediationSeverityFilter.all,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .remediationFilterCriticalKey,
                    label: '${_strings.flSeverityCritical}${_strings.flOpenParen}${criticalActions.length}${_strings.flCloseParen}',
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
                    label: '${_strings.flSeverityWarning}${_strings.flOpenParen}${warningActions.length}${_strings.flCloseParen}',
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
                Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WorkbenchStateView.empty(
                    title: _strings.flRemFilterEmptyTitle,
                    detail: _strings.flRemFilterEmptyDetail,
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
        _strings.flOutcomeApplied,
        Color(_palette.statusOk),
        Icons.check_circle_outline,
      ),
      ComputeRemediationActionOutcome.skippedAlreadyApplied => (
        _strings.flOutcomeSkipped,
        Color(_palette.textSecondary),
        Icons.fast_forward_outlined,
      ),
      ComputeRemediationActionOutcome.deferred => (
        _strings.flOutcomeDeferred,
        Color(_palette.statusWarn),
        Icons.schedule_outlined,
      ),
      ComputeRemediationActionOutcome.advisoryOnly => (
        _strings.flOutcomeAdvisory,
        Color(_palette.statusInfo),
        Icons.info_outline,
      ),
      ComputeRemediationActionOutcome.requiresSessionRebuild => (
        _strings.flOutcomeRebuild,
        Color(_palette.statusError),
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
        record.targetPeerId == null ? _strings.flSessionLevel : '${_strings.flPeerColonPrefix}${record.targetPeerId}';

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color(_palette.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: record.outcome ==
                  ComputeRemediationActionOutcome.requiresSessionRebuild
              ? Color(_palette.statusError)
              : Color(_palette.hairline),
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
                style: TextStyle(
                  color: Color(_palette.textPrimary),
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
              if (record.evictedFromReceiver) _metricPill(_strings.flEvictedFromReceiver),
              if (record.replayWatermarkPreserved) _metricPill(_strings.flReplayWatermark),
              if (record.quarantined)
                _badge(
                  label: _strings.flQuarantinedBadge,
                  color: Color(_palette.statusError),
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
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius / 2),
        border: Border.all(
          color: report.requiresRebuildCount > 0
              ? Color(_palette.statusError)
              : Color(_palette.hairline),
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
                _strings.flExecReportTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (report.requiresRebuildCount > 0)
                _badge(
                  label: _strings.flNeedRebuildReceiver,
                  color: Color(_palette.statusError),
                  icon: Icons.restart_alt_outlined,
                ),
              if (standaloneView)
                _badge(
                  label: _strings.flExecReportOnly,
                  color: Color(_palette.statusInfo),
                  icon: Icons.visibility_outlined,
                ),
              if (planDigestMismatch)
                _badge(
                  label: _strings.flPlanDigestMismatch,
                  color: Color(_palette.statusWarn),
                  icon: Icons.sync_problem_outlined,
                ),
              if (summaryDigestMismatch)
                _badge(
                  label: _strings.flDigestMismatchFleet,
                  color: Color(_palette.statusWarn),
                  icon: Icons.sync_problem_outlined,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metricPill('${_strings.flAppliedColon}${report.appliedCount}'),
              _metricPill('${_strings.flSkippedColon}${report.skippedCount}'),
              _metricPill('${_strings.flDeferredColon}${report.deferredCount}'),
              _metricPill('${_strings.flAdvisoryColon}${report.advisoryCount}'),
              _metricPill('${_strings.flNeedRebuildColon}${report.requiresRebuildCount}'),
              _metricPill(
                '${_strings.flAutoEvictPrefix}${report.allowAutoEvictStale ? _strings.flToggleOn : _strings.flToggleOff}',
              ),
              _metricPill('${_strings.flReportDigestPrefix}${_shortDigest(report.reportDigest)}'),
            ],
          ),
          if (report.quarantinedPeerIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _strings.flQuarantineListTitle,
                  style: TextStyle(
                    color: Color(_palette.textSecondary),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final peerId in report.quarantinedPeerIds) ...[
                  _metricPill(peerId),
                  _badge(
                    label: _strings.flQuarantinedBadge,
                    color: Color(_palette.statusError),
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
                            color: Color(_palette.surface),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: Color(_palette.accent),
                            ),
                          ),
                          child: Text(
                            _strings.flReleaseQuarantine,
                            style: TextStyle(
                              color: Color(_palette.accent),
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
                    color: Color(_palette.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(_palette.hairline),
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
                        color: Color(_palette.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Flexible(child: Text(
                        _executionExpanded
                            ? '${_strings.flCollapseExecPrefix}${report.records.length}${_strings.flCloseParen}'
                            : '${_strings.flExpandExecPrefix}${report.records.length}${_strings.flCloseParen}',
                        style: TextStyle(
                          color: Color(_palette.textPrimary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      )),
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
                    label: '${_strings.allWord}${_strings.flOpenParen}${report.records.length}${_strings.flCloseParen}',
                    selected: _executionFilter == _ExecutionOutcomeFilter.all,
                    onTap: () => setState(
                      () => _executionFilter = _ExecutionOutcomeFilter.all,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .executionFilterAppliedKey,
                    label: '${_strings.flOutcomeApplied}${_strings.flOpenParen}${appliedRecords.length}${_strings.flCloseParen}',
                    selected:
                        _executionFilter == _ExecutionOutcomeFilter.applied,
                    onTap: () => setState(
                      () => _executionFilter = _ExecutionOutcomeFilter.applied,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip
                        .executionFilterPendingKey,
                    label: '${_strings.flPendingWord}${_strings.flOpenParen}${pendingRecords.length}${_strings.flCloseParen}',
                    selected:
                        _executionFilter == _ExecutionOutcomeFilter.pending,
                    onTap: () => setState(
                      () => _executionFilter = _ExecutionOutcomeFilter.pending,
                    ),
                  ),
                ],
              ),
              if (visibleRecords.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WorkbenchStateView.empty(
                    title: _strings.flExecFilterEmptyTitle,
                    detail: _strings.flExecFilterEmptyDetail,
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
      ComputeCoordinatorOfflineTrigger.quarantined => _strings.flTrigQuarantined,
      ComputeCoordinatorOfflineTrigger.evictedStale => _strings.flTrigEvictedStale,
    };
  }

  (String, Color, IconData) _syncOutcomeMeta(
    ComputeCoordinatorSyncOutcome outcome,
  ) {
    return switch (outcome) {
      ComputeCoordinatorSyncOutcome.markedOfflineAndRebalanced => (
        _strings.flSyncOfflinedRebalanced,
        Color(_palette.statusOk),
        Icons.swap_horiz_outlined,
      ),
      ComputeCoordinatorSyncOutcome.markedOfflineNoActiveJobs => (
        _strings.flSyncOfflinedNoInflight,
        Color(_palette.statusInfo),
        Icons.power_settings_new_outlined,
      ),
      ComputeCoordinatorSyncOutcome.alreadyOffline => (
        _strings.flSyncAlreadyOffline,
        Color(_palette.textSecondary),
        Icons.cloud_off_outlined,
      ),
      ComputeCoordinatorSyncOutcome.peerNotInCoordinator => (
        _strings.flSyncUnknownPeer,
        Color(_palette.statusWarn),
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
            color: Color(_palette.surface),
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
        color: Color(_palette.surfaceRaised),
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
                style: TextStyle(
                  color: Color(_palette.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: _syncTriggerLabel(record.trigger),
                color: Color(_palette.statusInfo),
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
                    prefix: _strings.flRebalanceWord,
                    accentColor: Color(_palette.statusOk),
                  ),
                for (final jobId in record.fallbackToLocalJobIds)
                  _buildSyncJobChip(
                    jobId: jobId,
                    prefix: _strings.flLocalFallbackWord,
                    accentColor: Color(_palette.statusWarn),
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
        color: Color(_palette.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(
          color: syncReport.sessionRebuildRequired
              ? Color(_palette.statusError)
              : Color(_palette.hairline),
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
                _strings.flSyncTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (standaloneView)
                _badge(
                  label: _strings.flSyncOnlyView,
                  color: Color(_palette.statusInfo),
                  icon: Icons.visibility_outlined,
                ),
              if (syncReport.sessionRebuildRequired)
                _badge(
                  label: _strings.flSyncNeedRebuild,
                  color: Color(_palette.statusError),
                  icon: Icons.restart_alt_outlined,
                ),
              if (reportDigestMismatch)
                _badge(
                  label: _strings.flExecReportMismatch,
                  color: Color(_palette.statusError),
                  icon: Icons.sync_problem_outlined,
                ),
              if (planDigestMismatch)
                _badge(
                  label: _strings.flPlanDigestMismatch,
                  color: Color(_palette.statusError),
                  icon: Icons.sync_problem_outlined,
                ),
              if (summaryDigestMismatch)
                _badge(
                  label: _strings.flDigestMismatchFleet,
                  color: Color(_palette.statusError),
                  icon: Icons.sync_problem_outlined,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metricPill('${_strings.flNewOfflineColon}${syncReport.offlinedPeerCount}'),
              _metricPill('${_strings.flAlreadyOfflineColon}${syncReport.alreadyOfflinePeerCount}'),
              _metricPill('${_strings.flUnknownColon}${syncReport.unknownPeerCount}'),
              _metricPill('${_strings.flRebalancedJobsColon}${syncReport.totalRebalancedJobCount}'),
              _metricPill('${_strings.flLocalFallbackJobsColon}${syncReport.totalLocalFallbackJobCount}'),
              _metricPill('${_strings.flSyncDigestPrefix}${_shortDigest(syncReport.syncDigest)}'),
              if (syncReport.activeQuarantinedPeerIds.isNotEmpty)
                _metricPill(
                  '${_strings.flActiveQuarantinedColon}${syncReport.activeQuarantinedPeerIds.join(', ')}',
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
                    color: Color(_palette.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(_palette.hairline),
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
                        color: Color(_palette.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Flexible(child: Text(
                        _syncExpanded
                            ? '${_strings.flCollapseSyncPrefix}${syncReport.records.length}${_strings.flCloseParen}'
                            : '${_strings.flExpandSyncPrefix}${syncReport.records.length}${_strings.flCloseParen}',
                        style: TextStyle(
                          color: Color(_palette.textPrimary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      )),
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
                    label: '${_strings.allWord}${_strings.flOpenParen}${syncReport.records.length}${_strings.flCloseParen}',
                    selected: _syncFilter == _SyncRecordFilter.all,
                    onTap: () => setState(
                      () => _syncFilter = _SyncRecordFilter.all,
                    ),
                  ),
                  _filterButton(
                    key:
                        CrossDeviceFleetDiagnosticsStrip.syncFilterRebalancedKey,
                    label: '${_strings.flWithRebalanced}${_strings.flOpenParen}${rebalancedRecords.length}${_strings.flCloseParen}',
                    selected: _syncFilter == _SyncRecordFilter.rebalanced,
                    onTap: () => setState(
                      () => _syncFilter = _SyncRecordFilter.rebalanced,
                    ),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip.syncFilterFallbackKey,
                    label: '${_strings.flWithFallback}${_strings.flOpenParen}${fallbackRecords.length}${_strings.flCloseParen}',
                    selected: _syncFilter == _SyncRecordFilter.fallback,
                    onTap: () => setState(
                      () => _syncFilter = _SyncRecordFilter.fallback,
                    ),
                  ),
                ],
              ),
              if (visibleRecords.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WorkbenchStateView.empty(
                    title: _strings.flSyncFilterEmptyTitle,
                    detail: _strings.flSyncFilterEmptyDetail,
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
        color: Color(_palette.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(_palette.hairline)),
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
                _strings.flFleetTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _badge(
                label: _strings.honestyDirectRtcUnavailable,
                color: Color(_palette.statusWarn),
                icon: Icons.lock_outline,
              ),
              _badge(
                label: _strings.honestyLinuxOnlyLocal,
                color: Color(_palette.statusInfo),
                icon: Icons.verified_outlined,
              ),
              _buildFleetStatusBadge(s),
              if (s != null) _buildCopySummaryButton(s),
              if (s != null && _copiedSummary)
                Semantics(
                  key: CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey,
                  liveRegion: true,
                  child: _badge(
                    label: _strings.flCopiedSummary,
                    color: Color(_palette.statusOk),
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
            WorkbenchStateView.empty(
              title: _strings.flNoSummaryTitle,
              detail: _strings.flNoSummaryDetail,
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
                    label: _strings.flHealthNormal,
                    color: Color(_palette.statusOk),
                    icon: Icons.check_circle_outline,
                  )
                else
                  _badge(
                    label: _strings.flHealthDegraded,
                    color: Color(_palette.statusError),
                    icon: Icons.error_outline,
                  ),
                if (s.policyViolationCount > 0)
                  _badge(
                    label: 'POLICY_VIOLATION',
                    color: Color(_palette.statusError),
                    icon: Icons.gpp_bad_outlined,
                  ),
                if (s.policyViolationCount > 0)
                  _badge(
                    label: '${_strings.flViolatorsColon}${s.policyViolationCount}',
                    color: Color(_palette.statusError),
                  ),
                if (s.receiverClosed)
                  _badge(
                    label: _strings.flReceiverClosed,
                    color: Color(_palette.statusWarn),
                    icon: Icons.portable_wifi_off_outlined,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Directionality(
            key: const Key('x51_fleet_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: _metricPill(s.sessionId),
          ),
                _metricPill(
                  '${_strings.flNodesPrefix}${s.totalPeerCount}${_strings.flOpenParen}${_strings.flOnline} ${s.freshPeerCount} / ${_strings.flStale} ${s.stalePeerCount} / ${_strings.flClockSkew} ${s.clockSkewedPeerCount}${_strings.flCloseParen}',
                ),
                _metricPill(
                  '${_strings.flEnvelopesPrefix}${s.acceptedEnvelopeCount}${_strings.flRejectedSlash}${s.rejectedEnvelopeCount}',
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
                    color: Color(_palette.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(_palette.hairline),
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
                        color: Color(_palette.textPrimary),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _expanded
                            ? '${_strings.flCollapsePeersPrefix}${s.peers.length}${_strings.flCloseParen}'
                            : '${_strings.flExpandPeersPrefix}${s.peers.length}${_strings.flCloseParen}',
                        style: TextStyle(
                          color: Color(_palette.textPrimary),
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
                    label: '${_strings.allWord}${_strings.flOpenParen}${s.peers.length}${_strings.flCloseParen}',
                    selected: _filter == _FleetPeerFilter.all,
                    onTap: () => setState(() => _filter = _FleetPeerFilter.all),
                  ),
                  _filterButton(
                    key: CrossDeviceFleetDiagnosticsStrip.filterAnomalyKey,
                    label: '${_strings.flAnomalyWord}${_strings.flOpenParen}${s.peers.where(_isAnomaly).length}${_strings.flCloseParen}',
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
                    return Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: WorkbenchStateView.empty(
                        title: _strings.flNoAnomalyTitle,
                        detail: _strings.flNoAnomalyDetail,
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
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _strings.flTransportTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (bridge != null)
                _badge(
                  label: bridge.isClosed ? _strings.flBridgeClosed : _strings.flBridgeRunning,
                  color: Color(
                    bridge.isClosed
                        ? _palette.statusError
                        : _palette.statusOk,
                  ),
                  icon:
                      bridge.isClosed
                          ? Icons.link_off_outlined
                          : Icons.hub_outlined,
                ),
              if (snapshot != null)
                _badge(
                  label: snapshot.receiverClosed ? _strings.flRxClosed : _strings.flRxHealthy,
                  color: Color(
                    snapshot.receiverClosed
                        ? _palette.statusError
                        : _palette.statusOk,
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
                  child: Text(_transportExpanded ? _strings.flCollapseTransport : _strings.flExpandTransport),
                ),
              ),
  ),
),
            ],
          ),
          if (_transportExpanded) ...[
            const SizedBox(height: 8),
            if (snapshot == null)
              Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  _strings.flNoLoopSnapshot,
                  style: TextStyle(
                    color: Color(_palette.textSecondary),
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
                    _metricPill('${_strings.flQuarantinedCountPrefix}${quarantined.length}'),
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
                  _metricPill('${_strings.flLocalPeerPrefix}${bridge.localPeerId}'),
                  _metricPill('${_strings.flPublishedFramesPrefix}${bridge.publishedFrameCount}'),
                  _metricPill('${_strings.flInboundAcceptedPrefix}${bridge.acceptedInboundFrameCount}'),
                  _metricPill('${_strings.flInboundRejectedPrefix}${bridge.rejectedInboundFrameCount}'),
                  _metricPill('${_strings.flInboundStreamsPrefix}${bridge.attachedInboundStreamCount}'),
                  if (decodeError != null)
                    _badge(
                      label: '${_strings.flLastRejectColon}$decodeError',
                      color: Color(_palette.statusWarn),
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
        ? Color(_palette.textSecondary)
        : (trail.rejectedSessionMismatchCount > 0 ||
                  trail.nonMonotonicCycleCount > 0)
            ? Color(_palette.statusWarn)
            : Color(_palette.statusOk);
    final statusLabel = trail.isClosed ? _strings.flClosedWord : _strings.flRecordingWord;

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.auditTrailSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _strings.flAuditTrailTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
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
                _metricPill('${_strings.flEvictedPrefix}${trail.evictedCount}'),
              if (trail.rejectedSessionMismatchCount > 0)
                _badge(
                  label: '${_strings.flCrossSessionRejectPrefix}${trail.rejectedSessionMismatchCount}',
                  color: Color(_palette.statusWarn),
                  icon: Icons.warning_amber_outlined,
                ),
              if (trail.nonMonotonicCycleCount > 0)
                _badge(
                  label: '${_strings.flNonMonotonicCyclesPrefix}${trail.nonMonotonicCycleCount}',
                  color: Color(_palette.statusWarn),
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
                    foregroundColor: Color(_palette.accent),
                  ),
                  icon: Icon(
                    _auditTrailExpanded
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 16,
                  ),
                  label: Text(
                    _auditTrailExpanded ? _strings.flCollapseAudit : _strings.flExpandAudit,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
  ),
),
            ],
          ),
          if (_auditTrailExpanded) ...[
            SizedBox(height: 8),
            if (entries.isEmpty)
              WorkbenchStateView.empty(
                title: _strings.flNoAuditTitle,
                detail: _strings.flNoAuditDetail,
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
                        color: Color(_palette.surface),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: Color(_palette.hairline),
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
                              label: _strings.flBaselineWord,
                              color: Color(_palette.statusInfo),
                              icon: Icons.flag_outlined,
                            ),
                          if (!entry.delta.cycleSequenceMonotonic)
                            _badge(
                              label: _strings.flNonMonotonicWord,
                              color: Color(_palette.statusWarn),
                              icon: Icons.warning_amber_outlined,
                            ),
                          if (entry.delta.newlyQuarantinedPeerIds.isNotEmpty)
                            _badge(
                              label:
                                  '${_strings.flNewlyQuarantinedPrefix}${entry.delta.newlyQuarantinedPeerIds.join(", ")}',
                              color: Color(_palette.statusError),
                              icon: Icons.block_outlined,
                            ),
                          if (entry.delta.clearedQuarantinedPeerIds.isNotEmpty)
                            _badge(
                              label:
                                  '${_strings.flClearedQuarantinedPrefix}${entry.delta.clearedQuarantinedPeerIds.join(", ")}',
                              color: Color(_palette.statusOk),
                              icon: Icons.verified_outlined,
                            ),
                          if (entry.delta.remediationActionCountDelta != 0)
                            _metricPill(
                              '${_strings.flActionDeltaPrefix}${entry.delta.remediationActionCountDelta > 0 ? "+" : ""}${entry.delta.remediationActionCountDelta}',
                            ),
                          if (entry.delta.receiverClosedTransition)
                            _badge(
                              label: _strings.flRxClosedTransition,
                              color: Color(_palette.statusWarn),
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
        ? Color(_palette.textSecondary)
        : hasFaults
            ? Color(_palette.statusWarn)
            : Color(_palette.statusOk);
    final statusLabel = mesh.isClosed
        ? _strings.flClosedWord
        : hasFaults
            ? _strings.flFaultInjecting
            : _strings.flRoutingNormal;

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.wireMeshSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _strings.flWireMeshTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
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
              _metricPill('${_strings.flNodesPrefix}${attachedPeers.length}'),
              _metricPill('Mesh ${_shortDigest(mesh.meshDigest)}'),
              if (isolatedSet.isNotEmpty)
                _badge(
                  label: '${_strings.flIsolatedPrefix}${isolatedSet.length}',
                  color: Color(_palette.statusError),
                  icon: Icons.block_outlined,
                ),
              if (partitionedRoutes.isNotEmpty)
                _badge(
                  label: '${_strings.flPartitionRoutesPrefix}${partitionedRoutes.length}',
                  color: Color(_palette.statusError),
                  icon: Icons.link_off_outlined,
                ),
              if (mesh.heldFrameCount > 0)
                _badge(
                  label: '${_strings.flHeldFramesPrefix}${mesh.heldFrameCount}',
                  color: Color(_palette.statusWarn),
                  icon: Icons.pause_circle_outline,
                ),
              if (mesh.reorderedFlushCount > 0)
                _metricPill('${_strings.flReorderedFlushPrefix}${mesh.reorderedFlushCount}'),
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
                    foregroundColor: Color(_palette.accent),
                  ),
                  icon: Icon(
                    _wireMeshExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                  ),
                  label: Text(
                    _wireMeshExpanded ? _strings.flCollapseMesh : _strings.flExpandMesh,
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
                _metricPill('${_strings.flRoutedPrefix}${mesh.routedFrameCount}'),
                _metricPill('${_strings.flDeliveredPrefix}${mesh.deliveredFrameCount}'),
                _metricPill('${_strings.flMaxHeldPrefix}${mesh.maxHeldPerRoute}'),
                _metricPill('${_strings.flDroppedPartitionPrefix}${mesh.droppedByPartitionCount}'),
                _metricPill('${_strings.flDroppedOverflowPrefix}${mesh.droppedByHoldOverflowCount}'),
                _metricPill('${_strings.flReorderedFlushPrefix}${mesh.reorderedFlushCount}'),
              ],
            ),
            SizedBox(height: 8),
            if (attachedPeers.isEmpty)
              WorkbenchStateView.empty(
                title: _strings.flNoMeshTitle,
                detail: _strings.flNoMeshDetail,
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
                            label: '$peerId · ${_strings.flQuarantinedBadge}',
                            color: Color(_palette.statusError),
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
                      label: '${route.fromPeerId} → ${route.toPeerId} · ${_strings.flOneWayPartition}',
                      color: Color(_palette.statusError),
                      icon: Icons.link_off_outlined,
                    ),
                  for (final route in heldRoutes)
                    _badge(
                      label: '${route.fromPeerId} → ${route.toPeerId} · ${_strings.flHoldQueue}',
                      color: Color(_palette.statusWarn),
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
        ? Color(_palette.statusOk)
        : Color(_palette.statusWarn);
    final statusLabel = allSucceeded ? _strings.flChaosPass : _strings.flChaosFail;

    return Container(
      key: CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(_palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _strings.flChaosTitle,
                style: TextStyle(
                  color: Color(_palette.textPrimary),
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
              _metricPill('${_strings.flStepsPrefix}$succeededSteps/$totalSteps'),
              _metricPill('${_strings.flReportPrefix}${_shortDigest(report.reportDigest)}'),
              _badge(
                label: report.meshClosedAfterRun ? _strings.flMeshClosed : _strings.flMeshOpen,
                color: report.meshClosedAfterRun
                    ? Color(_palette.statusOk)
                    : Color(_palette.statusError),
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
                    foregroundColor: Color(_palette.accent),
                  ),
                  icon: Icon(
                    _chaosReportExpanded
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 16,
                  ),
                  label: Text(
                    _chaosReportExpanded ? _strings.flCollapseChaos : _strings.flExpandChaos,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
  ),
),
            ],
          ),
          if (_chaosReportExpanded) ...[
            SizedBox(height: 8),
            if (report.peerSummaries.isEmpty)
              WorkbenchStateView.empty(
                title: _strings.flNoChaosPeersTitle,
                detail: _strings.flNoChaosPeersDetail,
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
                          '${peer.peerId} · ${_strings.flShortRecv}${peer.acceptedInboundFrameCount}/${_strings.flShortRej}${peer.rejectedInboundFrameCount} · ${_strings.flShortAudit}${peer.auditTotalRecordedCount}(${_strings.flShortEvict}${peer.auditEvictedCount}) · ${_shortDigest(peer.auditTrailDigest)}',
                      color: peer.rejectedInboundFrameCount > 0
                          ? Color(_palette.statusWarn)
                          : Color(_palette.statusInfo),
                    ),
                ],
              ),
            SizedBox(height: 8),
            if (report.stepResults.isEmpty)
              WorkbenchStateView.empty(
                title: _strings.flNoChaosStepsTitle,
                detail: _strings.flNoChaosStepsDetail,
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
                          ? Color(_palette.statusOk)
                          : Color(_palette.statusError),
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
