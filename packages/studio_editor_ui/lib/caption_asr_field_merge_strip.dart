import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';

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
  });

  final List<CaptionAsrFieldCueSnapshot> existingCues;
  final List<CaptionAsrCandidateCue> asrCandidates;
  final bool initialAllowRemoveMissingUnprotected;
  final ValueChanged<CaptionAsrFieldMergePlan>? onPlanComputed;

  @override
  State<CaptionAsrFieldMergeStrip> createState() =>
      _CaptionAsrFieldMergeStripState();
}

class _CaptionAsrFieldMergeStripState extends State<CaptionAsrFieldMergeStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  late bool _allowRemoveMissingUnprotected;
  CaptionAsrFieldMergePlan? _plan;
  String? _validationError;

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
      _recompute();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_validationError != null || _plan == null) {
      return Container(
        key: const Key('caption_asr_merge_error_card'),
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
              '字幕 ASR 字段级手改保护 · 输入校验失败（Fail-Closed）',
              style: TextStyle(
                color: _accentBlock,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _validationError ?? '未知校验错误',
              style: const TextStyle(color: _textSecondary, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final plan = _plan!;
    final badgeColor = plan.ready ? _accentReady : _accentBlock;
    final badgeLabel = plan.ready ? '就绪（手改受保护）' : '存在阻断（未放行）';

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
                  '字幕 ASR 重跑手改保护（studio.captionAsrFieldMergePlan.v1）',
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Container(
                key: const Key('caption_asr_merge_status_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: badgeColor),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metricPill('受保护手改字段：${plan.protectedManualFieldCount}', _accentReady),
              _metricPill('应用 ASR 字段：${plan.appliedAsrFieldCount}', _textPrimary),
              _metricPill('拦截覆盖：${plan.blockedOverrideCount}', _accentWarn),
              _metricPill(
                '重叠冲突对：${plan.overlapConflictPairs.length}',
                plan.overlapConflictPairs.isEmpty ? _textSecondary : _accentBlock,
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
              _honestyChip('不宣称任意 ASS 无损 (${plan.arbitraryAssLosslessClaimed})'),
              _honestyChip('仅云端 Linux 验证 (${plan.verifiedOnLinuxOnly})'),
            ],
          ),
          const SizedBox(height: 10),
          // Inline >=48x48dp policy toggle (never overwrites manual fields).
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: InkWell(
              key: const Key('caption_asr_toggle_remove_missing_unprotected'),
              onTap: _toggleRemoveMissingUnprotected,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
          if (plan.blockedManualDeleteCueIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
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
          ],
          if (plan.blockingIssues.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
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
          ],
          const SizedBox(height: 10),
          for (final decision in plan.decisions)
            Container(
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
                      Text(
                        decision.cueId,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        decision.action.name,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 11,
                        ),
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
        ],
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
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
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
