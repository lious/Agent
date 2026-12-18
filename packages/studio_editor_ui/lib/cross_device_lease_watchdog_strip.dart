/// P0 UI Batch 23: XD10 same-session compute lease watchdog & heartbeat
/// evacuation inline workbench strip.
///
/// Pure Flutter/Dart UI shell wired directly to
/// `packages/studio_peer_ui/lib/compute_session_lease_watchdog.dart`.
/// Strictly Web-safe, inline-only (zero popups), fail-closed on invalid inputs,
/// with all interactive targets >= 48x48dp and 3 non-dismissible honesty lock
/// badges.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum _WatchdogFilter { all, evacuate, stale, expired, healthy }

final class _ResolvedWatchdogState {
  const _ResolvedWatchdogState.ok(this.report) : errorMessage = null;
  const _ResolvedWatchdogState.error(this.errorMessage) : report = null;

  final ComputeSessionLeaseWatchdogReport? report;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

/// Inline dark-workbench strip rendering deterministic XD10 peer heartbeat &
/// chunk lease watchdog verdicts alongside the resulting peer-drain plan.
class CrossDeviceLeaseWatchdogStrip extends StatefulWidget {
  const CrossDeviceLeaseWatchdogStrip({
    super.key,
    required this.partitionPlan,
    required this.assemblyReport,
    required this.peers,
    required this.heartbeats,
    required this.activeLeases,
    required this.nowMs,
    required this.heartbeatTimeoutMs,
    required this.chunkLeaseTtlMs,
    this.localRoleOverride,
    this.onReportReady,
    this.onSelectPeer,
  });

  final ComputeWorkloadPartitionPlan partitionPlan;
  final ComputeWorkloadAssemblyReport assemblyReport;
  final List<ComputePeerCapabilityProfile> peers;
  final List<ComputePeerHeartbeatSample> heartbeats;
  final List<ComputeChunkLeaseSample> activeLeases;
  final int nowMs;
  final int heartbeatTimeoutMs;
  final int chunkLeaseTtlMs;
  final ComputeSessionRole? localRoleOverride;

  final ValueChanged<ComputeSessionLeaseWatchdogReport>? onReportReady;
  final ValueChanged<String>? onSelectPeer;

  @override
  State<CrossDeviceLeaseWatchdogStrip> createState() =>
      _CrossDeviceLeaseWatchdogStripState();
}

class _CrossDeviceLeaseWatchdogStripState
    extends State<CrossDeviceLeaseWatchdogStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _border = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _green = Color(EditingBayTokens.statusOk);
  static const Color _amber = Color(EditingBayTokens.statusWarn);
  static const Color _red = Color(EditingBayTokens.statusError);
  static const Color _sky = Color(EditingBayTokens.accent);

  late ComputeSessionRole _effectiveRole;
  late _ResolvedWatchdogState _resolved;
  _WatchdogFilter _filter = _WatchdogFilter.all;
  bool _showDigests = false;

  @override
  void initState() {
    super.initState();
    _effectiveRole = widget.localRoleOverride ?? widget.partitionPlan.localRole;
    _evaluateAndNotify();
  }

  @override
  void didUpdateWidget(covariant CrossDeviceLeaseWatchdogStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final roleChanged = oldWidget.localRoleOverride != widget.localRoleOverride;
    if (roleChanged) {
      _effectiveRole =
          widget.localRoleOverride ?? widget.partitionPlan.localRole;
    }
    if (roleChanged ||
        oldWidget.partitionPlan != widget.partitionPlan ||
        oldWidget.assemblyReport != widget.assemblyReport ||
        oldWidget.peers != widget.peers ||
        oldWidget.heartbeats != widget.heartbeats ||
        oldWidget.activeLeases != widget.activeLeases ||
        oldWidget.nowMs != widget.nowMs ||
        oldWidget.heartbeatTimeoutMs != widget.heartbeatTimeoutMs ||
        oldWidget.chunkLeaseTtlMs != widget.chunkLeaseTtlMs) {
      _evaluateAndNotify();
    }
  }

  void _evaluateAndNotify() {
    _resolved = _evaluate();
    final report = _resolved.report;
    if (report != null && widget.onReportReady != null) {
      widget.onReportReady!(report);
    }
  }

  _ResolvedWatchdogState _evaluate() {
    try {
      final report = ComputeSessionLeaseWatchdog.evaluate(
        partitionPlan: widget.partitionPlan,
        assemblyReport: widget.assemblyReport,
        peers: widget.peers,
        heartbeats: widget.heartbeats,
        activeLeases: widget.activeLeases,
        nowMs: widget.nowMs,
        heartbeatTimeoutMs: widget.heartbeatTimeoutMs,
        chunkLeaseTtlMs: widget.chunkLeaseTtlMs,
        localRoleOverride: _effectiveRole,
      );
      return _ResolvedWatchdogState.ok(report);
    } on ArgumentError catch (e) {
      return _ResolvedWatchdogState.error(
        '租约看门狗参数或会话状态校验失败：${e.message ?? e}',
      );
    }
  }

  void _toggleRole() {
    setState(() {
      _effectiveRole = _effectiveRole == ComputeSessionRole.coordinator
          ? ComputeSessionRole.worker
          : ComputeSessionRole.coordinator;
      _evaluateAndNotify();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_resolved.hasError) {
      return _buildErrorCard(_resolved.errorMessage!);
    }
    final report = _resolved.report!;
    final filteredVerdicts = _applyFilter(report.peerVerdicts);

    return Container(
      key: const Key('xd10_lease_watchdog_strip'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(report),
          const SizedBox(height: 12),
          _buildKpiRow(report),
          const SizedBox(height: 12),
          _buildDigestSection(report),
          const SizedBox(height: 12),
          _buildFilterRow(report),
          const SizedBox(height: 10),
          if (filteredVerdicts.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border),
              ),
              child: const Text(
                '当前筛选条件下暂无节点判定记录。',
                style: TextStyle(color: _textSecondary, fontSize: 13),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < filteredVerdicts.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  _buildVerdictCard(filteredVerdicts[i]),
                ],
              ],
            ),
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      key: const Key('xd10_lease_watchdog_error_card'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _red.withValues(alpha: 0.7)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _buildPill('租约看门狗校验阻断', _red),
              const Text(
                'Fail-Closed 保护已触发',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _border),
            ),
            child: Text(
              message,
              style: const TextStyle(color: _textPrimary, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildHeader(ComputeSessionLeaseWatchdogReport r) {
    final roleLabel = _effectiveRole == ComputeSessionRole.coordinator
        ? '协调者'
        : '工作端';

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        const Text(
          '同会话租约看门狗',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        _buildPill('会话 ${r.sessionId}', _sky),
        _buildPill('负载 ${r.workloadId}', _textSecondary),
        _buildPill(
          '时钟 ${r.nowMs}ms · 心跳≤${r.heartbeatTimeoutMs}ms · 租约≤${r.chunkLeaseTtlMs}ms',
          _amber,
        ),
        InkWell(
          key: const Key('xd10_lease_watchdog_role_toggle'),
          borderRadius: BorderRadius.circular(8),
          onTap: _toggleRole,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _sky.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _sky),
              ),
              child: Text(
                '当前角色：$roleLabel（点击切换）',
                style: const TextStyle(
                  color: _sky,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKpiRow(ComputeSessionLeaseWatchdogReport r) {
    final healthyCount = r.peerVerdicts
        .where((v) => v.health == ComputePeerLeaseHealth.healthy)
        .length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildKpiTile('健康节点', '$healthyCount / ${r.peerVerdicts.length}', _green),
        _buildKpiTile(
          '需撤离节点',
          '${r.evacuatedPeerIds.length}',
          r.evacuatedPeerIds.isEmpty ? _green : _red,
        ),
        _buildKpiTile(
          '过期租约分片',
          '${r.expiredLeaseJobIds.length}',
          r.expiredLeaseJobIds.isEmpty ? _green : _amber,
        ),
        _buildKpiTile(
          '撤离后重派/回退',
          '${r.drainPlan.reassignedToHealthyPeerCount} / ${r.drainPlan.evacuatedToLocalFallbackCount}',
          _sky,
        ),
      ],
    );
  }

  Widget _buildKpiTile(String label, String value, Color accent) {
    return Container(
      constraints: const BoxConstraints(minWidth: 118),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDigestSection(ComputeSessionLeaseWatchdogReport r) {
    final shortWd = r.watchdogSha256.length >= 12
        ? r.watchdogSha256.substring(0, 12)
        : r.watchdogSha256;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InkWell(
          key: const Key('xd10_lease_watchdog_hash_toggle'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _showDigests = !_showDigests),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    _showDigests ? '收起看门狗与撤离计划 SHA-256' : '展开看门狗与撤离计划 SHA-256',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'WD $shortWd…',
                    style: const TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showDigests) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildHashLine('看门狗封签 watchdogSha256', r.watchdogSha256),
                _buildHashLine(
                  '撤离计划 drainPlan.planSha256',
                  r.drainPlan.planSha256,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHashLine(String label, String digest) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            digest,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(ComputeSessionLeaseWatchdogReport r) {
    final all = r.peerVerdicts;
    final evacCount = all.where((v) => v.shouldEvacuate).length;
    final staleCount = all
        .where(
          (v) =>
              v.health == ComputePeerLeaseHealth.staleHeartbeat ||
              v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
        )
        .length;
    final expiredCount = all
        .where(
          (v) =>
              v.health == ComputePeerLeaseHealth.leaseExpired ||
              v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
        )
        .length;
    final healthyCount = all
        .where((v) => v.health == ComputePeerLeaseHealth.healthy)
        .length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_all'),
          label: '全部 (${all.length})',
          target: _WatchdogFilter.all,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_evacuate'),
          label: '需撤离 ($evacCount)',
          target: _WatchdogFilter.evacuate,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_stale'),
          label: '心跳失联 ($staleCount)',
          target: _WatchdogFilter.stale,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_expired'),
          label: '租约过期 ($expiredCount)',
          target: _WatchdogFilter.expired,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_healthy'),
          label: '健康 ($healthyCount)',
          target: _WatchdogFilter.healthy,
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _WatchdogFilter target,
  }) {
    final selected = _filter == target;
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _filter = target),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? _sky.withValues(alpha: 0.18) : _bgCard,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? _sky : _border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _sky : _textPrimary,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  List<ComputePeerWatchdogVerdict> _applyFilter(
    List<ComputePeerWatchdogVerdict> verdicts,
  ) {
    return switch (_filter) {
      _WatchdogFilter.all => verdicts,
      _WatchdogFilter.evacuate =>
        verdicts.where((v) => v.shouldEvacuate).toList(growable: false),
      _WatchdogFilter.stale =>
        verdicts
            .where(
              (v) =>
                  v.health == ComputePeerLeaseHealth.staleHeartbeat ||
                  v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
            )
            .toList(growable: false),
      _WatchdogFilter.expired =>
        verdicts
            .where(
              (v) =>
                  v.health == ComputePeerLeaseHealth.leaseExpired ||
                  v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
            )
            .toList(growable: false),
      _WatchdogFilter.healthy =>
        verdicts
            .where((v) => v.health == ComputePeerLeaseHealth.healthy)
            .toList(growable: false),
    };
  }

  Widget _buildVerdictCard(ComputePeerWatchdogVerdict v) {
    final (healthLabel, healthColor) = switch (v.health) {
      ComputePeerLeaseHealth.healthy => ('健康', _green),
      ComputePeerLeaseHealth.staleHeartbeat => ('心跳失联', _red),
      ComputePeerLeaseHealth.leaseExpired => ('租约过期', _amber),
      ComputePeerLeaseHealth.staleAndLeaseExpired => ('失联且租约过期', _red),
    };
    final ageLabel = v.heartbeatAgeMs == null
        ? '心跳间隔：无心跳样本'
        : '心跳间隔：${v.heartbeatAgeMs}ms';

    return InkWell(
      key: Key('xd10_lease_watchdog_peer_${v.peerId}'),
      borderRadius: BorderRadius.circular(8),
      onTap: () => widget.onSelectPeer?.call(v.peerId),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _bgCard,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _border),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                v.peerId,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _buildPill(healthLabel, healthColor),
              if (v.shouldEvacuate) _buildPill('触发撤离', _red),
              Text(
                ageLabel,
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              if (v.expiredJobIds.isNotEmpty)
                _buildPill('过期分片 ${v.expiredJobIds.length}', _amber),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHonestyFooter() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        _buildPill('直接 RTC 不可用（托管网络策略）', _amber),
        _buildPill('仅限云端 Linux 本机验证', _textSecondary),
        _buildPill('未完成六端真机验收', _textSecondary),
      ],
    );
  }

  Widget _buildPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
