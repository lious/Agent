import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_fps_quantization_audit.dart';
import 'package:studio_document/caption_overlap_conflict_audit.dart';
import 'package:studio_document/caption_style_subset_audit.dart';

enum _ReadinessFormatFilter { all, ready, warning, blocked }

/// Inline high-contrast dark workbench strip for Caption Batch 14
/// multi-format sidecar export readiness gate
/// (`studio.captionExportReadinessGate.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, zero `CaptionStore` writes, and zero caption burn-in actions.
class CaptionExportReadinessGateStrip extends StatefulWidget {
  const CaptionExportReadinessGateStrip({
    super.key,
    required this.label,
    required this.styleAudit,
    required this.fpsAudit,
    this.overlapAudit,
    this.initialBlockOnOverlapConflicts = true,
    this.onReportChanged,
  });

  final String label;
  final CaptionStyleSubsetAuditReport styleAudit;
  final CaptionFpsQuantizationAuditReport fpsAudit;
  final CaptionOverlapConflictAuditReport? overlapAudit;
  final bool initialBlockOnOverlapConflicts;
  final ValueChanged<CaptionExportReadinessGateReport>? onReportChanged;

  @override
  State<CaptionExportReadinessGateStrip> createState() =>
      _CaptionExportReadinessGateStripState();
}

class _CaptionExportReadinessGateStripState
    extends State<CaptionExportReadinessGateStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  late bool _blockOnOverlapConflicts;
  _ReadinessFormatFilter _filter = _ReadinessFormatFilter.all;
  CaptionExportReadinessGateReport? _report;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _blockOnOverlapConflicts = widget.initialBlockOnOverlapConflicts;
    _recompute();
  }

  @override
  void didUpdateWidget(covariant CaptionExportReadinessGateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label ||
        oldWidget.styleAudit != widget.styleAudit ||
        oldWidget.fpsAudit != widget.fpsAudit ||
        oldWidget.overlapAudit != widget.overlapAudit ||
        oldWidget.initialBlockOnOverlapConflicts !=
            widget.initialBlockOnOverlapConflicts) {
      _recompute();
    }
  }

  void _recompute() {
    try {
      final computed = evaluateCaptionExportReadinessGate(
        label: widget.label,
        styleAudit: widget.styleAudit,
        fpsAudit: widget.fpsAudit,
        overlapAudit: widget.overlapAudit,
        blockOnOverlapConflicts: _blockOnOverlapConflicts,
      );
      _report = computed;
      _validationError = null;
      widget.onReportChanged?.call(computed);
    } on ArgumentError catch (err) {
      _report = null;
      _validationError = err.toString();
    }
  }

  String _formatLabel(CaptionFormat format) {
    switch (format) {
      case CaptionFormat.srt:
        return 'SRT';
      case CaptionFormat.vtt:
        return 'WebVTT';
      case CaptionFormat.ass:
        return 'ASS';
    }
  }

  (String, Color) _verdictStyle(CaptionExportFormatVerdict verdict) {
    switch (verdict) {
      case CaptionExportFormatVerdict.ready:
        return ('可导出', _accentReady);
      case CaptionExportFormatVerdict.readyWithWarnings:
        return ('含警告可导出', _accentWarn);
      case CaptionExportFormatVerdict.blocked:
        return ('已阻塞', _accentBlock);
    }
  }

  bool _matchesFilter(CaptionExportFormatReadiness item) {
    switch (_filter) {
      case _ReadinessFormatFilter.all:
        return true;
      case _ReadinessFormatFilter.ready:
        return item.verdict == CaptionExportFormatVerdict.ready;
      case _ReadinessFormatFilter.warning:
        return item.verdict == CaptionExportFormatVerdict.readyWithWarnings;
      case _ReadinessFormatFilter.blocked:
        return item.verdict == CaptionExportFormatVerdict.blocked;
    }
  }

  Widget _buildHonestyBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: _textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _ReadinessFormatFilter value,
  }) {
    final selected = _filter == value;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: key,
        onTap: () => setState(() => _filter = value),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? const Color(EditingBayTokens.surfaceRaised) : _cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? const Color(EditingBayTokens.statusInfo) : _borderColor,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? _textPrimary : _textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormatCard(CaptionExportFormatReadiness item) {
    final (verdictText, verdictColor) = _verdictStyle(item.verdict);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _formatLabel(item.format),
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: verdictColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: verdictColor),
                ),
                child: Text(
                  verdictText,
                  style: TextStyle(
                    color: verdictColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                'canExport: ${item.canExport ? "是" : "否"}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                '样式子集: ${item.styleReady ? "通过" : "受阻"}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                '帧率量化: ${item.quantizationReady ? "通过" : "受阻"}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                '重叠冲突: ${item.overlapClean ? "无冲突" : "有冲突"}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
          if (item.warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '警告 (${item.warnings.length}): ${item.warnings.join(" | ")}',
              style: const TextStyle(color: _accentWarn, fontSize: 12),
            ),
          ],
          if (item.blockingIssues.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '阻塞 (${item.blockingIssues.length}): ${item.blockingIssues.join(" | ")}',
              style: const TextStyle(color: _accentBlock, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final filtered = report == null
        ? const <CaptionExportFormatReadiness>[]
        : report.formats.where(_matchesFilter).toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '外挂字幕导出准入门禁 · ${report?.label ?? widget.label}',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (report != null)
                Text(
                  report.allRequestedFormatsExportable ? '全格式可导出' : '存在阻塞格式',
                  style: TextStyle(
                    color: report.allRequestedFormatsExportable
                        ? _accentReady
                        : _accentBlock,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildHonestyBadge('绝不烧录字幕'),
              _buildHonestyBadge('不宣称任意 ASS 无损'),
              _buildHonestyBadge('ASR 绝不覆盖手改'),
              _buildHonestyBadge('仅云端 Linux 验证'),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            key: const Key('caption_readiness_block_overlap_toggle'),
            onTap: () {
              setState(() {
                _blockOnOverlapConflicts = !_blockOnOverlapConflicts;
                _recompute();
              });
            },
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '重叠冲突阻塞导出 (blockOnOverlapConflicts): ${_blockOnOverlapConflicts ? "开启" : "关闭"}',
                      style: const TextStyle(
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
          if (_validationError != null) ...[
            const SizedBox(height: 10),
            Text(
              '校验失败 (fail-closed): $_validationError',
              style: const TextStyle(color: _accentBlock, fontSize: 12),
            ),
          ] else if (report != null) ...[
            const SizedBox(height: 10),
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
                    '就绪 ${report.readyFormats.length} · 含警告 ${report.warningFormats.length} · 已阻塞 ${report.blockedFormats.length}',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'readinessSha256: ${report.readinessSha256}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip(
                  key: const Key('caption_readiness_filter_all'),
                  label: '全部',
                  value: _ReadinessFormatFilter.all,
                ),
                _buildFilterChip(
                  key: const Key('caption_readiness_filter_ready'),
                  label: '可导出',
                  value: _ReadinessFormatFilter.ready,
                ),
                _buildFilterChip(
                  key: const Key('caption_readiness_filter_warning'),
                  label: '含警告',
                  value: _ReadinessFormatFilter.warning,
                ),
                _buildFilterChip(
                  key: const Key('caption_readiness_filter_blocked'),
                  label: '已阻塞',
                  value: _ReadinessFormatFilter.blocked,
                ),
              ],
            ),
            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  '当前筛选条件下无匹配格式',
                  style: TextStyle(color: _textSecondary, fontSize: 13),
                ),
              )
            else
              for (final item in filtered) _buildFormatCard(item),
          ],
        ],
      ),
    );
  }
}
