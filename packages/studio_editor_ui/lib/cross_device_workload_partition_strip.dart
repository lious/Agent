/// Pure-Flutter inline XD10 same-session cross-device timeline compute workload
/// partition & slot-balanced routing strip.
///
/// Directly imports pure-Dart Web-safe sub-libraries from
/// `package:studio_peer_ui/` without modal popups, without any direct-RTC
/// retry or bypass toggle, and with permanent `directRtcAvailable: false` and
/// `verifiedOnLinuxOnly: true` honesty invariants.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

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
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentSelected = Color(EditingBayTokens.accent);
  static const Color _accentPeer = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  late ComputeWorkloadKind _selectedKind;
  late ComputeSessionRole _selectedRole;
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
      _recompute(notifyPostFrame: false);
    });
  }

  void _selectRole(ComputeSessionRole role) {
    setState(() {
      _selectedRole = role;
      _recompute(notifyPostFrame: false);
    });
  }

  void _replan() {
    setState(() {
      _recompute(notifyPostFrame: false);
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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(),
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

  Widget _buildHeader() {
    return Row(
      children: <Widget>[
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'XD10 同会话跨设备算力分片与槽位路由规划',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'studio.computeWorkloadPartition.v1 · 纯 Dart 无间隙微秒分片与 LGPL 安全路由',
                style: TextStyle(color: _textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: InkWell(
            key: const Key('xd10_partition_replan_button'),
            onTap: _replan,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              alignment: Alignment.center,
              child: const Text(
                '重新规划分片',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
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
        borderRadius: BorderRadius.circular(8),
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
        borderRadius: BorderRadius.circular(8),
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
    final Color bgColor = selected
        ? _accentSelected.withValues(alpha: 0.16)
        : _bgSurface;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: InkWell(
        key: chipKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _accentSelected : _textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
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
        borderRadius: BorderRadius.circular(8),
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
        borderRadius: BorderRadius.circular(8),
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

  Widget _buildChunkList(ComputeWorkloadPartitionPlan plan) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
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
          for (final ComputeWorkloadChunkAssignment chunk in plan.chunks)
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
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Text(
              '#${chunk.chunkIndex}',
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 170,
            child: Text(
              '[${chunk.startUs}, ${chunk.endUs}) us',
              style: const TextStyle(color: _textMuted, fontSize: 12),
            ),
          ),
          Expanded(
            child: _pill(target, tone),
          ),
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
        borderRadius: BorderRadius.circular(6),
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
