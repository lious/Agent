/// Inline cross-device fleet diagnostics strip (UI Batch 35).
/// Read-only consumer of XD10 Batch 32 [ComputeSessionDiagnosticsFleetSummary].
/// Pure Flutter + EditingBayTokens; web-safe, zero modal popups, zero timers.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';

enum _FleetPeerFilter { all, anomalies }

/// High-contrast dark workbench strip displaying multi-device compute session
/// fleet health, liveness counts, policy violation fail-closed cues, and
/// inline expandable peer rows sorted by senderPeerId.
class CrossDeviceFleetDiagnosticsStrip extends StatefulWidget {
  const CrossDeviceFleetDiagnosticsStrip({
    required this.summary,
    this.initiallyExpanded = false,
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

  static const String directRtcLockLabel = '直接 RTC 不可用（托管网络策略）';
  static const String linuxScopeLockLabel = '仅限云端 Linux 本机验证';

  final ComputeSessionDiagnosticsFleetSummary? summary;
  final bool initiallyExpanded;

  @override
  State<CrossDeviceFleetDiagnosticsStrip> createState() =>
      _CrossDeviceFleetDiagnosticsStripState();
}

class _CrossDeviceFleetDiagnosticsStripState
    extends State<CrossDeviceFleetDiagnosticsStrip> {
  late bool _expanded;
  _FleetPeerFilter _filter = _FleetPeerFilter.all;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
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

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final isEmpty =
        s == null || s.fleetHealth == ComputeSessionFleetHealth.empty;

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
          if (isEmpty)
            const WorkbenchStateView.empty(
              title: '暂无多端车队诊断摘要',
              detail: '尚未接收到远端节点诊断信封；未伪造任何在线节点或心跳数据',
              compact: true,
            )
          else ...[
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
        ],
      ),
    );
  }
}
