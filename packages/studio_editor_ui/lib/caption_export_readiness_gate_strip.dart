import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_fps_quantization_audit.dart';
import 'package:studio_document/caption_overlap_conflict_audit.dart';
import 'package:studio_document/caption_style_subset_audit.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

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
    this.onExportFormat,
  });

  final String label;
  final CaptionStyleSubsetAuditReport styleAudit;
  final CaptionFpsQuantizationAuditReport fpsAudit;
  final CaptionOverlapConflictAuditReport? overlapAudit;
  final bool initialBlockOnOverlapConflicts;
  final ValueChanged<CaptionExportReadinessGateReport>? onReportChanged;
  final ValueChanged<CaptionFormat>? onExportFormat;

  /// Builds a deterministic single-line readiness summary for clipboard copy
  /// and delivery verification without wall-clock timestamps.
  static String buildDeterministicReadinessSummaryText(
    CaptionExportReadinessGateReport report, {
    required bool blockOnOverlapConflicts,
  }) {
    final byFormat = <CaptionFormat, CaptionExportFormatReadiness>{
      for (final item in report.formats) item.format: item,
    };
    const orderedFormats = <CaptionFormat>[
      CaptionFormat.srt,
      CaptionFormat.vtt,
      CaptionFormat.ass,
    ];
    final formatParts = <String>[
      for (final format in orderedFormats)
        if (byFormat[format] case final item?)
          '${format.name}:verdict=${item.verdict.name},'
              'canExport=${item.canExport},'
              'warnings=${item.warnings.length},'
              'blocking=${item.blockingIssues.length}',
    ];
    return 'label=${report.label}; '
        'readinessSha256=${report.readinessSha256}; '
        'blockOnOverlapConflicts=$blockOnOverlapConflicts; '
        'allRequestedFormatsExportable=${report.allRequestedFormatsExportable}; '
        'ready=${report.readyFormats.length}; '
        'warning=${report.warningFormats.length}; '
        'blocked=${report.blockedFormats.length}; '
        'formats=[${formatParts.join(', ')}]; '
        'sidecarOnly=true; '
        'burnedIntoMp4=false; '
        'burnedIntoPreview=false; '
        'arbitraryAssLosslessClaimed=false; '
        'previewExportConsistent=false; '
        'silentOverwriteManualEdits=false';
  }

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
  static const Color _accentColor = Color(EditingBayTokens.accent);
  static const Color _onAccentColor = Color(EditingBayTokens.onAccent);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  late bool _blockOnOverlapConflicts;
  _ReadinessFormatFilter _filter = _ReadinessFormatFilter.all;
  CaptionExportReadinessGateReport? _report;
  String? _validationError;
  bool _copiedSummary = false;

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
      _copiedSummary = false;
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

  Future<void> _copySummary(CaptionExportReadinessGateReport report) async {
    final text =
        CaptionExportReadinessGateStrip.buildDeterministicReadinessSummaryText(
          report,
          blockOnOverlapConflicts: _blockOnOverlapConflicts,
        );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      _copiedSummary = true;
    });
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

  Widget _buildSemanticBadge({
    required Key key,
    required String text,
    required Color color,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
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
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? _accentColor : _cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? _accentColor : _borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: key,
          onTap: () => setState(() {
            _filter = value;
            _copiedSummary = false;
          }),
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Center(
                widthFactor: 1.0,
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? _onAccentColor : _textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormatCard(CaptionExportFormatReadiness item) {
    final (verdictText, verdictColor) = _verdictStyle(item.verdict);
    final exportCallback = widget.onExportFormat;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _formatLabel(item.format),
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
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
          if (exportCallback != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              key: Key('caption_readiness_export_${item.format.name}'),
              onPressed: item.canExport
                  ? () => exportCallback(item.format)
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(
                  EditingBayTokens.minTouch,
                  EditingBayTokens.minTouch,
                ),
                backgroundColor: _accentColor,
                foregroundColor: _onAccentColor,
                disabledBackgroundColor: _surfaceColor,
                disabledForegroundColor: _textSecondary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
              ),
              icon: const Icon(Icons.file_download_outlined, size: 18),
              label: Text('导出 ${_formatLabel(item.format)}'),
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
    final controlRadius = BorderRadius.circular(EditingBayTokens.cardRadius);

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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '外挂字幕导出准入门禁 · ${report?.label ?? widget.label}',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (report != null)
                _buildSemanticBadge(
                  key: const Key('caption_readiness_status_badge'),
                  text: report.allRequestedFormatsExportable
                      ? '全格式可导出'
                      : '存在阻塞格式',
                  color: report.allRequestedFormatsExportable
                      ? _accentReady
                      : _accentBlock,
                ),
              if (report != null && _copiedSummary)
                _buildSemanticBadge(
                  key: const Key('caption_readiness_copied_badge'),
                  text: '已复制门禁摘要',
                  color: _accentReady,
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Material(
                color: _cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: controlRadius,
                  side: const BorderSide(color: _borderColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('caption_readiness_block_overlap_toggle'),
                  onTap: () {
                    setState(() {
                      _blockOnOverlapConflicts = !_blockOnOverlapConflicts;
                      _copiedSummary = false;
                      _recompute();
                    });
                  },
                  borderRadius: controlRadius,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Text(
                        '重叠冲突阻塞导出 (blockOnOverlapConflicts): ${_blockOnOverlapConflicts ? "开启" : "关闭"}',
                        softWrap: true,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (report != null)
                OutlinedButton.icon(
                  key: const Key('caption_readiness_copy_summary'),
                  onPressed: () => _copySummary(report),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    foregroundColor: _textPrimary,
                    side: const BorderSide(color: _borderColor),
                    shape: RoundedRectangleBorder(borderRadius: controlRadius),
                  ),
                  icon: const Icon(Icons.copy_all_outlined, size: 18),
                  label: const Text('复制门禁摘要'),
                ),
            ],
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
                borderRadius: controlRadius,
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
