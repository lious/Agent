import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum _DrainDestinationFilter { all, reassignedToPeer, localFallback }

/// Inline high-contrast dark workbench strip for XD10 Batch 18
/// `ComputeSessionPeerDrainPlanner` (`studio.computeSessionPeerDrainPlan.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, and zero direct-RTC toggles.
class CrossDevicePeerDrainStrip extends StatefulWidget {
  const CrossDevicePeerDrainStrip({
    super.key,
    required this.partitionPlan,
    required this.assemblyReport,
    required this.availablePeers,
    this.initialExplicitDrainPeerIds = const <String>{},
    this.initialEvacuateOfflineOrIneligiblePeers = true,
    this.localRoleOverride,
    this.onPlanChanged,
  });

  final ComputeWorkloadPartitionPlan partitionPlan;
  final ComputeWorkloadAssemblyReport assemblyReport;
  final List<ComputePeerCapabilityProfile> availablePeers;
  final Set<String> initialExplicitDrainPeerIds;
  final bool initialEvacuateOfflineOrIneligiblePeers;
  final ComputeSessionRole? localRoleOverride;
  final ValueChanged<ComputeSessionPeerDrainPlan>? onPlanChanged;

  @override
  State<CrossDevicePeerDrainStrip> createState() =>
      _CrossDevicePeerDrainStripState();
}

class _CrossDevicePeerDrainStripState extends State<CrossDevicePeerDrainStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentInfo = Color(EditingBayTokens.accent);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  late Set<String> _explicitDrainPeerIds;
  late bool _evacuateOfflineOrIneligiblePeers;
  _DrainDestinationFilter _destinationFilter = _DrainDestinationFilter.all;

  @override
  void initState() {
    super.initState();
    _explicitDrainPeerIds = Set<String>.from(widget.initialExplicitDrainPeerIds);
    _evacuateOfflineOrIneligiblePeers =
        widget.initialEvacuateOfflineOrIneligiblePeers;
  }

  @override
  void didUpdateWidget(covariant CrossDevicePeerDrainStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialExplicitDrainPeerIds !=
        widget.initialExplicitDrainPeerIds) {
      _explicitDrainPeerIds = Set<String>.from(
        widget.initialExplicitDrainPeerIds,
      );
    }
    if (oldWidget.initialEvacuateOfflineOrIneligiblePeers !=
        widget.initialEvacuateOfflineOrIneligiblePeers) {
      _evacuateOfflineOrIneligiblePeers =
          widget.initialEvacuateOfflineOrIneligiblePeers;
    }
  }

  (ComputeSessionPeerDrainPlan?, String?) _computePlan() {
    try {
      final plan = ComputeSessionPeerDrainPlanner.planDrain(
        partitionPlan: widget.partitionPlan,
        assemblyReport: widget.assemblyReport,
        availablePeers: widget.availablePeers,
        explicitDrainPeerIds: _explicitDrainPeerIds,
        evacuateOfflineOrIneligiblePeers: _evacuateOfflineOrIneligiblePeers,
        localRoleOverride: widget.localRoleOverride,
      );
      return (plan, null);
    } on ArgumentError catch (err) {
      return (null, err.toString());
    }
  }

  void _notifyIfValid() {
    final (plan, error) = _computePlan();
    if (error == null && plan != null) {
      widget.onPlanChanged?.call(plan);
    }
  }

  void _toggleAutoEvacuate() {
    setState(() {
      _evacuateOfflineOrIneligiblePeers = !_evacuateOfflineOrIneligiblePeers;
    });
    _notifyIfValid();
  }

  void _toggleExplicitDrainPeer(String peerId) {
    setState(() {
      if (_explicitDrainPeerIds.contains(peerId)) {
        _explicitDrainPeerIds.remove(peerId);
      } else {
        _explicitDrainPeerIds.add(peerId);
      }
    });
    _notifyIfValid();
  }

  String _formatUs(int us) {
    final seconds = us / 1000000.0;
    return '${seconds.toStringAsFixed(2)}s';
  }

  String _drainReasonLabel(ComputePeerDrainReason reason) {
    switch (reason) {
      case ComputePeerDrainReason.explicitDrain:
        return '显式排空 (explicitDrain)';
      case ComputePeerDrainReason.peerOffline:
        return '节点离线 (peerOffline)';
      case ComputePeerDrainReason.peerNotAcceptingJobs:
        return '拒收任务 (peerNotAcceptingJobs)';
      case ComputePeerDrainReason.peerGplBlocked:
        return 'GPL 合规阻断 (peerGplBlocked)';
      case ComputePeerDrainReason.peerMissingFromSnapshot:
        return '快照缺失 (peerMissingFromSnapshot)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final (plan, error) = _computePlan();
    if (error != null || plan == null) {
      return Container(
        key: const Key('xd10_drain_error_card'),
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
              '跨端节点排空与疏散编排 · 输入校验失败（Fail-Closed）',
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

    final filteredEvacuations = plan.evacuatedAssignments.where((evac) {
      switch (_destinationFilter) {
        case _DrainDestinationFilter.all:
          return true;
        case _DrainDestinationFilter.reassignedToPeer:
          return evac.decision.executionMode == ComputeExecutionMode.peerOffload;
        case _DrainDestinationFilter.localFallback:
          return evac.decision.executionMode ==
              ComputeExecutionMode.localFallback;
      }
    }).toList(growable: false);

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
                  '跨端节点排空与在途分片疏散（studio.computeSessionPeerDrainPlan.v1）',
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
                  color: (plan.evacuatedAssignments.isEmpty
                          ? _accentReady
                          : _accentWarn)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: plan.evacuatedAssignments.isEmpty
                        ? _accentReady
                        : _accentWarn,
                  ),
                ),
                child: Text(
                  plan.evacuatedAssignments.isEmpty
                      ? '无需疏散 (0)'
                      : '待疏散分片 (${plan.evacuatedAssignments.length})',
                  style: TextStyle(
                    color: plan.evacuatedAssignments.isEmpty
                        ? _accentReady
                        : _accentWarn,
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
                '直接 RTC 不可用 (directRtcAvailable=${plan.directRtcAvailable})',
              ),
              _honestyBadge(
                plan.verifiedOnLinuxOnly ? '仅云端 Linux 验证' : '非仅云端 Linux 验证',
              ),
              _honestyBadge(
                plan.sixPlatformHardwareVerified ? '六端真机已验收' : '六端真机未验收',
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Summary card: metadata, drained peers, five counts & 64-hex planSha256.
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
                  '会话 ${plan.sessionId} · 作业 ${plan.workloadId} · '
                  '类型 ${plan.kind.name} · 角色 ${plan.localRole.name}',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '已排空节点：${plan.drainedPeerIds.isEmpty ? '无' : plan.drainedPeerIds.join(', ')}',
                  style: const TextStyle(color: _textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _metricPill(
                      key: const Key('xd10_drain_count_reassigned'),
                      label: '转交健康节点',
                      value: '${plan.reassignedToHealthyPeerCount}',
                      color: _accentReady,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_local_fallback'),
                      label: '回落本地',
                      value: '${plan.evacuatedToLocalFallbackCount}',
                      color: _accentWarn,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_preserved_completed'),
                      label: '保留已完成',
                      value: '${plan.preservedCompletedChunkCount}',
                      color: _accentInfo,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_unaffected_pending'),
                      label: '保留健康在途',
                      value: '${plan.unaffectedPendingChunkCount}',
                      color: _textSecondary,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_skipped_failed'),
                      label: '跳过已失败',
                      value: '${plan.skippedFailedChunkCount}',
                      color: _accentBlock,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '计划摘要 planSha256（64-hex）',
                  style: TextStyle(
                    color: _textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  plan.planSha256,
                  key: const Key('xd10_drain_plan_sha256'),
                  style: const TextStyle(color: _textPrimary, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Inline toggle for evacuateOfflineOrIneligiblePeers (>= 48x48dp).
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _touchChip(
                key: const Key('xd10_drain_toggle_auto_evacuate'),
                label: _evacuateOfflineOrIneligiblePeers
                    ? '自动疏散离线/不合规节点：开启'
                    : '自动疏散离线/不合规节点：关闭',
                selected: _evacuateOfflineOrIneligiblePeers,
                accentColor: _accentInfo,
                onTap: _toggleAutoEvacuate,
              ),
              ...widget.availablePeers.map((peer) {
                final selected = _explicitDrainPeerIds.contains(peer.peerId);
                return _touchChip(
                  key: Key('xd10_drain_peer_chip_${peer.peerId}'),
                  label: selected
                      ? '排空 ${peer.peerId}（已选）'
                      : '排空 ${peer.peerId}',
                  selected: selected,
                  accentColor: _accentWarn,
                  onTap: () => _toggleExplicitDrainPeer(peer.peerId),
                );
              }),
            ],
          ),
          const SizedBox(height: 10),
          // Inline destination filter chips (>= 48x48dp).
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                key: const Key('xd10_drain_filter_all'),
                label: '全部 (${plan.evacuatedAssignments.length})',
                selected: _destinationFilter == _DrainDestinationFilter.all,
                accentColor: _accentInfo,
                onTap: () => setState(
                  () => _destinationFilter = _DrainDestinationFilter.all,
                ),
              ),
              _touchChip(
                key: const Key('xd10_drain_filter_reassigned'),
                label: '转交健康节点 (${plan.reassignedToHealthyPeerCount})',
                selected: _destinationFilter ==
                    _DrainDestinationFilter.reassignedToPeer,
                accentColor: _accentReady,
                onTap: () => setState(
                  () => _destinationFilter =
                      _DrainDestinationFilter.reassignedToPeer,
                ),
              ),
              _touchChip(
                key: const Key('xd10_drain_filter_local_fallback'),
                label: '回落本地执行 (${plan.evacuatedToLocalFallbackCount})',
                selected:
                    _destinationFilter == _DrainDestinationFilter.localFallback,
                accentColor: _accentWarn,
                onTap: () => setState(
                  () => _destinationFilter =
                      _DrainDestinationFilter.localFallback,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (filteredEvacuations.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: const Text(
                '当前筛选条件下无待疏散分片。',
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
            )
          else
            Column(
              children: filteredEvacuations
                  .map(_buildEvacuationCard)
                  .toList(growable: false),
            ),
        ],
      ),
    );
  }

  Widget _buildEvacuationCard(ComputePeerDrainEvacuation evac) {
    final isPeerOffload =
        evac.decision.executionMode == ComputeExecutionMode.peerOffload;
    final targetLabel = isPeerOffload
        ? '转交健康节点：${evac.decision.selectedPeerId ?? '未知'}'
        : '回落本地执行 (${evac.decision.fallbackCode?.name ?? 'localFallback'})';
    final badgeColor = isPeerOffload ? _accentReady : _accentWarn;

    return Container(
      key: Key('xd10_drain_evac_card_${evac.chunkIndex}'),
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
                  '分片 #${evac.chunkIndex} · ${evac.jobId}',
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
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: badgeColor),
                ),
                child: Text(
                  targetLabel,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '时间范围：${_formatUs(evac.startUs)} – ${_formatUs(evac.endUs)} '
            '（时长 ${_formatUs(evac.durationUs)}）',
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            '源节点：${evac.sourcePeerId} · 排空原因：${_drainReasonLabel(evac.drainReason)}',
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
