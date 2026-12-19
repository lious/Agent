/// Inline cross-device fleet diagnostics & remediation strip (UI Batch 35 + 36).
/// Read-only consumer of XD10 Batch 32 [ComputeSessionDiagnosticsFleetSummary]
/// and Batch 33 [ComputeSessionFleetRemediationPlan].
/// Pure Flutter + EditingBayTokens; web-safe, zero modal popups, zero timers.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';

enum _FleetPeerFilter { all, anomalies }

enum _RemediationSeverityFilter { all, critical, warning }

enum _ExecutionOutcomeFilter { all, applied, pending }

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

  @override
  State<CrossDeviceFleetDiagnosticsStrip> createState() =>
      _CrossDeviceFleetDiagnosticsStripState();
}

class _CrossDeviceFleetDiagnosticsStripState
    extends State<CrossDeviceFleetDiagnosticsStrip> {
  static const ComputeSessionDiagnosticsFleetRemediationPlanner _planner =
      ComputeSessionDiagnosticsFleetRemediationPlanner();

  late bool _expanded;
  late bool _remediationExpanded;
  late bool _executionExpanded;
  _FleetPeerFilter _filter = _FleetPeerFilter.all;
  _RemediationSeverityFilter _remediationFilter =
      _RemediationSeverityFilter.all;
  _ExecutionOutcomeFilter _executionFilter = _ExecutionOutcomeFilter.all;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
    _remediationExpanded = widget.initiallyRemediationExpanded;
    _executionExpanded = widget.initiallyExecutionExpanded;
  }

  @override
  void didUpdateWidget(covariant CrossDeviceFleetDiagnosticsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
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
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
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
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        onTap: onTap,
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
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: InkWell(
                key: CrossDeviceFleetDiagnosticsStrip.remediationToggleKey,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                onTap: () => setState(
                  () => _remediationExpanded = !_remediationExpanded,
                ),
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
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: InkWell(
                key: CrossDeviceFleetDiagnosticsStrip.executionToggleKey,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                onTap: () => setState(
                  () => _executionExpanded = !_executionExpanded,
                ),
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

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final explicitPlan = widget.remediationPlan;
    final execReport = widget.executionReport;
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
            ],
          ),
          const SizedBox(height: 8),
          if (isSummaryEmpty && explicitPlan == null && execReport == null)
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
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: InkWell(
                key: CrossDeviceFleetDiagnosticsStrip.toggleKey,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                onTap: () => setState(() => _expanded = !_expanded),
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
        ],
      ),
    );
  }
}
