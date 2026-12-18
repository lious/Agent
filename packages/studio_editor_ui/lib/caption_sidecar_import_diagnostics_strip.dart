/// Pure-Flutter inline SRT / WebVTT / ASS sidecar pre-import diagnostics strip.
///
/// Wraps [doc.inspectCaptionSidecarImport] without touching `dart:io` or
/// `dart:ffi`, without opening modal dialogs, and without burning subtitles
/// into MP4 or preview frames. Blocks apply whenever [doc.CaptionSidecarImportReport.importReady]
/// is false or any manual-edit / locked-track conflict exists.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

class CaptionSidecarImportDiagnosticsStrip extends StatefulWidget {
  const CaptionSidecarImportDiagnosticsStrip({
    super.key,
    this.initialFormat = doc.CaptionFormat.srt,
    this.initialText = '',
    this.fontPolicy,
    this.targetDocument,
    this.targetTrackId,
    this.onApplyVerifiedReport,
  });

  final doc.CaptionFormat initialFormat;
  final String initialText;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final doc.ProjectDocument? targetDocument;
  final String? targetTrackId;
  final ValueChanged<doc.CaptionSidecarImportReport>? onApplyVerifiedReport;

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
      });
    } on StudioException catch (e) {
      setState(() {
        _report = null;
        _parseError = '预检拒绝 (${e.code})：${e.path.isNotEmpty ? e.path : '字幕格式或结构未通过校验'}';
      });
    } catch (e) {
      setState(() {
        _report = null;
        _parseError = '预检失败：$e';
      });
    }
  }

  String _formatLabel(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => 'SRT',
    doc.CaptionFormat.vtt => 'WebVTT',
    doc.CaptionFormat.ass => 'ASS',
  };

  Key _formatKey(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => const Key('caption-format-srt'),
    doc.CaptionFormat.vtt => const Key('caption-format-vtt'),
    doc.CaptionFormat.ass => const Key('caption-format-ass'),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final report = _report;
    final canApply =
        report != null &&
        report.importReady &&
        report.manualConflicts.isEmpty &&
        widget.onApplyVerifiedReport != null;

    return Card(
      key: const Key('caption-import-diagnostics-strip'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.subtitles_outlined, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '字幕边车导入预检（纯边车，绝不烧录）',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (report != null)
                  Container(
                    key: report.importReady && report.manualConflicts.isEmpty
                        ? const Key('caption-import-ready-badge')
                        : const Key('caption-import-blocked-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (report.importReady && report.manualConflicts.isEmpty
                                  ? scheme.primary
                                  : scheme.error)
                              .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color:
                            (report.importReady &&
                                        report.manualConflicts.isEmpty
                                    ? scheme.primary
                                    : scheme.error)
                                .withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      report.importReady && report.manualConflicts.isEmpty
                          ? '可安全预检通过 · ${report.cues.length} 条'
                          : '存在阻塞冲突 · 已拦截合入',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color:
                            report.importReady && report.manualConflicts.isEmpty
                            ? scheme.primary
                            : scheme.error,
                        fontWeight: FontWeight.w600,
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
                for (final fmt in doc.CaptionFormat.values)
                  SizedBox(
                    height: 48,
                    child: ChoiceChip(
                      key: _formatKey(fmt),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      label: Text(_formatLabel(fmt)),
                      selected: _format == fmt,
                      onSelected: (_) {
                        setState(() {
                          _format = fmt;
                        });
                        if (_textController.text.trim().isNotEmpty) {
                          _runInspection();
                        }
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('caption-import-text-field'),
              controller: _textController,
              maxLines: 4,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
                labelText: '字幕边车文本（SRT / WebVTT / ASS）',
                hintText: '粘贴边车文本后点击「立即预检」查看重叠、手改保护与样式告警',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const Key('caption-import-inspect-button'),
                    onPressed: _runInspection,
                    icon: const Icon(Icons.fact_check_outlined, size: 18),
                    label: const Text('立即预检'),
                  ),
                ),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    key: const Key('caption-import-apply-button'),
                    onPressed: canApply
                        ? () => widget.onApplyVerifiedReport!(report)
                        : null,
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('确认合入（宿主执行）'),
                  ),
                ),
              ],
            ),
            if (_parseError != null) ...[
              const SizedBox(height: 10),
              Container(
                key: const Key('caption-import-parse-error'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  _parseError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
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
                  Chip(label: Text('格式: ${_formatLabel(report.format)}')),
                  Chip(label: Text('条目: ${report.cues.length}')),
                  if (report.hasRtl)
                    const Chip(
                      key: Key('caption-feature-rtl'),
                      label: Text('RTL'),
                    ),
                  if (report.hasEmoji)
                    const Chip(
                      key: Key('caption-feature-emoji'),
                      label: Text('Emoji'),
                    ),
                  if (report.hasMultiline)
                    const Chip(
                      key: Key('caption-feature-multiline'),
                      label: Text('多行'),
                    ),
                  if (report.hasNonIntegerTimecodes)
                    const Chip(
                      key: Key('caption-feature-non-integer-timecode'),
                      label: Text('非整数时码'),
                    ),
                  for (final script in report.detectedScripts)
                    Chip(label: Text('脚本: $script')),
                ],
              ),
              if (report.internalOverlaps.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('caption-internal-overlaps-list'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: scheme.error.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    '导入边车内部存在 ${report.internalOverlaps.length} 处精确有理数时间重叠（CAPTION_OVERLAP），已按 fail-closed 拦截。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
              ],
              if (report.manualConflicts.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('caption-manual-conflicts-list'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: scheme.error.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '手改/锁定字幕轨冲突（${report.manualConflicts.length} 处，绝不静默覆盖）：',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final conflict in report.manualConflicts)
                        Text(
                          '• 导入 #${conflict.importedCueIndex + 1} 与现有 ${conflict.existingCueId} 冲突'
                          '${conflict.trackLocked ? '（锁定字幕轨）' : ''}'
                          '${conflict.manualFields.isNotEmpty ? '（手改字段: ${conflict.manualFields.join(', ')}）' : ''}',
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
              if (report.warningDescriptions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('caption-import-warnings-list'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.tertiaryContainer.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: scheme.tertiary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '样式/子集降级告警（${report.warningDescriptions.length} 条）：',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final desc in report.warningDescriptions)
                        Text('• $desc', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
              if (widget.onApplyVerifiedReport == null) ...[
                const SizedBox(height: 8),
                Text(
                  '当前以只读预检模式运行（宿主未注入合入回调）；不修改工程且绝不烧录字幕。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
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
