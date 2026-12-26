/// Pure-Flutter inline SRT / WebVTT / ASS sidecar pre-import diagnostics strip.
///
/// Wraps [doc.inspectCaptionSidecarImport] without touching `dart:io` or
/// `dart:ffi`, without opening modal dialogs, and without burning subtitles
/// into MP4 or preview frames. Blocks apply whenever
/// [doc.CaptionSidecarImportReport.importReady] is false or any manual-edit /
/// locked-track conflict exists.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'workbench_editing_bay_theme.dart';

class CaptionSidecarImportDiagnosticsStrip extends StatefulWidget {
  const CaptionSidecarImportDiagnosticsStrip({
    super.key,
    this.initialFormat = doc.CaptionFormat.srt,
    this.initialText = '',
    this.fontPolicy,
    this.targetDocument,
    this.targetTrackId,
    this.onApplyVerifiedReport,
    this.onSelectConflictCueId,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('caption-import-diagnostics-strip');
  static const Key statusBadgeKey = Key('caption-import-status-badge');
  static const Key copiedBadgeKey = Key('caption-import-copied-badge');
  static const Key textFieldKey = Key('caption-import-text-field');
  static const Key inspectButtonKey = Key('caption-import-inspect-button');
  static const Key applyButtonKey = Key('caption-import-apply-button');
  static const Key clearButtonKey = Key('caption-import-clear-button');
  static const Key copySummaryButtonKey = Key('caption-import-copy-summary');
  static const Key parseErrorKey = Key('caption-import-parse-error');
  static const Key internalOverlapsKey = Key('caption-internal-overlaps-list');
  static const Key manualConflictsKey = Key('caption-manual-conflicts-list');
  static const Key warningsListKey = Key('caption-import-warnings-list');

  static Key formatChipKey(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => const Key('caption-format-srt'),
    doc.CaptionFormat.vtt => const Key('caption-format-vtt'),
    doc.CaptionFormat.ass => const Key('caption-format-ass'),
  };

  static Key manualConflictItemKey(
    int importedCueIndex,
    String existingCueId,
  ) => Key('caption-manual-conflict-$importedCueIndex-$existingCueId');

  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnly=true',
    'burnedIntoMp4=false',
    'burnedIntoPreview=false',
    'arbitraryAssLosslessClaimed=false',
    'previewExportConsistent=false',
    'silentOverwriteManualEdits=false',
  ];

  final doc.CaptionFormat initialFormat;
  final String initialText;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final doc.ProjectDocument? targetDocument;
  final String? targetTrackId;
  final ValueChanged<doc.CaptionSidecarImportReport>? onApplyVerifiedReport;
  final ValueChanged<String>? onSelectConflictCueId;
  final VoidCallback? onSummaryCopied;

  /// Pure deterministic single-line summary for clipboard / diagnostics export.
  /// Contains no wall-clock timestamps and preserves all permanent honesty locks.
  static String buildDeterministicImportSummaryText(
    doc.CaptionSidecarImportReport report,
  ) {
    final safeReady = report.importReady && report.manualConflicts.isEmpty;
    final sortedScripts = List<String>.from(report.detectedScripts)..sort();
    final scriptsText = sortedScripts.isEmpty ? 'none' : sortedScripts.join(',');
    final locksSuffix = permanentHonestyLocks.join('; ');
    return 'format=${report.format.name}; '
        'importReady=$safeReady; '
        'cues=${report.cues.length}; '
        'internalOverlaps=${report.internalOverlaps.length}; '
        'manualConflicts=${report.manualConflicts.length}; '
        'warnings=${report.warningDescriptions.length}; '
        'hasRtl=${report.hasRtl}; '
        'hasEmoji=${report.hasEmoji}; '
        'hasMultiline=${report.hasMultiline}; '
        'hasNonIntegerTimecodes=${report.hasNonIntegerTimecodes}; '
        'scripts=$scriptsText; '
        '$locksSuffix';
  }

  @override
  State<CaptionSidecarImportDiagnosticsStrip> createState() =>
      _CaptionSidecarImportDiagnosticsStripState();
}

class _CaptionSidecarImportDiagnosticsStripState
    extends State<CaptionSidecarImportDiagnosticsStrip> {
  late doc.CaptionFormat _format;
  late final TextEditingController _textController;
  doc.CaptionSidecarImportReport? _report;
  String? _parseError;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _format = widget.initialFormat;
    _textController = TextEditingController(text: widget.initialText);
    if (widget.initialText.trim().isNotEmpty) {
      _runInspection();
    }
  }

  @override
  void didUpdateWidget(
    covariant CaptionSidecarImportDiagnosticsStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetDocument != widget.targetDocument ||
        oldWidget.targetTrackId != widget.targetTrackId ||
        oldWidget.fontPolicy != widget.fontPolicy) {
      if (_textController.text.trim().isNotEmpty) {
        _runInspection();
      } else if (_copiedSummary) {
        setState(() {
          _copiedSummary = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _runInspection() {
    final text = _textController.text;
    if (text.trim().isEmpty) {
      setState(() {
        _report = null;
        _parseError = '请先粘贴或传入 SRT / WebVTT / ASS 字幕边车文本。';
        _copiedSummary = false;
      });
      return;
    }
    try {
      final report = doc.inspectCaptionSidecarImport(
        text,
        _format,
        fontPolicy: widget.fontPolicy,
        targetDocument: widget.targetDocument,
        targetTrackId: widget.targetTrackId,
      );
      setState(() {
        _report = report;
        _parseError = null;
        _copiedSummary = false;
      });
    } on StudioException catch (e) {
      setState(() {
        _report = null;
        _parseError =
            '预检拒绝 (${e.code})：${e.path.isNotEmpty ? e.path : '字幕格式或结构未通过校验'}';
        _copiedSummary = false;
      });
    } catch (e) {
      setState(() {
        _report = null;
        _parseError = '预检失败：$e';
        _copiedSummary = false;
      });
    }
  }

  void _clearAll() {
    _textController.clear();
    setState(() {
      _report = null;
      _parseError = null;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary(doc.CaptionSidecarImportReport report) async {
    final summary =
        CaptionSidecarImportDiagnosticsStrip.buildDeterministicImportSummaryText(
          report,
        );
    widget.onSummaryCopied?.call();
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
  }

  String _formatLabel(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => 'SRT',
    doc.CaptionFormat.vtt => 'WebVTT',
    doc.CaptionFormat.ass => 'ASS',
  };

  Widget _buildStatusPill({
    Key? key,
    required String label,
    required Color color,
    required ThemeData theme,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildInfoChip(String label, {Key? key, required ThemeData theme}) {
    const surfaceRaised = Color(EditingBayTokens.surfaceRaised);
    const hairline = Color(EditingBayTokens.hairline);
    const textPrimary = Color(EditingBayTokens.textPrimary);
    return Chip(
      key: key,
      backgroundColor: surfaceRaised,
      side: const BorderSide(color: hairline),
      label: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: textPrimary),
      ),
    );
  }

  Widget _wrapButtonSemantics({
    required bool enabled,
    bool? selected,
    required Widget child,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: selected,
        child: child,
      ),
    );
  }

  Widget _buildAntiAliasCard({
    Key? key,
    required Color color,
    required Color borderColor,
    required EdgeInsetsGeometry padding,
    required Widget child,
  }) {
    return Material(
      key: key,
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = _report;
    final isSafeReady =
        report != null && report.importReady && report.manualConflicts.isEmpty;
    final canApply = isSafeReady && widget.onApplyVerifiedReport != null;

    const surface = Color(EditingBayTokens.surface);
    const surfaceRaised = Color(EditingBayTokens.surfaceRaised);
    const hairline = Color(EditingBayTokens.hairline);
    const accent = Color(EditingBayTokens.accent);
    const onAccent = Color(EditingBayTokens.onAccent);
    const textPrimary = Color(EditingBayTokens.textPrimary);
    const textSecondary = Color(EditingBayTokens.textSecondary);
    const statusOk = Color(EditingBayTokens.statusOk);
    const statusWarn = Color(EditingBayTokens.statusWarn);
    const statusError = Color(EditingBayTokens.statusError);

    final Widget statusBadgeContent;
    if (report != null) {
      statusBadgeContent = _buildStatusPill(
        key: isSafeReady
            ? const Key('caption-import-ready-badge')
            : const Key('caption-import-blocked-badge'),
        label: isSafeReady
            ? '可安全预检通过 · ${report.cues.length} 条'
            : '存在阻塞冲突 · 已拦截合入',
        color: isSafeReady ? statusOk : statusError,
        theme: theme,
      );
    } else if (_parseError != null) {
      statusBadgeContent = _buildStatusPill(
        label: '预检未通过',
        color: statusError,
        theme: theme,
      );
    } else {
      statusBadgeContent = _buildStatusPill(
        label: '待预检',
        color: textSecondary,
        theme: theme,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: _buildAntiAliasCard(
        key: CaptionSidecarImportDiagnosticsStrip.stripKey,
        color: surface,
        borderColor: hairline,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.subtitles_outlined,
                      size: EditingBayTokens.iconSize,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '字幕边车导入预检（纯边车，绝不烧录）',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      key: CaptionSidecarImportDiagnosticsStrip.statusBadgeKey,
                      liveRegion: true,
                      child: statusBadgeContent,
                    ),
                    if (_copiedSummary)
                      Semantics(
                        liveRegion: true,
                        child: _buildStatusPill(
                          key: CaptionSidecarImportDiagnosticsStrip
                              .copiedBadgeKey,
                          label: '已复制预检摘要',
                          color: statusOk,
                          theme: theme,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final fmt in doc.CaptionFormat.values)
                  _wrapButtonSemantics(
                    enabled: true,
                    selected: _format == fmt,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton(
                        key: CaptionSidecarImportDiagnosticsStrip.formatChipKey(
                          fmt,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          backgroundColor: _format == fmt
                              ? accent
                              : surfaceRaised,
                          foregroundColor: _format == fmt
                              ? onAccent
                              : textPrimary,
                          side: BorderSide(
                            color: _format == fmt ? accent : hairline,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _format = fmt;
                            _copiedSummary = false;
                          });
                          if (_textController.text.trim().isNotEmpty) {
                            _runInspection();
                          }
                        },
                        child: Text(_formatLabel(fmt)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: CaptionSidecarImportDiagnosticsStrip.textFieldKey,
              controller: _textController,
              maxLines: 4,
              style: theme.textTheme.bodyMedium?.copyWith(color: textPrimary),
              onChanged: (_) {
                if (_copiedSummary) {
                  setState(() {
                    _copiedSummary = false;
                  });
                }
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: surfaceRaised,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  borderSide: const BorderSide(color: hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  borderSide: const BorderSide(color: hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  borderSide: const BorderSide(
                    color: Color(EditingBayTokens.focusRing),
                  ),
                ),
                isDense: true,
                labelText: '字幕边车文本（SRT / WebVTT / ASS）',
                labelStyle: const TextStyle(color: textSecondary),
                hintText: '粘贴边车文本后点击「立即预检」查看重叠、手改保护与样式告警',
                hintStyle: const TextStyle(color: textSecondary),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _wrapButtonSemantics(
                  enabled: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: OutlinedButton.icon(
                      key: CaptionSidecarImportDiagnosticsStrip
                          .inspectButtonKey,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        foregroundColor: textPrimary,
                        side: const BorderSide(color: hairline),
                      ),
                      onPressed: _runInspection,
                      icon: const Icon(
                        Icons.fact_check_outlined,
                        size: EditingBayTokens.iconSize,
                      ),
                      label: const Text('立即预检'),
                    ),
                  ),
                ),
                _wrapButtonSemantics(
                  enabled: canApply,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: FilledButton.icon(
                      key: CaptionSidecarImportDiagnosticsStrip.applyButtonKey,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        backgroundColor: accent,
                        foregroundColor: onAccent,
                      ),
                      onPressed: canApply
                          ? () => widget.onApplyVerifiedReport!(report)
                          : null,
                      icon: const Icon(
                        Icons.check_circle_outline,
                        size: EditingBayTokens.iconSize,
                      ),
                      label: const Text('确认合入（宿主执行）'),
                    ),
                  ),
                ),
                _wrapButtonSemantics(
                  enabled: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: OutlinedButton.icon(
                      key: CaptionSidecarImportDiagnosticsStrip.clearButtonKey,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        foregroundColor: textSecondary,
                        side: const BorderSide(color: hairline),
                      ),
                      onPressed: _clearAll,
                      icon: const Icon(
                        Icons.delete_sweep_outlined,
                        size: EditingBayTokens.iconSize,
                      ),
                      label: const Text('清空'),
                    ),
                  ),
                ),
                if (report != null)
                  _wrapButtonSemantics(
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton.icon(
                        key: CaptionSidecarImportDiagnosticsStrip
                            .copySummaryButtonKey,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          foregroundColor: accent,
                          side: const BorderSide(color: hairline),
                        ),
                        onPressed: () => _copySummary(report),
                        icon: const Icon(
                          Icons.copy_all_outlined,
                          size: EditingBayTokens.iconSize,
                        ),
                        label: const Text('复制预检摘要'),
                      ),
                    ),
                  ),
              ],
            ),
            if (_parseError != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: _buildAntiAliasCard(
                  key: CaptionSidecarImportDiagnosticsStrip.parseErrorKey,
                  color: surfaceRaised,
                  borderColor: statusError.withValues(alpha: 0.6),
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    _parseError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusError,
                    ),
                  ),
                ),
              ),
            ],
            if (report != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildInfoChip(
                    '格式: ${_formatLabel(report.format)}',
                    theme: theme,
                  ),
                  _buildInfoChip('条目: ${report.cues.length}', theme: theme),
                  if (report.hasRtl)
                    _buildInfoChip(
                      'RTL',
                      key: const Key('caption-feature-rtl'),
                      theme: theme,
                    ),
                  if (report.hasEmoji)
                    _buildInfoChip(
                      'Emoji',
                      key: const Key('caption-feature-emoji'),
                      theme: theme,
                    ),
                  if (report.hasMultiline)
                    _buildInfoChip(
                      '多行',
                      key: const Key('caption-feature-multiline'),
                      theme: theme,
                    ),
                  if (report.hasNonIntegerTimecodes)
                    _buildInfoChip(
                      '非整数时码',
                      key: const Key('caption-feature-non-integer-timecode'),
                      theme: theme,
                    ),
                  for (final script in report.detectedScripts)
                    _buildInfoChip('脚本: $script', theme: theme),
                ],
              ),
              if (report.internalOverlaps.isNotEmpty) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: _buildAntiAliasCard(
                    key: CaptionSidecarImportDiagnosticsStrip
                        .internalOverlapsKey,
                    color: surfaceRaised,
                    borderColor: statusError.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      '导入边车内部存在 ${report.internalOverlaps.length} 处精确有理数时间重叠（CAPTION_OVERLAP），已按 fail-closed 拦截。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: statusError,
                      ),
                    ),
                  ),
                ),
              ],
              if (report.manualConflicts.isNotEmpty) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: _buildAntiAliasCard(
                    key: CaptionSidecarImportDiagnosticsStrip
                        .manualConflictsKey,
                    color: surfaceRaised,
                    borderColor: statusError.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '手改/锁定字幕轨冲突（${report.manualConflicts.length} 处，绝不静默覆盖）：',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: statusError,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final conflict in report.manualConflicts) ...[
                          _wrapButtonSemantics(
                            enabled: widget.onSelectConflictCueId != null,
                            child: Material(
                              color: surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  EditingBayTokens.cardRadius,
                                ),
                                side: const BorderSide(color: hairline),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: CaptionSidecarImportDiagnosticsStrip
                                    .manualConflictItemKey(
                                      conflict.importedCueIndex,
                                      conflict.existingCueId,
                                    ),
                                onTap: widget.onSelectConflictCueId == null
                                    ? null
                                    : () => widget.onSelectConflictCueId!(
                                        conflict.existingCueId,
                                      ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: EditingBayTokens.minTouch,
                                    minHeight: EditingBayTokens.minTouch,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '• 导入 #${conflict.importedCueIndex + 1} 与现有 ${conflict.existingCueId} 冲突'
                                            '${conflict.trackLocked ? '（锁定字幕轨）' : ''}'
                                            '${conflict.manualFields.isNotEmpty ? '（手改字段: ${conflict.manualFields.join(', ')}）' : ''}',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(color: textPrimary),
                                          ),
                                        ),
                                        if (widget.onSelectConflictCueId !=
                                            null)
                                          const Icon(
                                            Icons.my_location_outlined,
                                            size: EditingBayTokens.iconSize,
                                            color: accent,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              if (report.warningDescriptions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: _buildAntiAliasCard(
                    key: CaptionSidecarImportDiagnosticsStrip.warningsListKey,
                    color: surfaceRaised,
                    borderColor: statusWarn.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '样式/子集降级告警（${report.warningDescriptions.length} 条）：',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: statusWarn,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (final desc in report.warningDescriptions)
                          Text(
                            '• $desc',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: textPrimary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (widget.onApplyVerifiedReport == null) ...[
                const SizedBox(height: 8),
                Text(
                  '当前以只读预检模式运行（宿主未注入合入回调）；不修改工程且绝不烧录字幕。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: textSecondary,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
