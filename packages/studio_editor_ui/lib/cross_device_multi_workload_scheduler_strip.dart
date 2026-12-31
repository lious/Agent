import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_final_4strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';

/// Inline high-contrast dark workbench strip for XD10 Batch 19
/// `ComputeSessionMultiWorkloadScheduler`
/// (`studio.computeSessionMultiWorkloadSchedule.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, zero wall-clock timestamps, and zero direct-RTC toggles.
class CrossDeviceMultiWorkloadSchedulerStrip extends StatefulWidget {
  const CrossDeviceMultiWorkloadSchedulerStrip({
    super.key,
    required this.sessionId,
    required this.initialLocalRole,
    required this.peers,
    required this.workloads,
    this.onScheduleChanged,
  });

  /// Non-dismissible honesty locks carried by both the strip UI and the
  /// deterministic clipboard summary.
  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  /// Pure deterministic schedule summary without any wall-clock timestamp.
  static String buildDeterministicScheduleSummary(
    ComputeSessionMultiWorkloadSchedule schedule,
  ) {
    final sortedPeerIds = schedule.peerSlotUsageByPeerId.keys.toList()..sort();
    final peerUsage = sortedPeerIds.isEmpty
        ? 'none'
        : sortedPeerIds
            .map((id) => '$id=${schedule.peerSlotUsageByPeerId[id]}')
            .join(',');
    final rankedWorkloads = schedule.scheduledWorkloads
        .map(
          (entry) =>
              '#${entry.dispatchRank}:${entry.partitionPlan.workloadId}'
              '(${entry.priority.name},remote=${entry.remoteChunkCount},local=${entry.localFallbackChunkCount})',
        )
        .join(';');
    final lines = <String>[
      'schema=studio.computeSessionMultiWorkloadSchedule.v1',
      'sessionId=${schedule.sessionId}',
      'localRole=${schedule.localRole.name}',
      'workloads=${schedule.totalWorkloadCount}',
      'chunks=${schedule.totalChunkCount}',
      'remoteChunks=${schedule.totalRemoteChunkCount}',
      'localFallbackChunks=${schedule.totalLocalFallbackChunkCount}',
      'peerSlots=$peerUsage',
      'rankedWorkloads=${rankedWorkloads.isEmpty ? 'none' : rankedWorkloads}',
      'scheduleSha256=${schedule.scheduleSha256}',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDeviceFinal4StripsStrings get _strings =>
      CrossDeviceFinal4StripsStrings.of(context);
  Color get _surfaceColor => Color(_palette.canvas);
  Color get _cardColor => Color(_palette.surface);
  Color get _raisedColor => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _accentInfo => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlock => Color(_palette.statusError);

  late ComputeSessionRole _localRole;
  ComputeWorkloadPriority? _priorityFilter;
  bool _copiedSummary = false;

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
    if (oldWidget.sessionId != widget.sessionId ||
        oldWidget.initialLocalRole != widget.initialLocalRole ||
        oldWidget.peers != widget.peers ||
        oldWidget.workloads != widget.workloads) {
      _copiedSummary = false;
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
      _copiedSummary = false;
    });
    final (schedule, error) = _computeSchedule();
    if (error == null && schedule != null) {
      widget.onScheduleChanged?.call(schedule);
    }
  }

  void _selectPriorityFilter(ComputeWorkloadPriority? priority) {
    setState(() {
      _priorityFilter = priority;
      _copiedSummary = false;
    });
  }

  void _copySummary(ComputeSessionMultiWorkloadSchedule schedule) {
    final text = CrossDeviceMultiWorkloadSchedulerStrip
        .buildDeterministicScheduleSummary(schedule);
    Clipboard.setData(ClipboardData(text: text));
    setState(() {
      _copiedSummary = true;
    });
  }

  (String, Color) _resolveScheduleStatus(
    ComputeSessionMultiWorkloadSchedule schedule,
  ) {
    if (schedule.localRole == ComputeSessionRole.standalone) {
      return (_strings.schedStatusLocal, _accentWarn);
    }
    if (schedule.totalRemoteChunkCount > 0 &&
        schedule.totalLocalFallbackChunkCount == 0) {
      return (_strings.schedStatusRemote, _accentReady);
    }
    if (schedule.totalRemoteChunkCount > 0 &&
        schedule.totalLocalFallbackChunkCount > 0) {
      return (_strings.schedStatusHybrid, _accentInfo);
    }
    return (_strings.schedStatusLocal, _accentWarn);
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
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: _accentBlock),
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
                  _strings.schedFailClosedTitle,
                  style: TextStyle(
                    color: _accentBlock,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                _statusBadge(label: _strings.statusBlockedShort, color: _accentBlock),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              error ?? _strings.unknownValidationError,
              style: TextStyle(color: _textSecondary, fontSize: 12),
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
    final (statusLabel, statusColor) = _resolveScheduleStatus(schedule);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _strings.schedTitle,
                style: TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              _statusBadge(label: statusLabel, color: statusColor),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _accentInfo.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(color: _accentInfo),
                ),
                child: Text(
                  '${_strings.schedRolePrefix}${schedule.localRole.name}',
                  style: TextStyle(
                    color: _accentInfo,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
              _actionButton(
                key: const Key('xd10_multi_copy_summary'),
                label: _strings.schedCopySummary,
                onTap: () => _copySummary(schedule),
              ),
              if (_copiedSummary)
                Container(
                  key: const Key('xd10_multi_copied_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _accentReady.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(color: _accentReady),
                  ),
                  child: Text(
                    _strings.schedCopiedSummary,
                    style: TextStyle(
                      color: _accentReady,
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
                '${_strings.schedDirectRtcPrefix}${schedule.directRtcAvailable})',
              ),
              _honestyBadge(
                schedule.verifiedOnLinuxOnly ? _strings.schedLinuxOnly : _strings.schedNonLinuxOnly,
              ),
              _honestyBadge(
                schedule.sixPlatformHardwareVerified ? _strings.schedSixPlatVerified : _strings.schedSixPlatUnverified,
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
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      _strings.sessionLabel,
                      style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                    Directionality(
                      key: const Key('x51_scheduler_technical_ltr'),
                      textDirection: TextDirection.ltr,
                      child: Text(
                        schedule.sessionId,
                        style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                    Text(
                      '· ${_strings.schedCurrentRolePrefix}${schedule.localRole.name}',
                      style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _metricPill(
                      key: const Key('xd10_multi_count_workloads'),
                      label: _strings.schedKpiWorkloads,
                      value: '${schedule.totalWorkloadCount}',
                      color: _accentInfo,
                    ),
                    _metricPill(
                      key: const Key('xd10_multi_count_chunks'),
                      label: _strings.schedKpiChunks,
                      value: '${schedule.totalChunkCount}',
                      color: _textPrimary,
                    ),
                    _metricPill(
                      key: const Key('xd10_multi_count_remote'),
                      label: _strings.schedKpiRemote,
                      value: '${schedule.totalRemoteChunkCount}',
                      color: _accentReady,
                    ),
                    _metricPill(
                      key: const Key('xd10_multi_count_local'),
                      label: _strings.schedKpiLocal,
                      value: '${schedule.totalLocalFallbackChunkCount}',
                      color: _accentWarn,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  sortedPeerIds.isEmpty
                      ? _strings.schedSlotUsageNone
                      : '${_strings.schedSlotUsagePrefix}${sortedPeerIds.map((id) => '$id=${schedule.peerSlotUsageByPeerId[id]}').join(' · ')}',
                  style: TextStyle(color: _textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 8),
                Text(
                  _strings.schedShaLabel,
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
                  style: TextStyle(color: _textPrimary, fontSize: 11),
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
                label: _strings.schedRoleCoordinatorBtn,
                selected: _localRole == ComputeSessionRole.coordinator,
                onTap: () => _selectRole(ComputeSessionRole.coordinator),
              ),
              _touchChip(
                key: const Key('xd10_multi_role_standalone'),
                label: _strings.schedRoleStandaloneBtn,
                selected: _localRole == ComputeSessionRole.standalone,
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
                label: '${_strings.allWord} (${schedule.scheduledWorkloads.length})',
                selected: _priorityFilter == null,
                onTap: () => _selectPriorityFilter(null),
              ),
              ...ComputeWorkloadPriority.values.map((priority) {
                final count = schedule.scheduledWorkloads
                    .where((e) => e.priority == priority)
                    .length;
                return _touchChip(
                  key: Key('xd10_multi_filter_${priority.name}'),
                  label: '${priority.name} ($count)',
                  selected: _priorityFilter == priority,
                  onTap: () => _selectPriorityFilter(priority),
                );
              }),
            ],
          ),
          const SizedBox(height: 10),
          if (filteredWorkloads.isEmpty)
            Container(
              key: const Key('xd10_multi_filter_empty'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                _strings.schedFilterEmpty,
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
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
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
                '#${entry.dispatchRank} · ${entry.partitionPlan.workloadId} · ${entry.partitionPlan.kind.name}',
                style: TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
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
            '${_strings.schedOrderPrefix}${entry.submissionOrder} · ${_strings.schedTotalChunksPrefix}$totalChunks · '
            '${_strings.schedKpiRemote} ${entry.remoteChunkCount} · ${_strings.schedKpiLocal} ${entry.localFallbackChunkCount}',
            style: TextStyle(color: _textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge({required String label, required Color color}) {
    return Container(
      key: const Key('xd10_multi_status_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _honestyBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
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
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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

  Widget _actionButton({
    required Key key,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _raisedColor,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _accentInfo),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _touchChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _accentInfo : _cardColor,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: selected ? _accentInfo : _borderColor,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _onAccent : _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
