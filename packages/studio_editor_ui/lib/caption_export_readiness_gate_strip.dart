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
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('caption_readiness_status_badge');
  static const Key copiedBadgeKey = Key('caption_readiness_copied_badge');
  static const Key blockOverlapToggleKey = Key(
    'caption_readiness_block_overlap_toggle',
  );
  static const Key copySummaryKey = Key('caption_readiness_copy_summary');
  static const Key filterAllKey = Key('caption_readiness_filter_all');
  static const Key filterReadyKey = Key('caption_readiness_filter_ready');
  static const Key filterWarningKey = Key('caption_readiness_filter_warning');
  static const Key filterBlockedKey = Key('caption_readiness_filter_blocked');
  static const Key validationErrorKey = Key(
    'caption_readiness_validation_error',
  );
  static const Key filterEmptyKey = Key('caption_readiness_filter_empty');

  static const List<String> permanentHonestyLocks = <String>[
    'asrNeverOverwritesManual=true',
    'burnInToMp4OrPreview=false',
    'arbitraryAssLosslessClaimed=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
  ];

  final String label;
  final CaptionStyleSubsetAuditReport styleAudit;
  final CaptionFpsQuantizationAuditReport fpsAudit;
  final CaptionOverlapConflictAuditReport? overlapAudit;
  final bool initialBlockOnOverlapConflicts;
  final ValueChanged<CaptionExportReadinessGateReport>? onReportChanged;
  final ValueChanged<CaptionFormat>? onExportFormat;
  final ValueChanged<String>? onSummaryCopied;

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
        'silentOverwriteManualEdits=false; '
        'honestyLocks=[${permanentHonestyLocks.join(', ')}]';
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
    widget.onSummaryCopied?.call(text);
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
    String? suffixText,
    required String semanticLabel,
    required Color color,
  }) {
    final textStyle = TextStyle(
      color: color,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );
    return Semantics(
      key: key,
      liveRegion: true,
      label: semanticLabel,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color),
        ),
        child: suffixText == null
            ? Text(text, style: textStyle)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(text, style: textStyle),
                  Text(suffixText, style: textStyle),
                ],
              ),
      ),
    );
  }

  Widget _buildOverallStatusBadge(CaptionExportReadinessGateReport? report) {
    if (_validationError != null || report == null) {
      return _buildSemanticBadge(
        key: CaptionExportReadinessGateStrip.statusBadgeKey,
        text: '校验失败（Fail-Closed）',
        semanticLabel: '校验失败（Fail-Closed）',
        color: _accentBlock,
      );
    }
    if (report.blockedFormats.isNotEmpty) {
      return _buildSemanticBadge(
        key: CaptionExportReadinessGateStrip.statusBadgeKey,
        text: '存在阻塞格式',
        semanticLabel: '存在阻塞格式',
        color: _accentBlock,
      );
    }
    if (report.formats.isEmpty) {
      return _buildSemanticBadge(
        key: CaptionExportReadinessGateStrip.statusBadgeKey,
        text: '空载（无待导出格式）',
        semanticLabel: '空载（无待导出格式）',
        color: _textSecondary,
      );
    }
    if (report.warningFormats.isNotEmpty) {
      return _buildSemanticBadge(
        key: CaptionExportReadinessGateStrip.statusBadgeKey,
        text: '全格式可导出',
        suffixText: ' · 含警告',
        semanticLabel: '全格式可导出（含警告）',
        color: _accentWarn,
      );
    }
    return _buildSemanticBadge(
      key: CaptionExportReadinessGateStrip.statusBadgeKey,
      text: '全格式可导出',
      semanticLabel: '全格式可导出',
      color: _accentReady,
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _ReadinessFormatFilter value,
  }) {
    final selected = _filter == value;
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return MergeSemantics(
      child: Semantics(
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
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
      ),
    );
  }

  Widget _buildFormatCard(CaptionExportFormatReadiness item) {
    final (verdictText, verdictColor) = _verdictStyle(item.verdict);
    final exportCallback = widget.onExportFormat;
    final exportLabel = '导出 ${_formatLabel(item.format)}';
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
            MergeSemantics(
              child: Semantics(
                button: true,
                enabled: item.canExport,
                label: exportLabel,
                child: FilledButton.icon(
                  key: Key('caption_readiness_export_${item.format.name}'),
                  onPressed: item.canExport
                      ? () {
                          if (_copiedSummary) {
                            setState(() {
                              _copiedSummary = false;
                            });
                          }
                          exportCallback(item.format);
                        }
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
                  label: Text(exportLabel),
                ),
              ),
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
    final toggleLabel =
        '重叠冲突阻塞导出 (blockOnOverlapConflicts): ${_blockOnOverlapConflicts ? "开启" : "关闭"}';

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
              _buildOverallStatusBadge(report),
              if (report != null && _copiedSummary)
                _buildSemanticBadge(
                  key: CaptionExportReadinessGateStrip.copiedBadgeKey,
                  text: '已复制门禁摘要',
                  semanticLabel: '已复制门禁摘要',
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
              MergeSemantics(
                child: Semantics(
                  button: true,
                  selected: _blockOnOverlapConflicts,
                  label: toggleLabel,
                  child: Material(
                    color: _cardColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: controlRadius,
                      side: const BorderSide(color: _borderColor),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: CaptionExportReadinessGateStrip.blockOverlapToggleKey,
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
                            toggleLabel,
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
                ),
              ),
              if (report != null)
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    selected: _copiedSummary,
                    label: '复制门禁摘要',
                    child: OutlinedButton.icon(
                      key: CaptionExportReadinessGateStrip.copySummaryKey,
                      onPressed: () => _copySummary(report),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        foregroundColor: _textPrimary,
                        side: const BorderSide(color: _borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: controlRadius,
                        ),
                      ),
                      icon: const Icon(Icons.copy_all_outlined, size: 18),
                      label: const Text('复制门禁摘要'),
                    ),
                  ),
                ),
            ],
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 10),
            Semantics(
              key: CaptionExportReadinessGateStrip.validationErrorKey,
              liveRegion: true,
              child: Text(
                '校验失败 (fail-closed): $_validationError',
                style: const TextStyle(color: _accentBlock, fontSize: 12),
              ),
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
                  key: CaptionExportReadinessGateStrip.filterAllKey,
                  label: '全部',
                  value: _ReadinessFormatFilter.all,
                ),
                _buildFilterChip(
                  key: CaptionExportReadinessGateStrip.filterReadyKey,
                  label: '可导出',
                  value: _ReadinessFormatFilter.ready,
                ),
                _buildFilterChip(
                  key: CaptionExportReadinessGateStrip.filterWarningKey,
                  label: '含警告',
                  value: _ReadinessFormatFilter.warning,
                ),
                _buildFilterChip(
                  key: CaptionExportReadinessGateStrip.filterBlockedKey,
                  label: '已阻塞',
                  value: _ReadinessFormatFilter.blocked,
                ),
              ],
            ),
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  key: CaptionExportReadinessGateStrip.filterEmptyKey,
                  liveRegion: true,
                  child: const Text(
                    '当前筛选条件下无匹配格式',
                    style: TextStyle(color: _textSecondary, fontSize: 13),
                  ),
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
