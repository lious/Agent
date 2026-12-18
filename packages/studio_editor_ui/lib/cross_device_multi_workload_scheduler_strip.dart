import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';

/// Inline high-contrast dark workbench strip for XD10 Batch 19
/// `ComputeSessionMultiWorkloadScheduler`
/// (`studio.computeSessionMultiWorkloadSchedule.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, and zero direct-RTC toggles.
class CrossDeviceMultiWorkloadSchedulerStrip extends StatefulWidget {
  const CrossDeviceMultiWorkloadSchedulerStrip({
    super.key,
    required this.sessionId,
    required this.initialLocalRole,
    required this.peers,
    required this.workloads,
    this.onScheduleChanged,
  });

  final String sessionId;
  final ComputeSessionRole initialLocalRole;
  final List<ComputePeerCapabilityProfile> peers;
  final List<ComputePrioritizedWorkloadSpec> workloads;
  final ValueChanged<ComputeSessionMultiWorkloadSchedule>? onScheduleChanged;

  @override
  State<CrossDeviceMultiWorkloadSchedulerStrip> createState() =>
      _CrossDeviceMultiWorkloadSchedulerStripState();
}

class _CrossDeviceMultiWorkloadSchedulerStripState
    extends State<CrossDeviceMultiWorkloadSchedulerStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentInfo = Color(EditingBayTokens.accent);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  late ComputeSessionRole _localRole;
  ComputeWorkloadPriority? _priorityFilter;

  @override
  void initState() {
    super.initState();
    _localRole = widget.initialLocalRole;
  }

  @override
  void didUpdateWidget(
    covariant CrossDeviceMultiWorkloadSchedulerStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLocalRole != widget.initialLocalRole) {
      _localRole = widget.initialLocalRole;
    }
  }

  (ComputeSessionMultiWorkloadSchedule?, String?) _computeSchedule() {
    try {
      final schedule = ComputeSessionMultiWorkloadScheduler.schedule(
        sessionId: widget.sessionId,
        localRole: _localRole,
        peers: widget.peers,
        workloads: widget.workloads,
      );
      return (schedule, null);
    } on ArgumentError catch (err) {
      return (null, err.toString());
    }
  }

  void _selectRole(ComputeSessionRole role) {
    if (_localRole == role) {
      return;
    }
    setState(() {
      _localRole = role;
    });
    final (schedule, error) = _computeSchedule();
    if (error == null && schedule != null) {
      widget.onScheduleChanged?.call(schedule);
    }
  }

  Color _priorityColor(ComputeWorkloadPriority priority) {
    switch (priority) {
      case ComputeWorkloadPriority.critical:
        return _accentBlock;
      case ComputeWorkloadPriority.high:
        return _accentWarn;
      case ComputeWorkloadPriority.normal:
        return _accentInfo;
      case ComputeWorkloadPriority.background:
        return _textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final (schedule, error) = _computeSchedule();
    if (error != null || schedule == null) {
      return Container(
        key: const Key('xd10_multi_workload_error_card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _accentBlock),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '跨端多作业优先级与全局槽位调度 · 输入校验失败（Fail-Closed）',
              style: TextStyle(
                color: _accentBlock,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              error ?? '未知校验错误',
              style: const TextStyle(color: _textSecondary, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final filteredWorkloads = _priorityFilter == null
        ? schedule.scheduledWorkloads
        : schedule.scheduledWorkloads
            .where((entry) => entry.priority == _priorityFilter)
            .toList(growable: false);

    final sortedPeerIds = schedule.peerSlotUsageByPeerId.keys.toList()..sort();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '跨端多作业优先级与全局槽位调度（studio.computeSessionMultiWorkloadSchedule.v1）',
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _accentInfo.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _accentInfo),
                ),
                child: Text(
                  '角色 ${schedule.localRole.name}',
                  style: const TextStyle(
                    color: _accentInfo,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 3 non-dismissible honesty badges.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _honestyBadge(
                '直接 RTC 不可用 (directRtcAvailable=${schedule.directRtcAvailable})',
              ),
              _honestyBadge(
                schedule.verifiedOnLinuxOnly ? '仅云端 Linux 验证' : '非仅云端 Linux 验证',
              ),
              _honestyBadge(
                schedule.sixPlatformHardwareVerified ? '六端真机已验收' : '六端真机未验收',
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Summary card.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '会话 ${schedule.sessionId} · 当前角色 ${schedule.localRole.name}',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _metricPill(
                      key: const Key('xd10_multi_count_workloads'),
                      label: '作业总数',
                      value: '${schedule.totalWorkloadCount}',
                      color: _accentInfo,
                    ),
                    _metricPill(
                      key: const Key('xd10_multi_count_chunks'),
                      label: '分片总数',
                      value: '${schedule.totalChunkCount}',
                      color: _textPrimary,
                    ),
                    _metricPill(
                      key: const Key('xd10_multi_count_remote'),
                      label: '远端分发',
                      value: '${schedule.totalRemoteChunkCount}',
                      color: _accentReady,
                    ),
                    _metricPill(
                      key: const Key('xd10_multi_count_local'),
                      label: '本地回落',
                      value: '${schedule.totalLocalFallbackChunkCount}',
                      color: _accentWarn,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  sortedPeerIds.isEmpty
                      ? '节点槽位占用：无'
                      : '节点槽位占用：${sortedPeerIds.map((id) => '$id=${schedule.peerSlotUsageByPeerId[id]}').join(' · ')}',
                  style: const TextStyle(color: _textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 8),
                const Text(
                  '调度摘要 scheduleSha256（64-hex）',
                  style: TextStyle(
                    color: _textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  schedule.scheduleSha256,
                  key: const Key('xd10_multi_schedule_sha256'),
                  style: const TextStyle(color: _textPrimary, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Inline role switcher (>= 48x48dp). Preserves worker honestly until user clicks.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                key: const Key('xd10_multi_role_coordinator'),
                label: '协同调度 (coordinator)',
                selected: _localRole == ComputeSessionRole.coordinator,
                accentColor: _accentReady,
                onTap: () => _selectRole(ComputeSessionRole.coordinator),
              ),
              _touchChip(
                key: const Key('xd10_multi_role_standalone'),
                label: '单机回落 (standalone)',
                selected: _localRole == ComputeSessionRole.standalone,
                accentColor: _accentWarn,
                onTap: () => _selectRole(ComputeSessionRole.standalone),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Inline priority filter chips (>= 48x48dp).
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                key: const Key('xd10_multi_filter_all'),
                label: '全部 (${schedule.scheduledWorkloads.length})',
                selected: _priorityFilter == null,
                accentColor: _accentInfo,
                onTap: () => setState(() => _priorityFilter = null),
              ),
              ...ComputeWorkloadPriority.values.map((priority) {
                final count = schedule.scheduledWorkloads
                    .where((e) => e.priority == priority)
                    .length;
                return _touchChip(
                  key: Key('xd10_multi_filter_${priority.name}'),
                  label: '${priority.name} ($count)',
                  selected: _priorityFilter == priority,
                  accentColor: _priorityColor(priority),
                  onTap: () => setState(() => _priorityFilter = priority),
                );
              }),
            ],
          ),
          const SizedBox(height: 10),
          if (filteredWorkloads.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: const Text(
                '当前优先级筛选条件下无调度作业。',
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
            )
          else
            Column(
              children: filteredWorkloads
                  .map(_buildWorkloadCard)
                  .toList(growable: false),
            ),
        ],
      ),
    );
  }

  Widget _buildWorkloadCard(ComputeScheduledWorkloadEntry entry) {
    final priorityColor = _priorityColor(entry.priority);
    final totalChunks = entry.partitionPlan.chunks.length;
    return Container(
      key: Key('xd10_multi_workload_card_${entry.dispatchRank}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${entry.dispatchRank} · ${entry.partitionPlan.workloadId} · ${entry.partitionPlan.kind.name}',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: priorityColor),
                ),
                child: Text(
                  entry.priority.name,
                  style: TextStyle(
                    color: priorityColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '提交序 #${entry.submissionOrder} · 总分片 $totalChunks · '
            '远端分发 ${entry.remoteChunkCount} · 本地回落 ${entry.localFallbackChunkCount}',
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _honestyBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _metricPill({
    required Key key,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        '$label：$value',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _touchChip({
    required Key key,
    required String label,
    required bool selected,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? accentColor.withValues(alpha: 0.18)
                  : _cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? accentColor : _borderColor,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? accentColor : _textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
