import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_execution_4strips_i18n.dart';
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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDeviceExecution4StripsStrings get _strings =>
      CrossDeviceExecution4StripsStrings.of(context);
  Color get _surfaceColor => Color(_palette.canvas);
  Color get _cardColor => Color(_palette.surface);
  Color get _raisedColor => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _accentInfo => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _statusInfo => Color(_palette.statusInfo);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlock => Color(_palette.statusError);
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
      return (label: _strings.checkpointStatusBlocked, color: _accentBlock);
    }
    if (resumePlan.resumedLocalFallbackCount > 0) {
      return (label: _strings.checkpointStatusFallback, color: _accentWarn);
    }
    if (resumePlan.resumedRemoteCount > 0) {
      return (label: _strings.checkpointStatusRemoteReady, color: _statusInfo);
    }
    if (resumePlan.preservedCompletedCount > 0) {
      return (label: _strings.checkpointStatusPreservedAll, color: _accentReady);
    }
    return (label: _strings.checkpointStatusEmpty, color: _textSecondary);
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
        ? '${_strings.checkpointSessionLabel} ${checkpoint.sessionId} · ${_strings.checkpointWorkloadLabel} ${checkpoint.workloadId} · ${_strings.checkpointKindLabel} ${checkpoint.kind.name} · ${_strings.checkpointCurrentRolePrefix}${resumePlan.localRole.name}'
        : '${_strings.checkpointSubtitleFallbackPrefix}${_localRole.name}';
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
            Icon(
              Icons.restore_page_outlined,
              color: _accentInfo,
              size: 20,
            ),
            Text(
              _strings.checkpointTitle,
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
        Directionality(
          key: const Key('x49_checkpoint_technical_ltr'),
          textDirection: TextDirection.ltr,
          child: Text(
            subtitle,
            style: TextStyle(color: _textSecondary, fontSize: 12),
          ),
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
              Icon(
                Icons.gpp_bad_outlined,
                color: _accentBlock,
                size: 18,
              ),
              Text(
                '${_strings.checkpointFailClosedPrefix}$errorType${_strings.checkpointFailClosedSuffix}',
                style: TextStyle(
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
            style: TextStyle(color: _textPrimary, fontSize: 12),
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
          label: '${_strings.checkpointPreservedChipPrefix}${resumePlan.preservedCompletedCount}',
          accent: _accentReady,
        ),
        _metricPill(
          label: '${_strings.checkpointResumedRemoteChipPrefix}${resumePlan.resumedRemoteCount}',
          accent: _accentInfo,
        ),
        _metricPill(
          label: '${_strings.checkpointResumedLocalChipPrefix}${resumePlan.resumedLocalFallbackCount}',
          accent: _accentWarn,
        ),
        _metricPill(
          label:
              _strings.formatCheckpointTriState(
            completed: checkpoint.completedChunkCount,
            pending: checkpoint.pendingChunkCount,
            failed: checkpoint.failedChunkCount,
          ),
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
            style: TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            'sourceCheckpointSha256: ${resumePlan.sourceCheckpointSha256}',
            style: TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            'resumePlanSha256: ${resumePlan.resumePlanSha256}',
            style: TextStyle(color: _textPrimary, fontSize: 11),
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
          label: _strings.checkpointFilterAll,
          selected: _filter == _CheckpointChunkFilter.all,
          accent: _accentInfo,
          onTap: () => setState(() {
            _filter = _CheckpointChunkFilter.all;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: const Key('xd10_checkpoint_filter_preserved'),
          label: _strings.checkpointFilterPreserved,
          selected: _filter == _CheckpointChunkFilter.preserved,
          accent: _accentReady,
          onTap: () => setState(() {
            _filter = _CheckpointChunkFilter.preserved;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: const Key('xd10_checkpoint_filter_resumed'),
          label: _strings.checkpointFilterResumed,
          selected: _filter == _CheckpointChunkFilter.resumed,
          accent: _accentWarn,
          onTap: () => setState(() {
            _filter = _CheckpointChunkFilter.resumed;
            _copiedSummary = false;
          }),
        ),
        _actionChip(
          chipKey: CrossDeviceWorkloadCheckpointResumeStrip.copySummaryKey,
          label: _strings.checkpointCopySummary,
          selected: _copiedSummary,
          accent: _statusInfo,
          onTap: () => _copyDeterministicSummary(checkpoint, resumePlan),
        ),
        if (_copiedSummary)
          Semantics(
            liveRegion: true,
            label: _strings.checkpointCopiedSemantics,
            child: Container(
              key: CrossDeviceWorkloadCheckpointResumeStrip.copiedBadgeKey,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _raisedColor,
                borderRadius: BorderRadius.circular(_cardRadius),
                border: Border.all(color: _accentReady),
              ),
              child: Text(
                _strings.checkpointCopiedSummary,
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
        child: Text(
          _strings.checkpointFilterEmpty,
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
                '${_strings.checkpointChunkPrefix}${chunk.chunkIndex} · ${chunk.jobId}',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                _strings.checkpointPreservedBadge,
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
            '${_strings.checkpointTimeRangePrefix}[${chunk.startUs}, ${chunk.endUs}) us · artifactDigest: ${chunk.artifactDigest ?? '-'}',
            style: TextStyle(color: _textSecondary, fontSize: 11),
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
                '${_strings.checkpointChunkPrefix}${dispatch.chunkIndex} · ${dispatch.jobId}',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${_strings.checkpointPrevStatePrefix}${dispatch.previousState.name}',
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
                ? '${_strings.checkpointTimeRangePrefix}[${dispatch.startUs}, ${dispatch.endUs}) us · ${_strings.checkpointLanePrefix}${dispatch.decision.selectedLane}'
                : '${_strings.checkpointTimeRangePrefix}[${dispatch.startUs}, ${dispatch.endUs}) us · ${_strings.checkpointFallbackReasonPrefix}${dispatch.decision.fallbackReason ?? dispatch.decision.fallbackCode?.name ?? '-'}',
            style: TextStyle(color: _textSecondary, fontSize: 11),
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
        _honestyBadge(_strings.checkpointHonestyDirectRtc, _accentBlock),
        _honestyBadge(_strings.checkpointHonestyLinuxOnly, _accentWarn),
        _honestyBadge(_strings.checkpointHonestyUnverifiedDevices, _textSecondary),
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
