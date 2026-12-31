import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_editor_ui/caption_import_roundtrip_asr_strips_i18n.dart';

enum _AsrDecisionFilter { all, protected, applied }

/// Inline high-contrast dark workbench strip for Caption Batch 13
/// field-level ASR re-run differential merge protection
/// (`studio.captionAsrFieldMergePlan.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, zero `CaptionStore` writes, and zero burn-in switches.
class CaptionAsrFieldMergeStrip extends StatefulWidget {
  const CaptionAsrFieldMergeStrip({
    super.key,
    required this.existingCues,
    required this.asrCandidates,
    this.initialAllowRemoveMissingUnprotected = false,
    this.onPlanComputed,
    this.onSelectCueId,
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('caption_asr_merge_status_badge');
  static const Key errorCardKey = Key('caption_asr_merge_error_card');
  static const Key toggleRemoveMissingKey = Key(
    'caption_asr_toggle_remove_missing_unprotected',
  );
  static const Key copySummaryKey = Key('caption_asr_copy_summary_button');
  static const Key copiedBadgeKey = Key('caption_asr_copied_badge');
  static const Key filterAllKey = Key('caption_asr_filter_all');
  static const Key filterProtectedKey = Key('caption_asr_filter_protected');
  static const Key filterAppliedKey = Key('caption_asr_filter_applied');
  static const Key filterEmptyKey = Key('caption_asr_filter_empty');
  static const Key technicalLtrKey = Key('c47-asr-merge-technical-ltr');

  static const List<String> permanentHonestyLocks = <String>[
    'asrNeverOverwritesManual=true',
    'burnInToMp4OrPreview=false',
    'arbitraryAssLosslessClaimed=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
  ];

  final List<CaptionAsrFieldCueSnapshot> existingCues;
  final List<CaptionAsrCandidateCue> asrCandidates;
  final bool initialAllowRemoveMissingUnprotected;
  final ValueChanged<CaptionAsrFieldMergePlan>? onPlanComputed;
  final ValueChanged<String>? onSelectCueId;
  final ValueChanged<String>? onSummaryCopied;

  /// Deterministic plain-text summary of [plan] for inline clipboard copy.
  static String buildDeterministicSummaryText(CaptionAsrFieldMergePlan plan) {
    final buf = StringBuffer()
      ..writeln('schema: studio.captionAsrFieldMergePlan.v1')
      ..writeln('ready: ${plan.ready}')
      ..writeln('decisions: ${plan.decisions.length}')
      ..writeln('protectedManualFieldCount: ${plan.protectedManualFieldCount}')
      ..writeln('appliedAsrFieldCount: ${plan.appliedAsrFieldCount}')
      ..writeln('blockedOverrideCount: ${plan.blockedOverrideCount}')
      ..writeln('overlapConflictPairs: ${plan.overlapConflictPairs.length}')
      ..writeln(
        'blockedManualDeleteCueIds: ${plan.blockedManualDeleteCueIds.isEmpty ? "none" : plan.blockedManualDeleteCueIds.join(",")}',
      )
      ..writeln(
        'blockingIssues: ${plan.blockingIssues.isEmpty ? "none" : plan.blockingIssues.join(" | ")}',
      )
      ..writeln('asrNeverOverwritesManual: ${plan.asrNeverOverwritesManual}')
      ..writeln('neverBurnsInCaptions: ${plan.neverBurnsInCaptions}')
      ..writeln(
        'arbitraryAssLosslessClaimed: ${plan.arbitraryAssLosslessClaimed}',
      )
      ..writeln('verifiedOnLinuxOnly: ${plan.verifiedOnLinuxOnly}')
      ..write('honestyLocks: ${permanentHonestyLocks.join(", ")}');
    return buf.toString();
  }

  @override
  State<CaptionAsrFieldMergeStrip> createState() =>
      _CaptionAsrFieldMergeStripState();
}

class _CaptionAsrFieldMergeStripState extends State<CaptionAsrFieldMergeStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CaptionImportRoundtripAsrStripsStrings get _t =>
      CaptionImportRoundtripAsrStripsStrings.of(context);
  Color get _surfaceColor => Color(_palette.canvas);
  Color get _cardColor => Color(_palette.surface);
  Color get _raisedColor => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _accentColor => Color(_palette.accent);
  Color get _onAccentColor => Color(_palette.onAccent);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlock => Color(_palette.statusError);
  static const double _minTouch = EditingBayTokens.minTouch;

  late bool _allowRemoveMissingUnprotected;
  CaptionAsrFieldMergePlan? _plan;
  String? _validationError;
  _AsrDecisionFilter _filter = _AsrDecisionFilter.all;
  String? _selectedCueId;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _allowRemoveMissingUnprotected =
        widget.initialAllowRemoveMissingUnprotected;
    _recompute();
  }

  @override
  void didUpdateWidget(covariant CaptionAsrFieldMergeStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.existingCues != widget.existingCues ||
        oldWidget.asrCandidates != widget.asrCandidates ||
        oldWidget.initialAllowRemoveMissingUnprotected !=
            widget.initialAllowRemoveMissingUnprotected) {
      if (oldWidget.initialAllowRemoveMissingUnprotected !=
          widget.initialAllowRemoveMissingUnprotected) {
        _allowRemoveMissingUnprotected =
            widget.initialAllowRemoveMissingUnprotected;
      }
      _copiedSummary = false;
      _recompute();
    }
  }

  void _recompute() {
    try {
      final computed = planCaptionAsrFieldMerge(
        existingCues: widget.existingCues,
        asrCandidates: widget.asrCandidates,
        allowRemoveMissingUnprotected: _allowRemoveMissingUnprotected,
      );
      _plan = computed;
      _validationError = null;
      widget.onPlanComputed?.call(computed);
    } on ArgumentError catch (err) {
      _plan = null;
      _validationError = err.toString();
    }
  }

  void _toggleRemoveMissingUnprotected() {
    setState(() {
      _allowRemoveMissingUnprotected = !_allowRemoveMissingUnprotected;
      _copiedSummary = false;
      _recompute();
    });
  }

  void _setFilter(_AsrDecisionFilter next) {
    setState(() {
      _filter = next;
      _copiedSummary = false;
    });
  }

  void _selectDecision(String cueId) {
    setState(() {
      _selectedCueId = cueId;
      _copiedSummary = false;
    });
    widget.onSelectCueId?.call(cueId);
  }

  Future<void> _copySummary(CaptionAsrFieldMergePlan plan) async {
    final text = CaptionAsrFieldMergeStrip.buildDeterministicSummaryText(plan);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedSummary = true);
    widget.onSummaryCopied?.call(text);
  }

  bool _isProtectedDecision(CaptionAsrCueMergeDecision d) =>
      d.preservedManualFields.isNotEmpty ||
      d.blockedAsrOverrideFields.isNotEmpty;

  bool _isAppliedOnlyDecision(CaptionAsrCueMergeDecision d) =>
      d.appliedAsrFields.isNotEmpty && d.blockedAsrOverrideFields.isEmpty;

  ButtonStyle _chipButtonStyle({required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(_minTouch, _minTouch),
      tapTargetSize: MaterialTapTargetSize.padded,
      backgroundColor: active ? _accentColor : _raisedColor,
      foregroundColor: active ? _onAccentColor : _textPrimary,
      side: BorderSide(color: active ? _accentColor : _borderColor),
    );
  }

  (String, Color) _resolveStatusBadge(CaptionAsrFieldMergePlan? plan) {
    if (_validationError != null || plan == null) {
      return (_t.asrStatusValidationFailed, _accentBlock);
    }
    if (!plan.ready) {
      return (_t.asrStatusBlocked, _accentBlock);
    }
    if (plan.blockedOverrideCount > 0 ||
        plan.blockedManualDeleteCueIds.isNotEmpty) {
      return (_t.asrStatusReadyProtectedBlocked, _accentWarn);
    }
    if (plan.decisions.isNotEmpty) {
      return (_t.asrStatusReadyProtected, _accentReady);
    }
    return (_t.asrStatusReadyEmpty, _textSecondary);
  }

  Widget _buildStatusBadge(String label, Color color) {
    return Semantics(
      key: CaptionAsrFieldMergeStrip.statusBadgeKey,
      liveRegion: true,
      child: Container(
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

  @override
  Widget build(BuildContext context) {
    final (badgeLabel, badgeColor) = _resolveStatusBadge(_plan);

    if (_validationError != null || _plan == null) {
      return Semantics(
        key: CaptionAsrFieldMergeStrip.errorCardKey,
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(10),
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
                    _t.asrErrorTitle,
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
                _validationError ?? _t.asrUnknownValidationError,
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    final plan = _plan!;
    final protectedCount = plan.decisions.where(_isProtectedDecision).length;
    final appliedCount = plan.decisions.where(_isAppliedOnlyDecision).length;
    final visibleDecisions = switch (_filter) {
      _AsrDecisionFilter.all => plan.decisions,
      _AsrDecisionFilter.protected =>
        plan.decisions.where(_isProtectedDecision).toList(growable: false),
      _AsrDecisionFilter.applied =>
        plan.decisions.where(_isAppliedOnlyDecision).toList(growable: false),
    };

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
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _t.asrTitle,
                style: TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              _buildStatusBadge(badgeLabel, badgeColor),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metricPill(
                _t.asrMetricProtected(plan.protectedManualFieldCount),
                _accentReady,
              ),
              _metricPill(
                _t.asrMetricApplied(plan.appliedAsrFieldCount),
                _textPrimary,
              ),
              _metricPill(_t.asrMetricBlockedOverride(plan.blockedOverrideCount), _accentWarn),
              _metricPill(
                _t.asrMetricOverlapPairs(plan.overlapConflictPairs.length),
                plan.overlapConflictPairs.isEmpty
                    ? _textSecondary
                    : _accentBlock,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 4 non-dismissible honesty invariants locked to plan getters.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _honestyChip(_t.asrHonestyNeverOverwrite(plan.asrNeverOverwritesManual)),
              _honestyChip(_t.asrHonestyNeverBurnIn(plan.neverBurnsInCaptions)),
              _honestyChip(
                _t.asrHonestyAssLossless(plan.arbitraryAssLosslessClaimed),
              ),
              Directionality(key: CaptionAsrFieldMergeStrip.technicalLtrKey, textDirection: TextDirection.ltr, child: _honestyChip(_t.asrHonestyLinuxOnly(plan.verifiedOnLinuxOnly))),
            ],
          ),
          const SizedBox(height: 10),
          // Inline >=48x48dp policy toggle + deterministic summary copy.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MergeSemantics(
                key: CaptionAsrFieldMergeStrip.toggleRemoveMissingKey,
                child: Semantics(
                  button: true,
                  selected: _allowRemoveMissingUnprotected,
                  enabled: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: _minTouch,
                      minHeight: _minTouch,
                    ),
                    child: InkWell(
                      onTap: _toggleRemoveMissingUnprotected,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _cardColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _allowRemoveMissingUnprotected
                                ? _accentWarn
                                : _borderColor,
                          ),
                        ),
                        child: Text(
                          _allowRemoveMissingUnprotected
                              ? _t.asrPolicyAllowRemove
                              : _t.asrPolicyKeepMissing,
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              MergeSemantics(
                key: CaptionAsrFieldMergeStrip.copySummaryKey,
                child: Semantics(
                  button: true,
                  selected: _copiedSummary,
                  enabled: true,
                  child: OutlinedButton(
                    style: _chipButtonStyle(active: _copiedSummary),
                    onPressed: () => _copySummary(plan),
                    child: Text(_t.asrCopyBtn),
                  ),
                ),
              ),
              if (_copiedSummary)
                Semantics(
                  key: CaptionAsrFieldMergeStrip.copiedBadgeKey,
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _accentReady.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _accentReady),
                    ),
                    child: Text(
                      _t.asrCopiedBadge,
                      style: TextStyle(
                        color: _accentReady,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Decision filter chips (>=48x48dp, CapCut diff-review workflow).
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MergeSemantics(
                key: CaptionAsrFieldMergeStrip.filterAllKey,
                child: Semantics(
                  button: true,
                  selected: _filter == _AsrDecisionFilter.all,
                  enabled: true,
                  child: OutlinedButton(
                    style: _chipButtonStyle(
                      active: _filter == _AsrDecisionFilter.all,
                    ),
                    onPressed: () => _setFilter(_AsrDecisionFilter.all),
                    child: Text(_t.filterAllCount(plan.decisions.length)),
                  ),
                ),
              ),
              MergeSemantics(
                key: CaptionAsrFieldMergeStrip.filterProtectedKey,
                child: Semantics(
                  button: true,
                  selected: _filter == _AsrDecisionFilter.protected,
                  enabled: true,
                  child: OutlinedButton(
                    style: _chipButtonStyle(
                      active: _filter == _AsrDecisionFilter.protected,
                    ),
                    onPressed: () => _setFilter(_AsrDecisionFilter.protected),
                    child: Text(_t.asrFilterProtected(protectedCount)),
                  ),
                ),
              ),
              MergeSemantics(
                key: CaptionAsrFieldMergeStrip.filterAppliedKey,
                child: Semantics(
                  button: true,
                  selected: _filter == _AsrDecisionFilter.applied,
                  enabled: true,
                  child: OutlinedButton(
                    style: _chipButtonStyle(
                      active: _filter == _AsrDecisionFilter.applied,
                    ),
                    onPressed: () => _setFilter(_AsrDecisionFilter.applied),
                    child: Text(_t.asrFilterApplied(appliedCount)),
                  ),
                ),
              ),
            ],
          ),
          if (plan.blockedManualDeleteCueIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _accentWarn),
                ),
                child: Text(
                  _t.asrBlockedDeleteBanner(plan.blockedManualDeleteCueIds.join(', ')),
                  style: TextStyle(color: _accentWarn, fontSize: 12),
                ),
              ),
            ),
          ],
          if (plan.blockingIssues.isNotEmpty) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _accentBlock),
                ),
                child: Text(
                  _t.asrBlockingBanner(plan.blockingIssues.join(' · ')),
                  style: TextStyle(color: _accentBlock, fontSize: 12),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (visibleDecisions.isEmpty)
            Semantics(
              key: CaptionAsrFieldMergeStrip.filterEmptyKey,
              liveRegion: true,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(
                  _t.asrFilterEmpty,
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                ),
              ),
            )
          else
            for (final decision in visibleDecisions)
              _buildDecisionCard(decision),
        ],
      ),
    );
  }

  Widget _buildDecisionCard(CaptionAsrCueMergeDecision decision) {
    final selected = _selectedCueId == decision.cueId;
    final cardKey = Key('caption_asr_decision_${decision.cueId}');
    final cardContent = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: _minTouch,
        minHeight: _minTouch,
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  decision.cueId,
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  decision.action.name,
                  style: TextStyle(color: _textSecondary, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              decision.mergedText,
              style: TextStyle(color: _textPrimary, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              _t.asrDecisionDetail(
                        preserved: decision.preservedManualFields,
                        applied: decision.appliedAsrFields,
                        blocked: decision.blockedAsrOverrideFields,
                      ),
              style: TextStyle(color: _textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );

    final materialCard = Material(
      key: widget.onSelectCueId == null ? cardKey : null,
      color: selected ? _raisedColor : _cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: selected ? _accentColor : _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: widget.onSelectCueId == null
          ? SizedBox(width: double.infinity, child: cardContent)
          : InkWell(
              onTap: () => _selectDecision(decision.cueId),
              child: SizedBox(width: double.infinity, child: cardContent),
            ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: widget.onSelectCueId == null
          ? materialCard
          : MergeSemantics(
              key: cardKey,
              child: Semantics(
                button: true,
                selected: selected,
                enabled: true,
                child: materialCard,
              ),
            ),
    );
  }

  Widget _metricPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _honestyChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(color: _textSecondary, fontSize: 10),
      ),
    );
  }
}
