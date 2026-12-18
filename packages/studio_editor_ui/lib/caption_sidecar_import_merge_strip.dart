/// Pure-Flutter inline SRT / WebVTT / ASS sidecar safe merge-plan strip.
///
/// Directly wires [doc.planCaptionSidecarImportMerge] without touching
/// platform I/O or FFI, without opening modal dialogs, and without
/// burning subtitles into MP4 or preview frames. Preserves manually edited
/// cues and locked caption tracks under fail-closed admission.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/studio_document.dart' as doc;

class CaptionSidecarImportMergeStrip extends StatefulWidget {
  const CaptionSidecarImportMergeStrip({
    super.key,
    required this.document,
    this.initialFormat = doc.CaptionFormat.srt,
    this.initialMode = doc.CaptionSidecarImportMergeMode.replaceUnlocked,
    this.initialText = '',
    this.fontPolicy,
    this.idPrefix = 'import',
    this.onApplyMergePlan,
  });

  final doc.ProjectDocument document;
  final doc.CaptionFormat initialFormat;
  final doc.CaptionSidecarImportMergeMode initialMode;
  final String initialText;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final String idPrefix;
  final ValueChanged<doc.CaptionSidecarImportMergePlan>? onApplyMergePlan;

  @override
  State<CaptionSidecarImportMergeStrip> createState() =>
      _CaptionSidecarImportMergeStripState();
}

class _CaptionSidecarImportMergeStripState
    extends State<CaptionSidecarImportMergeStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  late doc.CaptionFormat _format;
  late doc.CaptionSidecarImportMergeMode _mode;
  late final TextEditingController _textController;
  doc.CaptionSidecarImportMergePlan? _plan;
  String? _emptyHint;

  @override
  void initState() {
    super.initState();
    _format = widget.initialFormat;
    _mode = widget.initialMode;
    _textController = TextEditingController(text: widget.initialText);
    if (widget.initialText.trim().isNotEmpty) {
      _runMergePlan();
    }
  }

  @override
  void didUpdateWidget(covariant CaptionSidecarImportMergeStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document ||
        oldWidget.fontPolicy != widget.fontPolicy ||
        oldWidget.idPrefix != widget.idPrefix) {
      if (_textController.text.trim().isNotEmpty) {
        _runMergePlan();
      }
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _runMergePlan() {
    final text = _textController.text;
    if (text.trim().isEmpty) {
      setState(() {
        _plan = null;
        _emptyHint = '请先粘贴或传入 SRT / WebVTT / ASS 字幕边车文本。';
      });
      return;
    }
    final plan = doc.planCaptionSidecarImportMerge(
      widget.document,
      _format,
      text,
      mode: _mode,
      fontPolicy: widget.fontPolicy,
      idPrefix: widget.idPrefix,
    );
    setState(() {
      _plan = plan;
      _emptyHint = null;
    });
  }

  String _formatLabel(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => 'SRT',
    doc.CaptionFormat.vtt => 'WebVTT',
    doc.CaptionFormat.ass => 'ASS',
  };

  Key _formatKey(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => const Key('caption-merge-format-srt'),
    doc.CaptionFormat.vtt => const Key('caption-merge-format-vtt'),
    doc.CaptionFormat.ass => const Key('caption-merge-format-ass'),
  };

  String _modeLabel(doc.CaptionSidecarImportMergeMode mode) => switch (mode) {
    doc.CaptionSidecarImportMergeMode.replaceUnlocked => '保留手改并替换未锁定',
    doc.CaptionSidecarImportMergeMode.appendNonOverlapping => '仅追加无重叠',
    doc.CaptionSidecarImportMergeMode.strictNonOverlapping => '严格无重叠',
  };

  Key _modeKey(doc.CaptionSidecarImportMergeMode mode) => switch (mode) {
    doc.CaptionSidecarImportMergeMode.replaceUnlocked => const Key(
      'caption-merge-mode-replaceUnlocked',
    ),
    doc.CaptionSidecarImportMergeMode.appendNonOverlapping => const Key(
      'caption-merge-mode-appendNonOverlapping',
    ),
    doc.CaptionSidecarImportMergeMode.strictNonOverlapping => const Key(
      'caption-merge-mode-strictNonOverlapping',
    ),
  };

  Widget _buildToggleButton({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: selected
              ? _accentReady.withValues(alpha: 0.16)
              : _bgCard,
          foregroundColor: selected ? _accentReady : _textPrimary,
          side: BorderSide(color: selected ? _accentReady : _borderColor),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        child: Text(label),
      ),
    );
  }

  Widget _buildStatChip({
    required Key key,
    required String label,
    required Color accent,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final canApply =
        plan != null &&
        plan.ok &&
        plan.merged != null &&
        widget.onApplyMergePlan != null;

    return Container(
      key: const Key('caption-sidecar-import-merge-strip'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '字幕边车安全合并导入（行内预案）',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '字幕边车仅写入文档字幕轨，绝不烧录进 MP4 或预览帧；手改字段与锁定字幕轨受 fail-closed 保护。',
            style: TextStyle(color: _textMuted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final fmt in doc.CaptionFormat.values)
                _buildToggleButton(
                  key: _formatKey(fmt),
                  label: _formatLabel(fmt),
                  selected: _format == fmt,
                  onPressed: () {
                    setState(() => _format = fmt);
                    if (_textController.text.trim().isNotEmpty) {
                      _runMergePlan();
                    }
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in doc.CaptionSidecarImportMergeMode.values)
                _buildToggleButton(
                  key: _modeKey(mode),
                  label: _modeLabel(mode),
                  selected: _mode == mode,
                  onPressed: () {
                    setState(() => _mode = mode);
                    if (_textController.text.trim().isNotEmpty) {
                      _runMergePlan();
                    }
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('caption-merge-source-input'),
            controller: _textController,
            maxLines: 5,
            style: const TextStyle(color: _textPrimary, fontSize: 12),
            decoration: InputDecoration(
              filled: true,
              fillColor: _bgCard,
              hintText: '粘贴 SRT / WebVTT / ASS 边车内容…',
              hintStyle: const TextStyle(color: _textMuted),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _borderColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: FilledButton(
                  key: const Key('caption-merge-run-button'),
                  onPressed: _runMergePlan,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  child: const Text('生成合并预案'),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: FilledButton(
                  key: const Key('caption-merge-apply-button'),
                  onPressed: canApply
                      ? () => widget.onApplyMergePlan!(plan)
                      : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  child: const Text('确认合并至工程'),
                ),
              ),
            ],
          ),
          if (_emptyHint != null) ...[
            const SizedBox(height: 10),
            Text(
              _emptyHint!,
              style: const TextStyle(color: _accentWarn, fontSize: 12),
            ),
          ],
          if (plan != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('caption-merge-plan-card'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: plan.ok ? _accentReady : _accentBlocked,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (plan.ok ? _accentReady : _accentBlocked)
                              .withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          plan.ok ? '可安全合并' : '已阻断 fail-closed',
                          style: TextStyle(
                            color: plan.ok ? _accentReady : _accentBlocked,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_formatLabel(plan.format)} · ${_modeLabel(plan.mode)}',
                          style: const TextStyle(
                            color: _textMuted,
                            fontSize: 12,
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
                      _buildStatChip(
                        key: const Key('caption-merge-count-imported'),
                        label: '新增 ${plan.importedCueIds.length}',
                        accent: _accentReady,
                      ),
                      _buildStatChip(
                        key: const Key('caption-merge-count-preserved'),
                        label: '保留手改 ${plan.preservedManualCueIds.length}',
                        accent: _textPrimary,
                      ),
                      _buildStatChip(
                        key: const Key('caption-merge-count-skipped'),
                        label: '跳过冲突 ${plan.skippedCueIds.length}',
                        accent: _accentWarn,
                      ),
                      _buildStatChip(
                        key: const Key('caption-merge-count-dropped'),
                        label: '替换未锁定 ${plan.droppedUnlockedCueIds.length}',
                        accent: _textMuted,
                      ),
                    ],
                  ),
                  if (plan.ok && widget.onApplyMergePlan == null) ...[
                    const SizedBox(height: 8),
                    const Text(
                      '当前为只读预案模式（未接入宿主写回回调），已禁用「确认合并至工程」。',
                      style: TextStyle(color: _textMuted, fontSize: 12),
                    ),
                  ],
                  if (plan.warningDescriptions.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      '合并告警',
                      style: TextStyle(
                        color: _accentWarn,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final warn in plan.warningDescriptions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• $warn',
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                  if (plan.blockingIssues.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Column(
                      key: const Key('caption-merge-blocking-list'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '阻断原因（fail-closed）',
                          style: TextStyle(
                            color: _accentBlocked,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (final issue in plan.blockingIssues)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              '• [${issue.code}] ${issue.description}',
                              style: const TextStyle(
                                color: _accentBlocked,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
