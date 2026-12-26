import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_workload_checkpoint_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum _CheckpointChunkFilter { all, preserved, resumed }

/// Inline high-contrast dark workbench strip for XD10 Batch 20
/// `ComputeSessionWorkloadCheckpointPlanner`
/// (`studio.computeSessionWorkloadCheckpoint.v1` /
/// `studio.computeSessionWorkloadResumePlan.v1`).
///
/// Strictly read-only, pure Flutter/Dart, Web-safe: zero platform I/O, zero
/// FFI, zero modal popups, and zero direct-RTC controls.
class CrossDeviceWorkloadCheckpointResumeStrip extends StatefulWidget {
  const CrossDeviceWorkloadCheckpointResumeStrip({
    super.key,
    required ComputeWorkloadPartitionPlan this.partitionPlan,
    required ComputeWorkloadAssemblyReport this.assemblyReport,
    required this.availablePeers,
    this.initialLocalRole = ComputeSessionRole.coordinator,
  }) : checkpointJson = null;

  const CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson({
    super.key,
    required Map<String, Object?> this.checkpointJson,
    required this.availablePeers,
    this.initialLocalRole = ComputeSessionRole.coordinator,
  }) : partitionPlan = null,
       assemblyReport = null;

  static const Key statusBadgeKey = Key('xd10_checkpoint_status_badge');
  static const Key copySummaryKey = Key('xd10_checkpoint_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_checkpoint_copied_badge');
  static const Key filterEmptyKey = Key('xd10_checkpoint_filter_empty');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'previewExportConsistent=false',
    'sixPlatformVerified=false',
    'physicalDeviceVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  /// Pure synchronous, zero-clock deterministic summary of checkpoint and
  /// resume plan state for diagnostics and clipboard handoff.
  static String buildDeterministicCheckpointSummary({
    required ComputeSessionWorkloadCheckpoint checkpoint,
    required ComputeSessionWorkloadResumePlan resumePlan,
    required ComputeSessionRole localRole,
  }) {
    final lines = <String>[
      'XD10 Workload Checkpoint & Resume Summary',
      'sessionId=${checkpoint.sessionId}',
      'workloadId=${checkpoint.workloadId}',
      'kind=${checkpoint.kind.name}',
      'localRole=${localRole.name}',
      'preservedCompleted=${resumePlan.preservedCompletedCount}',
      'resumedRemote=${resumePlan.resumedRemoteCount}',
      'resumedLocalFallback=${resumePlan.resumedLocalFallbackCount}',
      'checkpointChunks=completed:${checkpoint.completedChunkCount},pending:${checkpoint.pendingChunkCount},failed:${checkpoint.failedChunkCount}',
      'checkpointSha256=${checkpoint.checkpointSha256}',
      'sourceCheckpointSha256=${resumePlan.sourceCheckpointSha256}',
      'resumePlanSha256=${resumePlan.resumePlanSha256}',
      'honestyLocks=${permanentHonestyLocks.join(",")}',
    ];
    return lines.join('\n');
  }

  final ComputeWorkloadPartitionPlan? partitionPlan;
  final ComputeWorkloadAssemblyReport? assemblyReport;
  final Map<String, Object?>? checkpointJson;
  final List<ComputePeerCapabilityProfile> availablePeers;
  final ComputeSessionRole initialLocalRole;

  @override
  State<CrossDeviceWorkloadCheckpointResumeStrip> createState() =>
      _CrossDeviceWorkloadCheckpointResumeStripState();
}

class _CrossDeviceWorkloadCheckpointResumeStripState
    extends State<CrossDeviceWorkloadCheckpointResumeStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _raisedColor = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentInfo = Color(EditingBayTokens.accent);
  static const Color _onAccent = Color(EditingBayTokens.onAccent);
  static const Color _statusInfo = Color(EditingBayTokens.statusInfo);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);
  static const double _cardRadius = EditingBayTokens.cardRadius;
  static const double _minTouch = EditingBayTokens.minTouch;

  late ComputeSessionRole _localRole;
  _CheckpointChunkFilter _filter = _CheckpointChunkFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _localRole = widget.initialLocalRole;
  }

  @override
  void didUpdateWidget(
    covariant CrossDeviceWorkloadCheckpointResumeStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLocalRole != widget.initialLocalRole) {
      _localRole = widget.initialLocalRole;
    }
    if (oldWidget.partitionPlan != widget.partitionPlan ||
        oldWidget.assemblyReport != widget.assemblyReport ||
        oldWidget.checkpointJson != widget.checkpointJson ||
        oldWidget.availablePeers != widget.availablePeers ||
        oldWidget.initialLocalRole != widget.initialLocalRole) {
      _copiedSummary = false;
    }
  }

  ({
    ComputeSessionWorkloadCheckpoint? checkpoint,
    ComputeSessionWorkloadResumePlan? resumePlan,
    String? errorType,
    String? errorMessage,
  })
  _computeState() {
    try {
      final ComputeSessionWorkloadCheckpoint checkpoint;
      if (widget.checkpointJson != null) {
        checkpoint = ComputeSessionWorkloadCheckpoint.fromJson(
          widget.checkpointJson!,
        );
      } else {
        checkpoint = ComputeSessionWorkloadCheckpointPlanner.capture(
          partitionPlan: widget.partitionPlan!,
          assemblyReport: widget.assemblyReport!,
        );
      }

      final resumePlan = ComputeSessionWorkloadCheckpointPlanner.planResume(
        checkpoint: checkpoint,
        localRole: _localRole,
        availablePeers: widget.availablePeers,
      );

      return (
        checkpoint: checkpoint,
        resumePlan: resumePlan,
        errorType: null,
        errorMessage: null,
      );
    } on FormatException catch (e) {
      return (
        checkpoint: null,
        resumePlan: null,
        errorType: 'FormatException',
        errorMessage: e.message,
      );
    } on ArgumentError catch (e) {
      return (
        checkpoint: null,
        resumePlan: null,
        errorType: 'ArgumentError',
        errorMessage: e.toString(),
      );
    }
  }

  ({String label, Color color}) _resolveStatusBadge({
    required ComputeSessionWorkloadResumePlan? resumePlan,
    required String? errorMessage,
  }) {
    if (errorMessage != null || resumePlan == null) {
      return (label: '状态：校验阻断', color: _accentBlock);
    }
    if (resumePlan.resumedLocalFallbackCount > 0) {
      return (label: '状态：存在本地回落', color: _accentWarn);
    }
    if (resumePlan.resumedRemoteCount > 0) {
      return (label: '状态：远端续跑就绪', color: _statusInfo);
    }
    if (resumePlan.preservedCompletedCount > 0) {
      return (label: '状态：全量保留完成', color: _accentReady);
    }
    return (label: '状态：无待恢复分片', color: _textSecondary);
  }

  void _copyDeterministicSummary(
    ComputeSessionWorkloadCheckpoint checkpoint,
    ComputeSessionWorkloadResumePlan resumePlan,
  ) {
    final summary =
        CrossDeviceWorkloadCheckpointResumeStrip.buildDeterministicCheckpointSummary(
          checkpoint: checkpoint,
          resumePlan: resumePlan,
          localRole: _localRole,
        );
    Clipboard.setData(ClipboardData(text: summary));
    setState(() => _copiedSummary = true);
  }

  @override
  Widget build(BuildContext context) {
    final result = _computeState();
    return Container(
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildHeader(
            result.checkpoint,
            result.resumePlan,
            result.errorMessage,
          ),
          const SizedBox(height: 12),
          if (result.errorMessage != null)
            _buildErrorCard(
              errorType: result.errorType ?? 'Error',
              errorMessage: result.errorMessage!,
            )
          else ...<Widget>[
            _buildMetricsRow(result.checkpoint!, result.resumePlan!),
            const SizedBox(height: 12),
            _buildDigestPanel(result.checkpoint!, result.resumePlan!),
            const SizedBox(height: 12),
            _buildControlsBar(result.checkpoint!, result.resumePlan!),
            const SizedBox(height: 12),
            _buildChunkList(result.checkpoint!, result.resumePlan!),
          ],
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildHeader(
    ComputeSessionWorkloadCheckpoint? checkpoint,
    ComputeSessionWorkloadResumePlan? resumePlan,
    String? errorMessage,
  ) {
    final subtitle = checkpoint != null && resumePlan != null
        ? '会话 ${checkpoint.sessionId} · 工作负载 ${checkpoint.workloadId} · 类型 ${checkpoint.kind.name} · 当前角色：${resumePlan.localRole.name}'
        : '同会话工作负载检查点与断点恢复规划 · 当前角色：${_localRole.name}';
    final status = _resolveStatusBadge(
      resumePlan: resumePlan,
      errorMessage: errorMessage,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            const Icon(
              Icons.restore_page_outlined,
              color: _accentInfo,
              size: 20,
            ),
            const Text(
              'XD10 工作负载检查点与断点恢复条',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            Semantics(
              liveRegion: true,
              label: status.label,
              child: Container(
                key: CrossDeviceWorkloadCheckpointResumeStrip.statusBadgeKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _raisedColor,
                  borderRadius: BorderRadius.circular(_cardRadius),
                  border: Border.all(
                    color: status.color.withValues(alpha: 0.75),
                  ),
                ),
                child: Text(
                  status.label,
                  style: TextStyle(
                    color: status.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(color: _textSecondary, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildErrorCard({
    required String errorType,
    required String errorMessage,
  }) {
    return Container(
      key: const Key('xd10_checkpoint_resume_error_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _accentBlock),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Icon(
                Icons.gpp_bad_outlined,
                color: _accentBlock,
                size: 18,
              ),
              Text(
                '检查点 / 恢复规划已 Fail-Closed 拦截（$errorType）',
                style: const TextStyle(
                  color: _accentBlock,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            errorMessage,
            style: const TextStyle(color: _textPrimary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsRow(
    ComputeSessionWorkloadCheckpoint checkpoint,
    ComputeSessionWorkloadResumePlan resumePlan,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _metricPill(
          label: '保留已完成 ${resumePlan.preservedCompletedCount}',
          accent: _accentReady,
        ),
        _metricPill(
          label: '远端重派 ${resumePlan.resumedRemoteCount}',
          accent: _accentInfo,
        ),
        _metricPill(
          label: '本地回退重派 ${resumePlan.resumedLocalFallbackCount}',
          accent: _accentWarn,
        ),
        _metricPill(
          label:
              '检查点三态：完成 ${checkpoint.completedChunkCount} / 待完成 ${checkpoint.pendingChunkCount} / 失败 ${checkpoint.failedChunkCount}',
          accent: _textSecondary,
        ),
      ],
    );
  }

  Widget _metricPill({required String label, required Color accent}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildDigestPanel(
    ComputeSessionWorkloadCheckpoint checkpoint,
    ComputeSessionWorkloadResumePlan resumePlan,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'checkpointSha256: ${checkpoint.checkpointSha256}',
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            'sourceCheckpointSha256: ${resumePlan.sourceCheckpointSha256}',
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            'resumePlanSha256: ${resumePlan.resumePlanSha256}',
            style: const TextStyle(color: _textPrimary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsBar(
    ComputeSessionWorkloadCheckpoint checkpoint,
    ComputeSessionWorkloadResumePlan resumePlan,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        _actionChip(
          chipKey: const Key('xd10_checkpoint_role_coordinator'),
          label: 'coordinator',
          selected: _localRole == ComputeSessionRole.coordinator,
          accent: _accentInfo,
          onTap: () => setState(() {
            _localRole = ComputeSessionRole.coordinator;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: const Key('xd10_checkpoint_role_standalone'),
          label: 'standalone',
          selected: _localRole == ComputeSessionRole.standalone,
          accent: _accentWarn,
          onTap: () => setState(() {
            _localRole = ComputeSessionRole.standalone;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: const Key('xd10_checkpoint_filter_all'),
          label: '全部',
          selected: _filter == _CheckpointChunkFilter.all,
          accent: _accentInfo,
          onTap: () => setState(() {
            _filter = _CheckpointChunkFilter.all;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: const Key('xd10_checkpoint_filter_preserved'),
          label: '保留已完成',
          selected: _filter == _CheckpointChunkFilter.preserved,
          accent: _accentReady,
          onTap: () => setState(() {
            _filter = _CheckpointChunkFilter.preserved;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: const Key('xd10_checkpoint_filter_resumed'),
          label: '重派未完成',
          selected: _filter == _CheckpointChunkFilter.resumed,
          accent: _accentWarn,
          onTap: () => setState(() {
            _filter = _CheckpointChunkFilter.resumed;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey,
          label: '复制检查点摘要',
          selected: _copiedSummary,
          accent: _statusInfo,
          onTap: () => _copyDeterministicSummary(checkpoint, resumePlan),
        ),
        if (_copiedSummary)
          Semantics(
            liveRegion: true,
            label: '已复制确定性检查点摘要',
            child: Container(
              key: CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _raisedColor,
                borderRadius: BorderRadius.circular(_cardRadius),
                border: Border.all(color: _accentReady),
              ),
              child: const Text(
                '已复制检查点摘要',
                style: TextStyle(
                  color: _accentReady,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _actionChip({
    required Key chipKey,
    required String label,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          key: chipKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(_cardRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: _minTouch,
              minHeight: _minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? accent : _raisedColor,
                borderRadius: BorderRadius.circular(_cardRadius),
                border: Border.all(
                  color: selected ? accent : _borderColor,
                  width: selected ? 1.5 : 1.0,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _onAccent : _textPrimary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChunkList(
    ComputeSessionWorkloadCheckpoint checkpoint,
    ComputeSessionWorkloadResumePlan resumePlan,
  ) {
    final preservedSet = resumePlan.preservedCompletedChunkIndices.toSet();
    final preservedRecords = checkpoint.chunks
        .where((c) => preservedSet.contains(c.chunkIndex))
        .toList(growable: false);

    final showPreserved =
        _filter == _CheckpointChunkFilter.all ||
        _filter == _CheckpointChunkFilter.preserved;
    final showResumed =
        _filter == _CheckpointChunkFilter.all ||
        _filter == _CheckpointChunkFilter.resumed;

    final cards = <Widget>[
      if (showPreserved)
        for (final chunk in preservedRecords) _buildPreservedCard(chunk),
      if (showResumed)
        for (final dispatch in resumePlan.resumedDispatches)
          _buildResumedCard(dispatch),
    ];

    if (cards.isEmpty) {
      return Container(
        key: CrossDeviceWorkloadCheckpointResumeStrip.filterEmptyKey,
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _raisedColor,
          borderRadius: BorderRadius.circular(_cardRadius),
          border: Border.all(color: _borderColor),
        ),
        child: const Text(
          '当前筛选条件下无可展示分片。',
          style: TextStyle(color: _textSecondary, fontSize: 12),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < cards.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 8),
          cards[i],
        ],
      ],
    );
  }

  Widget _buildPreservedCard(ComputeCheckpointChunkRecord chunk) {
    return Container(
      key: Key('xd10_checkpoint_preserved_${chunk.chunkIndex}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _accentReady.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                '分片 #${chunk.chunkIndex} · ${chunk.jobId}',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Text(
                '已保留（零重复计算）',
                style: TextStyle(
                  color: _accentReady,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '时间范围 [${chunk.startUs}, ${chunk.endUs}) us · artifactDigest: ${chunk.artifactDigest ?? '-'}',
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildResumedCard(ComputeResumedChunkDispatch dispatch) {
    final isRemote =
        dispatch.decision.executionMode == ComputeExecutionMode.peerOffload;
    final routeColor = isRemote ? _accentReady : _accentWarn;
    final prevColor = dispatch.previousState == ComputeChunkAssemblyState.failed
        ? _accentBlock
        : _accentWarn;
    final routeLabel = isRemote
        ? 'peerOffload (${dispatch.decision.selectedPeerId ?? '-'})'
        : 'localFallback';

    return Container(
      key: Key('xd10_checkpoint_resumed_${dispatch.chunkIndex}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: routeColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                '分片 #${dispatch.chunkIndex} · ${dispatch.jobId}',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '原态 ${dispatch.previousState.name}',
                style: TextStyle(
                  color: prevColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                routeLabel,
                style: TextStyle(
                  color: routeColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isRemote
                ? '时间范围 [${dispatch.startUs}, ${dispatch.endUs}) us · 通道：${dispatch.decision.selectedLane}'
                : '时间范围 [${dispatch.startUs}, ${dispatch.endUs}) us · 回退原因：${dispatch.decision.fallbackReason ?? dispatch.decision.fallbackCode?.name ?? '-'}',
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildHonestyFooter() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        _honestyBadge('直接 RTC 候选不可用（托管网络策略）', _accentBlock),
        _honestyBadge('仅云端 Linux 验证', _accentWarn),
        _honestyBadge('六端真机未验收', _textSecondary),
      ],
    );
  }

  Widget _honestyBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
