import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_governance_4strips_i18n.dart';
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
/// popups, zero wall-clock/Timer dependencies, and zero direct-RTC toggles.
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

  static const Key statusBadgeKey = Key('xd10-drain-status-badge');
  static const Key filterEmptyKey = Key('xd10-drain-filter-empty');
  static const Key copySummaryKey = Key('xd10-drain-copy-summary');
  static const Key copiedBadgeKey = Key('xd10-drain-copied-badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'sixPlatformVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  /// Pure static zero-clock deterministic drain summary for audit/clipboard copy.
  static String buildDeterministicDrainSummary(
    ComputeSessionPeerDrainPlan plan,
  ) {
    final sortedDrained = List<String>.from(plan.drainedPeerIds)..sort();
    final sortedEvacs =
        List<ComputePeerDrainEvacuation>.from(plan.evacuatedAssignments)
          ..sort((a, b) => a.chunkIndex.compareTo(b.chunkIndex));
    final lines = <String>[
      'XD10 Peer Drain Summary (studio.computeSessionPeerDrainPlan.v1)',
      'session=${plan.sessionId} workload=${plan.workloadId} kind=${plan.kind.name} role=${plan.localRole.name}',
      'drainedPeers=${sortedDrained.isEmpty ? "none" : sortedDrained.join(",")}',
      'counts: reassigned=${plan.reassignedToHealthyPeerCount} '
          'localFallback=${plan.evacuatedToLocalFallbackCount} '
          'preservedCompleted=${plan.preservedCompletedChunkCount} '
          'unaffectedPending=${plan.unaffectedPendingChunkCount} '
          'skippedFailed=${plan.skippedFailedChunkCount}',
      'planSha256=${plan.planSha256}',
      if (sortedEvacs.isEmpty)
        'evacuations=none'
      else
        for (final e in sortedEvacs)
          'evac[${e.chunkIndex}] job=${e.jobId} from=${e.sourcePeerId} '
              'reason=${e.drainReason.name} '
              'target=${e.decision.executionMode == ComputeExecutionMode.peerOffload ? (e.decision.selectedPeerId ?? "unknown") : "localFallback"}',
      'honestyLocks=${permanentHonestyLocks.join("; ")}',
    ];
    return lines.join('\n');
  }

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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDeviceGovernance4StripsStrings get _strings =>
      CrossDeviceGovernance4StripsStrings.of(context);
  Color get _surfaceColor => Color(_palette.canvas);
  Color get _cardColor => Color(_palette.surface);
  Color get _surfaceRaised => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _accentInfo => Color(_palette.accent);
  Color get _statusInfo => Color(_palette.statusInfo);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlock => Color(_palette.statusError);
  static const double _cardRadius = EditingBayTokens.cardRadius;
  static const double _minTouch = EditingBayTokens.minTouch;

  late Set<String> _explicitDrainPeerIds;
  late bool _evacuateOfflineOrIneligiblePeers;
  _DrainDestinationFilter _destinationFilter = _DrainDestinationFilter.all;
  bool _summaryCopied = false;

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
    var changed = false;
    if (oldWidget.initialExplicitDrainPeerIds !=
        widget.initialExplicitDrainPeerIds) {
      _explicitDrainPeerIds = Set<String>.from(
        widget.initialExplicitDrainPeerIds,
      );
      changed = true;
    }
    if (oldWidget.initialEvacuateOfflineOrIneligiblePeers !=
        widget.initialEvacuateOfflineOrIneligiblePeers) {
      _evacuateOfflineOrIneligiblePeers =
          widget.initialEvacuateOfflineOrIneligiblePeers;
      changed = true;
    }
    if (changed ||
        oldWidget.partitionPlan != widget.partitionPlan ||
        oldWidget.assemblyReport != widget.assemblyReport ||
        oldWidget.availablePeers != widget.availablePeers ||
        oldWidget.localRoleOverride != widget.localRoleOverride) {
      _summaryCopied = false;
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
      _summaryCopied = false;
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
      _summaryCopied = false;
    });
    _notifyIfValid();
  }

  void _selectDestinationFilter(_DrainDestinationFilter next) {
    setState(() {
      _destinationFilter = next;
      _summaryCopied = false;
    });
  }

  Future<void> _copySummary(ComputeSessionPeerDrainPlan plan) async {
    final text = CrossDevicePeerDrainStrip.buildDeterministicDrainSummary(plan);
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      setState(() {
        _summaryCopied = true;
      });
    }
  }

  (String, Color) _resolveStatusBadge(ComputeSessionPeerDrainPlan? plan) {
    if (plan == null) {
      return (_strings.statusBlockedShort, _accentBlock);
    }
    if (plan.evacuatedToLocalFallbackCount > 0) {
      return (_strings.drainStatusFallback, _accentWarn);
    }
    if (plan.reassignedToHealthyPeerCount > 0) {
      return (_strings.drainStatusAllReassigned, _accentInfo);
    }
    if (plan.drainedPeerIds.isNotEmpty) {
      return (_strings.drainStatusReady, _statusInfo);
    }
    return (_strings.drainStatusAllStable, _accentReady);
  }

  Widget _buildStatusBadge(String label, Color color) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: CrossDevicePeerDrainStrip.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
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
      ),
    );
  }

  String _formatUs(int us) {
    final seconds = us / 1000000.0;
    return '${seconds.toStringAsFixed(2)}s';
  }

  String _drainReasonLabel(ComputePeerDrainReason reason) {
    switch (reason) {
      case ComputePeerDrainReason.explicitDrain:
        return _strings.drainReasonExplicit;
      case ComputePeerDrainReason.peerOffline:
        return _strings.drainReasonOffline;
      case ComputePeerDrainReason.peerNotAcceptingJobs:
        return _strings.drainReasonNotAccepting;
      case ComputePeerDrainReason.peerGplBlocked:
        return _strings.drainReasonGplBlocked;
      case ComputePeerDrainReason.peerMissingFromSnapshot:
        return _strings.drainReasonMissingSnapshot;
    }
  }

  @override
  Widget build(BuildContext context) {
    final (plan, error) = _computePlan();
    if (error != null || plan == null) {
      final (badgeLabel, badgeColor) = _resolveStatusBadge(null);
      return Container(
        key: const Key('xd10_drain_error_card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(_cardRadius),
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
                  _strings.drainFailClosedTitle,
                  style: TextStyle(
                    color: _accentBlock,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                _buildStatusBadge(badgeLabel, badgeColor),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              error ?? _strings.drainUnknownError,
              style: TextStyle(color: _textSecondary, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final (badgeLabel, badgeColor) = _resolveStatusBadge(plan);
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
        borderRadius: BorderRadius.circular(_cardRadius),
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
                _strings.drainTitle,
                style: TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              _buildStatusBadge(badgeLabel, badgeColor),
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
                      ? _strings.drainNoEvacNeeded
                      : '${_strings.drainPendingEvacPrefix} (${plan.evacuatedAssignments.length})',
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
          // 3 non-dismissible honesty badges (preserved verbatim).
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _honestyBadge(
                '${_strings.drainHonestyDirectRtcPrefix}${plan.directRtcAvailable})',
              ),
              _honestyBadge(
                plan.verifiedOnLinuxOnly ? _strings.drainHonestyLinuxOnly : _strings.drainHonestyNonLinuxOnly,
              ),
              _honestyBadge(
                plan.sixPlatformHardwareVerified ? _strings.drainHonestySixPlatformVerified : _strings.drainHonestySixPlatformUnverified,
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
              borderRadius: BorderRadius.circular(_cardRadius),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  key: const Key('x50_drain_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${_strings.sessionLabel} ${plan.sessionId} · ${_strings.drainJobLabel} ${plan.workloadId} · '
                    '${_strings.drainKindLabel} ${plan.kind.name} · ${_strings.drainRoleLabel} ${plan.localRole.name}',
                    style: TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_strings.drainDrainedPeersPrefix}${plan.drainedPeerIds.isEmpty ? _strings.noneWord : plan.drainedPeerIds.join(', ')}',
                  style: TextStyle(color: _textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _metricPill(
                      key: const Key('xd10_drain_count_reassigned'),
                      label: _strings.drainKpiReassigned,
                      value: '${plan.reassignedToHealthyPeerCount}',
                      color: _accentReady,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_local_fallback'),
                      label: _strings.drainKpiLocalFallback,
                      value: '${plan.evacuatedToLocalFallbackCount}',
                      color: _accentWarn,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_preserved_completed'),
                      label: _strings.drainKpiPreservedCompleted,
                      value: '${plan.preservedCompletedChunkCount}',
                      color: _accentInfo,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_unaffected_pending'),
                      label: _strings.drainKpiPreservedInflight,
                      value: '${plan.unaffectedPendingChunkCount}',
                      color: _textSecondary,
                    ),
                    _metricPill(
                      key: const Key('xd10_drain_count_skipped_failed'),
                      label: _strings.drainKpiSkippedFailed,
                      value: '${plan.skippedFailedChunkCount}',
                      color: _accentBlock,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _strings.drainPlanShaLabel,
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
                  style: TextStyle(color: _textPrimary, fontSize: 11),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _actionButton(
                      key: CrossDevicePeerDrainStrip.copySummaryKey,
                      label: _strings.drainCopySummary,
                      onTap: () => _copySummary(plan),
                    ),
                    if (_summaryCopied)
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          key: CrossDevicePeerDrainStrip.copiedBadgeKey,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _accentReady.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(_cardRadius),
                            border: Border.all(color: _accentReady),
                          ),
                          child: Text(
                            _strings.drainCopiedSummary,
                            style: TextStyle(
                              color: _accentReady,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                  ],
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
                    ? _strings.drainAutoEvacOn
                    : _strings.drainAutoEvacOff,
                selected: _evacuateOfflineOrIneligiblePeers,
                accentColor: _accentInfo,
                onTap: _toggleAutoEvacuate,
              ),
              ...widget.availablePeers.map((peer) {
                final selected = _explicitDrainPeerIds.contains(peer.peerId);
                return _touchChip(
                  key: Key('xd10_drain_peer_chip_${peer.peerId}'),
                  label: selected
                      ? '${_strings.drainPeerButtonPrefix}${peer.peerId}${_strings.drainPeerSelectedSuffix}'
                      : '${_strings.drainPeerButtonPrefix}${peer.peerId}',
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
                label: '${_strings.allLabel} (${plan.evacuatedAssignments.length})',
                selected: _destinationFilter == _DrainDestinationFilter.all,
                accentColor: _accentInfo,
                onTap: () =>
                    _selectDestinationFilter(_DrainDestinationFilter.all),
              ),
              _touchChip(
                key: const Key('xd10_drain_filter_reassigned'),
                label: '${_strings.drainKpiReassigned} (${plan.reassignedToHealthyPeerCount})',
                selected: _destinationFilter ==
                    _DrainDestinationFilter.reassignedToPeer,
                accentColor: _accentReady,
                onTap: () => _selectDestinationFilter(
                  _DrainDestinationFilter.reassignedToPeer,
                ),
              ),
              _touchChip(
                key: const Key('xd10_drain_filter_local_fallback'),
                label: '${_strings.drainFilterLocalFallback} (${plan.evacuatedToLocalFallbackCount})',
                selected:
                    _destinationFilter == _DrainDestinationFilter.localFallback,
                accentColor: _accentWarn,
                onTap: () => _selectDestinationFilter(
                  _DrainDestinationFilter.localFallback,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (filteredEvacuations.isEmpty)
            Container(
              key: CrossDevicePeerDrainStrip.filterEmptyKey,
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _surfaceRaised,
                borderRadius: BorderRadius.circular(_cardRadius),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                _strings.drainFilterEmpty,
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
        ? '${_strings.drainTargetPeerPrefix}${evac.decision.selectedPeerId ?? _strings.unknownWord}'
        : '${_strings.drainTargetLocalPrefix}${evac.decision.fallbackCode?.name ?? 'localFallback'})';
    final badgeColor = isPeerOffload ? _accentReady : _accentWarn;

    return Container(
      key: Key('xd10_drain_evac_card_${evac.chunkIndex}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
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
                '${_strings.drainChunkPrefix}${evac.chunkIndex} · ${evac.jobId}',
                style: TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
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
            '${_strings.drainTimeRangePrefix}${_formatUs(evac.startUs)} – ${_formatUs(evac.endUs)} '
            '${_strings.drainDurationPrefix}${_formatUs(evac.durationUs)}${_strings.drainDurationSuffix}',
            style: TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            '${_strings.drainSourcePeerPrefix}${evac.sourcePeerId} · ${_strings.drainReasonPrefix}${_drainReasonLabel(evac.drainReason)}',
            style: TextStyle(color: _textSecondary, fontSize: 11),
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
        borderRadius: BorderRadius.circular(_cardRadius),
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
        borderRadius: BorderRadius.circular(_cardRadius),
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
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: key,
            onTap: onTap,
            borderRadius: BorderRadius.circular(_cardRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: _minTouch,
                minHeight: _minTouch,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _surfaceRaised,
                  borderRadius: BorderRadius.circular(_cardRadius),
                  border: Border.all(color: _accentInfo),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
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
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: key,
            onTap: onTap,
            borderRadius: BorderRadius.circular(_cardRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: _minTouch,
                minHeight: _minTouch,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: selected ? accentColor : _surfaceRaised,
                  borderRadius: BorderRadius.circular(_cardRadius),
                  border: Border.all(
                    color: selected ? accentColor : _borderColor,
                  ),
                ),
                child: Text(
                  label,
                  softWrap: true,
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
      ),
    );
  }
}
