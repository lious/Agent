/// Pure-Flutter inline XD10 same-session cross-device timeline compute workload
/// partition & slot-balanced routing strip.
///
/// Directly imports pure-Dart Web-safe sub-libraries from
/// `package:studio_peer_ui/` without modal popups, without any direct-RTC
/// retry or bypass toggle, and with permanent `directRtcAvailable: false` and
/// `verifiedOnLinuxOnly: true` honesty invariants.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum PartitionRouteFilter { all, peerOffload, localFallback }

class CrossDeviceWorkloadPartitionStrip extends StatefulWidget {
  const CrossDeviceWorkloadPartitionStrip({
    super.key,
    required this.sessionId,
    required this.initialRole,
    required this.request,
    required this.peers,
    this.onPlanUpdated,
    this.onPlanningError,
  });

  static const Key statusBadgeKey = Key('xd10_partition_status_badge');
  static const Key filterAllKey = Key('xd10_partition_filter_all');
  static const Key filterPeerKey = Key('xd10_partition_filter_peer');
  static const Key filterFallbackKey = Key('xd10_partition_filter_fallback');
  static const Key filterEmptyKey = Key('xd10_partition_filter_empty');
  static const Key copySummaryKey = Key('xd10_partition_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_partition_copied_badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  static String buildDeterministicPartitionSummary(
    ComputeWorkloadPartitionPlan plan,
  ) {
    final StringBuffer buffer = StringBuffer()
      ..writeln('schema=${ComputeWorkloadPartitionPlan.schemaId}')
      ..writeln('sessionId=${plan.sessionId}')
      ..writeln('workloadId=${plan.workloadId}')
      ..writeln('kind=${plan.kind.name}')
      ..writeln('localRole=${plan.localRole.name}')
      ..writeln('coveredDurationUs=${plan.coveredDurationUs}')
      ..writeln('totalDurationUs=${plan.totalDurationUs}')
      ..writeln('chunkCount=${plan.chunks.length}')
      ..writeln('peerOffloadChunkCount=${plan.peerOffloadChunkCount}')
      ..writeln('localFallbackChunkCount=${plan.localFallbackChunkCount}');
    for (final ComputeWorkloadChunkAssignment chunk in plan.chunks) {
      buffer.writeln(
        'chunk#${chunk.chunkIndex}: [${chunk.startUs},${chunk.endUs}) '
        'mode=${chunk.decision.executionMode.name} '
        'peer=${chunk.decision.selectedPeerId ?? 'none'} '
        'lane=${chunk.decision.selectedLane} '
        'fallback=${chunk.decision.fallbackCode?.name ?? 'none'}',
      );
    }
    for (final String lock in permanentHonestyLocks) {
      buffer.writeln('lock=$lock');
    }
    return buffer.toString().trimRight();
  }

  final String sessionId;
  final ComputeSessionRole initialRole;
  final ComputeWorkloadPartitionRequest request;
  final List<ComputePeerCapabilityProfile> peers;
  final ValueChanged<ComputeWorkloadPartitionPlan>? onPlanUpdated;
  final ValueChanged<String>? onPlanningError;

  @override
  State<CrossDeviceWorkloadPartitionStrip> createState() =>
      _CrossDeviceWorkloadPartitionStripState();
}

class _CrossDeviceWorkloadPartitionStripState
    extends State<CrossDeviceWorkloadPartitionStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _bgRaised = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentSelected = Color(EditingBayTokens.accent);
  static const Color _onAccent = Color(EditingBayTokens.onAccent);
  static const Color _accentPeer = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _accentInfo = Color(EditingBayTokens.statusInfo);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  late ComputeWorkloadKind _selectedKind;
  late ComputeSessionRole _selectedRole;
  PartitionRouteFilter _routeFilter = PartitionRouteFilter.all;
  bool _copiedSummary = false;
  ComputeWorkloadPartitionPlan? _plan;
  String? _planningError;

  @override
  void initState() {
    super.initState();
    _selectedKind = widget.request.kind;
    _selectedRole = widget.initialRole;
    _recompute(notifyPostFrame: true);
  }

  @override
  void didUpdateWidget(
    covariant CrossDeviceWorkloadPartitionStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRole != widget.initialRole) {
      _selectedRole = widget.initialRole;
    }
    if (oldWidget.request.kind != widget.request.kind) {
      _selectedKind = widget.request.kind;
    }
    if (oldWidget.sessionId != widget.sessionId ||
        oldWidget.initialRole != widget.initialRole ||
        oldWidget.request != widget.request ||
        oldWidget.peers != widget.peers) {
      _copiedSummary = false;
      _recompute(notifyPostFrame: false);
    }
  }

  void _recompute({required bool notifyPostFrame}) {
    try {
      final ComputeWorkloadPartitionRequest effectiveRequest =
          ComputeWorkloadPartitionRequest(
        workloadId: widget.request.workloadId,
        kind: _selectedKind,
        totalDurationUs: widget.request.totalDurationUs,
        targetChunkDurationUs: widget.request.targetChunkDurationUs,
        minChunkDurationUs: widget.request.minChunkDurationUs,
        maxChunks: widget.request.maxChunks,
        preferHardwareLane: widget.request.preferHardwareLane,
        allowCpuFallback: widget.request.allowCpuFallback,
      );
      final ComputeWorkloadPartitionPlan nextPlan =
          ComputeWorkloadPartitionPlanner.plan(
        sessionId: widget.sessionId,
        localRole: _selectedRole,
        request: effectiveRequest,
        peers: widget.peers,
      );
      _plan = nextPlan;
      _planningError = null;
      if (notifyPostFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onPlanUpdated?.call(nextPlan);
          }
        });
      } else {
        widget.onPlanUpdated?.call(nextPlan);
      }
    } on ArgumentError catch (e) {
      final String message = e.toString();
      _plan = null;
      _planningError = message;
      _copiedSummary = false;
      if (notifyPostFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onPlanningError?.call(message);
          }
        });
      } else {
        widget.onPlanningError?.call(message);
      }
    }
  }

  void _selectKind(ComputeWorkloadKind kind) {
    setState(() {
      _selectedKind = kind;
      _copiedSummary = false;
      _recompute(notifyPostFrame: false);
    });
  }

  void _selectRole(ComputeSessionRole role) {
    setState(() {
      _selectedRole = role;
      _copiedSummary = false;
      _recompute(notifyPostFrame: false);
    });
  }

  void _selectFilter(PartitionRouteFilter filter) {
    setState(() {
      _routeFilter = filter;
      _copiedSummary = false;
    });
  }

  void _replan() {
    setState(() {
      _copiedSummary = false;
      _recompute(notifyPostFrame: false);
    });
  }

  Future<void> _copySummary() async {
    final ComputeWorkloadPartitionPlan? plan = _plan;
    if (plan == null || _planningError != null) {
      return;
    }
    final String summary =
        CrossDeviceWorkloadPartitionStrip.buildDeterministicPartitionSummary(
      plan,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ComputeWorkloadPartitionPlan? plan = _plan;
    final String? error = _planningError;

    return Container(
      key: const Key('xd10_partition_strip_root'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(plan, error),
          const SizedBox(height: 12),
          _buildHonestyBanner(plan),
          const SizedBox(height: 12),
          _buildInlineSelectors(),
          const SizedBox(height: 12),
          if (error != null)
            _buildErrorBlock(error)
          else if (plan != null) ...<Widget>[
            _buildSummaryCard(plan),
            const SizedBox(height: 12),
            _buildChunkList(plan),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(ComputeWorkloadPartitionPlan? plan, String? error) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                const Text(
                  'XD10 同会话跨设备算力分片与槽位路由规划',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _buildStatusBadge(plan, error),
              ],
            ),
            const SizedBox(height: 2),
            const Text(
              'studio.computeWorkloadPartition.v1 · 纯 Dart 无间隙微秒分片与 LGPL 安全路由',
              style: TextStyle(color: _textMuted, fontSize: 12),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (error == null && plan != null)
              Semantics(
                button: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: InkWell(
                    key: CrossDeviceWorkloadPartitionStrip.copySummaryKey,
                    onTap: _copySummary,
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _bgCard,
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(color: _borderColor),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            '复制分片摘要',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (error == null && plan != null && _copiedSummary)
              Container(
                key: CrossDeviceWorkloadPartitionStrip.copiedBadgeKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _accentPeer.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(color: _accentPeer),
                ),
                child: const Text(
                  '已复制分片摘要',
                  style: TextStyle(
                    color: _accentPeer,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Semantics(
              button: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: InkWell(
                  key: const Key('xd10_partition_replan_button'),
                  onTap: _replan,
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _accentSelected,
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(color: _accentSelected),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          '重新规划分片',
                          style: TextStyle(
                            color: _onAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusBadge(ComputeWorkloadPartitionPlan? plan, String? error) {
    final String label;
    final Color tone;
    if (error != null) {
      label = '参数阻断';
      tone = _accentBlocked;
    } else if (plan != null &&
        plan.peerOffloadChunkCount > 0 &&
        plan.localFallbackChunkCount == 0) {
      label = '全量远端卸载';
      tone = _accentPeer;
    } else if (plan != null &&
        plan.peerOffloadChunkCount > 0 &&
        plan.localFallbackChunkCount > 0) {
      label = '混合回退路由';
      tone = _accentInfo;
    } else {
      label = '全量本地回退';
      tone = _accentWarn;
    }

    return Container(
      key: CrossDeviceWorkloadPartitionStrip.statusBadgeKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: tone),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tone,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildHonestyBanner(ComputeWorkloadPartitionPlan? plan) {
    final bool directRtc = plan?.directRtcAvailable ?? false;
    final bool linuxOnly = plan?.verifiedOnLinuxOnly ?? true;

    return Container(
      key: const Key('xd10_partition_honesty_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accentWarn.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _accentWarn.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '诚实口径硬锁（不可关闭 · 托管网络策略下直接 RTC 不可用，绝不提供重试或绕过开关）',
            style: TextStyle(
              color: _accentWarn,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _pill('directRtcAvailable: $directRtc', _accentBlocked),
              _pill('verifiedOnLinuxOnly: $linuxOnly', _accentWarn),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInlineSelectors() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '工作负载类型（ComputeWorkloadKind）',
            style: TextStyle(color: _textMuted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final ComputeWorkloadKind kind in ComputeWorkloadKind.values)
                _selectorChip(
                  chipKey: Key('xd10_partition_kind_${kind.name}'),
                  label: kind.name,
                  selected: _selectedKind == kind,
                  onTap: () => _selectKind(kind),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            '本地会话角色（ComputeSessionRole）',
            style: TextStyle(color: _textMuted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final ComputeSessionRole role in ComputeSessionRole.values)
                _selectorChip(
                  chipKey: Key('xd10_partition_role_${role.name}'),
                  label: role.name,
                  selected: _selectedRole == role,
                  onTap: () => _selectRole(role),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _selectorChip({
    required Key chipKey,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final Color borderColor = selected ? _accentSelected : _borderColor;
    final Color bgColor = selected ? _accentSelected : _bgSurface;

    return Semantics(
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: InkWell(
          key: chipKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? _onAccent : _textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBlock(String error) {
    return Container(
      key: const Key('xd10_partition_error_block'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accentBlocked.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _accentBlocked),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Fail-Closed 拦截：XD10 分片规划参数非法',
            style: TextStyle(
              color: _accentBlocked,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            error,
            style: const TextStyle(color: _textPrimary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(ComputeWorkloadPartitionPlan plan) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: <Widget>[
          _metricTile(
            '时间轴覆盖',
            '${plan.coveredDurationUs} / ${plan.totalDurationUs} us',
            _textPrimary,
          ),
          _metricTile(
            '总分片数',
            '${plan.chunks.length} 片',
            _textPrimary,
          ),
          _metricTile(
            '远端卸载（peerOffload）',
            '${plan.peerOffloadChunkCount} 片',
            _accentPeer,
          ),
          _metricTile(
            '本地回退（localFallback）',
            '${plan.localFallbackChunkCount} 片',
            _accentWarn,
          ),
        ],
      ),
    );
  }

  List<ComputeWorkloadChunkAssignment> _filteredChunks(
    ComputeWorkloadPartitionPlan plan,
  ) {
    switch (_routeFilter) {
      case PartitionRouteFilter.all:
        return plan.chunks;
      case PartitionRouteFilter.peerOffload:
        return plan.chunks
            .where(
              (ComputeWorkloadChunkAssignment c) =>
                  c.decision.executionMode == ComputeExecutionMode.peerOffload,
            )
            .toList(growable: false);
      case PartitionRouteFilter.localFallback:
        return plan.chunks
            .where(
              (ComputeWorkloadChunkAssignment c) =>
                  c.decision.executionMode != ComputeExecutionMode.peerOffload,
            )
            .toList(growable: false);
    }
  }

  Widget _buildChunkList(ComputeWorkloadPartitionPlan plan) {
    final List<ComputeWorkloadChunkAssignment> visibleChunks =
        _filteredChunks(plan);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '有序微秒分片与槽位路由明细',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _selectorChip(
                chipKey: CrossDeviceWorkloadPartitionStrip.filterAllKey,
                label: '全部 (${plan.chunks.length})',
                selected: _routeFilter == PartitionRouteFilter.all,
                onTap: () => _selectFilter(PartitionRouteFilter.all),
              ),
              _selectorChip(
                chipKey: CrossDeviceWorkloadPartitionStrip.filterPeerKey,
                label: '远端卸载 (${plan.peerOffloadChunkCount})',
                selected: _routeFilter == PartitionRouteFilter.peerOffload,
                onTap: () => _selectFilter(PartitionRouteFilter.peerOffload),
              ),
              _selectorChip(
                chipKey: CrossDeviceWorkloadPartitionStrip.filterFallbackKey,
                label: '本地回退 (${plan.localFallbackChunkCount})',
                selected: _routeFilter == PartitionRouteFilter.localFallback,
                onTap: () => _selectFilter(PartitionRouteFilter.localFallback),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (visibleChunks.isEmpty)
            Container(
              key: CrossDeviceWorkloadPartitionStrip.filterEmptyKey,
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _bgRaised,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _borderColor),
              ),
              child: const Text(
                '当前筛选条件下暂无匹配分片，可切换回「全部」查看完整槽位路由明细。',
                style: TextStyle(color: _textMuted, fontSize: 12),
              ),
            )
          else
            for (final ComputeWorkloadChunkAssignment chunk in visibleChunks)
              _buildChunkRow(chunk),
        ],
      ),
    );
  }

  Widget _buildChunkRow(ComputeWorkloadChunkAssignment chunk) {
    final bool isPeer =
        chunk.decision.executionMode == ComputeExecutionMode.peerOffload;
    final Color tone = isPeer ? _accentPeer : _accentWarn;
    final String target = isPeer
        ? 'peerOffload -> ${chunk.decision.selectedPeerId ?? "-"} (${chunk.decision.selectedLane})'
        : 'localFallback (${chunk.decision.fallbackCode?.name ?? "localCpu"})';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            '#${chunk.chunkIndex}',
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '[${chunk.startUs}, ${chunk.endUs}) us',
            style: const TextStyle(color: _textMuted, fontSize: 12),
          ),
          _pill(target, tone),
        ],
      ),
    );
  }

  Widget _metricTile(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: const TextStyle(color: _textMuted, fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _pill(String label, Color tone) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: tone.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tone,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
