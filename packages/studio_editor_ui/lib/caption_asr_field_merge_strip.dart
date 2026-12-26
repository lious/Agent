import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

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
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _raisedColor = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentColor = Color(EditingBayTokens.accent);
  static const Color _onAccentColor = Color(EditingBayTokens.onAccent);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);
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
      return ('校验失败（Fail-Closed）', _accentBlock);
    }
    if (!plan.ready) {
      return ('存在阻断（未放行）', _accentBlock);
    }
    if (plan.blockedOverrideCount > 0 ||
        plan.blockedManualDeleteCueIds.isNotEmpty) {
      return ('就绪（手改受保护 · 已拦截覆盖）', _accentWarn);
    }
    if (plan.decisions.isNotEmpty) {
      return ('就绪（手改受保护）', _accentReady);
    }
    return ('就绪（空载无字幕）', _textSecondary);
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
                  const Text(
                    '字幕 ASR 字段级手改保护 · 输入校验失败（Fail-Closed）',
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
                _validationError ?? '未知校验错误',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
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
              const Text(
                '字幕 ASR 重跑手改保护（studio.captionAsrFieldMergePlan.v1）',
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
                '受保护手改字段：${plan.protectedManualFieldCount}',
                _accentReady,
              ),
              _metricPill(
                '应用 ASR 字段：${plan.appliedAsrFieldCount}',
                _textPrimary,
              ),
              _metricPill('拦截覆盖：${plan.blockedOverrideCount}', _accentWarn),
              _metricPill(
                '重叠冲突对：${plan.overlapConflictPairs.length}',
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
              _honestyChip('ASR 绝不覆盖手改 (${plan.asrNeverOverwritesManual})'),
              _honestyChip('绝不烧录字幕 (${plan.neverBurnsInCaptions})'),
              _honestyChip(
                '不宣称任意 ASS 无损 (${plan.arbitraryAssLosslessClaimed})',
              ),
              _honestyChip('仅云端 Linux 验证 (${plan.verifiedOnLinuxOnly})'),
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
                              ? '策略：允许移除缺失的未保护 ASR 句（手改句仍严格拦截删除）'
                              : '策略：保留缺失的未保护 ASR 句（点此切换为允许移除）',
                          style: const TextStyle(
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
                    child: const Text('复制合并摘要'),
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
                    child: const Text(
                      '已复制确定性合并摘要',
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
                    child: Text('全部 (${plan.decisions.length})'),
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
                    child: Text('手改保护/拦截 ($protectedCount)'),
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
                    child: Text('仅 ASR 更新 ($appliedCount)'),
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
                  '拦截手改删除：${plan.blockedManualDeleteCueIds.join(', ')}',
                  style: const TextStyle(color: _accentWarn, fontSize: 12),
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
                  '阻断项：${plan.blockingIssues.join(' · ')}',
                  style: const TextStyle(color: _accentBlock, fontSize: 12),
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
                child: const Text(
                  '当前筛选条件下无匹配字幕决策',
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
                  style: const TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  decision.action.name,
                  style: const TextStyle(color: _textSecondary, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              decision.mergedText,
              style: const TextStyle(color: _textPrimary, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              '保留手改: ${decision.preservedManualFields.isEmpty ? "无" : decision.preservedManualFields.join(", ")} · '
              '应用 ASR: ${decision.appliedAsrFields.isEmpty ? "无" : decision.appliedAsrFields.join(", ")} · '
              '拦截覆盖: ${decision.blockedAsrOverrideFields.isEmpty ? "无" : decision.blockedAsrOverrideFields.join(", ")}',
              style: const TextStyle(color: _textSecondary, fontSize: 11),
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
        style: const TextStyle(color: _textSecondary, fontSize: 10),
      ),
    );
  }
}
