/// Pure-Flutter inline SRT / WebVTT / ASS sidecar safe merge-plan strip.
///
/// Directly wires [doc.planCaptionSidecarImportMerge] without touching
/// platform I/O or FFI, without opening modal dialogs, and without
/// burning subtitles into MP4 or preview frames. Preserves manually edited
/// cues and locked caption tracks under fail-closed admission.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

enum _MergeIssueFilter { all, blocking, warnings }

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
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('caption-sidecar-import-merge-strip');
  static const Key statusBadgeKey = Key('caption-merge-status-badge');
  static const Key separateFeaturesNoteKey =
      Key('caption-merge-separate-features-note');
  static const Key sourceInputKey = Key('caption-merge-source-input');
  static const Key runButtonKey = Key('caption-merge-run-button');
  static const Key applyButtonKey = Key('caption-merge-apply-button');
  static const Key clearButtonKey = Key('caption-merge-clear-button');
  static const Key copySummaryButtonKey =
      Key('caption-merge-copy-summary-button');
  static const Key copiedBadgeKey = Key('caption-merge-copied-badge');
  static const Key planCardKey = Key('caption-merge-plan-card');
  static const Key countImportedKey = Key('caption-merge-count-imported');
  static const Key countPreservedKey = Key('caption-merge-count-preserved');
  static const Key countSkippedKey = Key('caption-merge-count-skipped');
  static const Key countDroppedKey = Key('caption-merge-count-dropped');
  static const Key filterAllKey = Key('caption-merge-filter-all');
  static const Key filterBlockingKey = Key('caption-merge-filter-blocking');
  static const Key filterWarningsKey = Key('caption-merge-filter-warnings');
  static const Key filterEmptyKey = Key('caption-merge-filter-empty');
  static const Key blockingListKey = Key('caption-merge-blocking-list');

  static Key formatToggleKey(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => const Key('caption-merge-format-srt'),
    doc.CaptionFormat.vtt => const Key('caption-merge-format-vtt'),
    doc.CaptionFormat.ass => const Key('caption-merge-format-ass'),
  };

  static Key modeToggleKey(doc.CaptionSidecarImportMergeMode mode) =>
      switch (mode) {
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

  /// Permanent anti-greenwashing locks for caption sidecar import/merge.
  /// Current scope: captionBurnInEnabled and sourceCaptionCropClosed only mean
  /// that this sidecar strip neither burns in captions nor crops source captions;
  /// other entry points are described in [honestyScopeNotes].
  static const List<String> permanentHonestyLocks = <String>[
    'captionBurnInEnabled=false',
    'arbitraryAssLosslessRoundtrip=false',
    'asrCanOverwriteManualEdits=false',
    'sourceCaptionCropClosed=true',
    'previewExportConsistent=false',
    'sixPlatformVerified=false',
    'verifiedOnLinuxCpuOnly=true',
  ];

  /// Scope clarification appended to copied summaries. Legacy lock values are unchanged.
  static const List<String> honestyScopeNotes = <String>[
    'captionBurnInEnabled.scope=thisSidecarStrip',
    'sourceCaptionCropClosed.scope=thisSidecarStrip',
    'separateSourceCaptionCrop=professionalSmartCaptionsExplicitConfirmation;nonExplicitSourceCaptionPaths=ANCHOR_OUT_OF_RANGE',
    'separateCaptionBurnIn=exportOptInDefaultOffDesktopWhenWiredWebUnsupported;webCaptionBurnIn=CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
  ];

  static const String separateFeaturesNotice =
      '本条带不执行字幕烧录或源字幕区间裁切。'
      '专业工作台「动态字幕」可对源锚定字幕经确认后裁切；'
      '非显式路径仍拒绝源锚定字幕的区间编辑（ANCHOR_OUT_OF_RANGE）。'
      '导出栏可单独开启字幕烧录（默认关闭，仅桌面端已接通时可选，'
      'Web 导出不支持并拒绝：CAPTION_BURN_WEB_EXPORT_UNSUPPORTED）。';

  /// Pure deterministic zero-clock plain-text summary for clipboard archive.
  static String buildDeterministicMergePlanSummaryText(
    doc.CaptionSidecarImportMergePlan plan,
  ) {
    final buffer = StringBuffer()
      ..writeln('schema=studio.captionSidecarImportMergePlanSummary.v1')
      ..writeln('format=${plan.format.name}')
      ..writeln('mode=${plan.mode.name}')
      ..writeln('ok=${plan.ok}')
      ..writeln('importedCount=${plan.importedCueIds.length}')
      ..writeln('preservedManualCount=${plan.preservedManualCueIds.length}')
      ..writeln('skippedCount=${plan.skippedCueIds.length}')
      ..writeln('droppedUnlockedCount=${plan.droppedUnlockedCueIds.length}')
      ..writeln('blockingIssueCount=${plan.blockingIssues.length}')
      ..writeln('warningCount=${plan.warningDescriptions.length}');
    for (final issue in plan.blockingIssues) {
      buffer.writeln('blocking=[${issue.code}] ${issue.description}');
    }
    for (final warning in plan.warningDescriptions) {
      buffer.writeln('warning=$warning');
    }
    for (final lock in permanentHonestyLocks) {
      buffer.writeln(lock);
    }
    for (final note in honestyScopeNotes) {
      buffer.writeln(note);
    }
    return buffer.toString().trimRight();
  }

  final doc.ProjectDocument document;
  final doc.CaptionFormat initialFormat;
  final doc.CaptionSidecarImportMergeMode initialMode;
  final String initialText;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final String idPrefix;
  final ValueChanged<doc.CaptionSidecarImportMergePlan>? onApplyMergePlan;
  final ValueChanged<String>? onSummaryCopied;

  @override
  State<CaptionSidecarImportMergeStrip> createState() =>
      _CaptionSidecarImportMergeStripState();
}

class _CaptionSidecarImportMergeStripState
    extends State<CaptionSidecarImportMergeStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _bgRaised = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accent = Color(EditingBayTokens.accent);
  static const Color _onAccent = Color(EditingBayTokens.onAccent);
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
  _MergeIssueFilter _issueFilter = _MergeIssueFilter.all;
  bool _copiedSummary = false;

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
      _copiedSummary = false;
      if (_textController.text.trim().isNotEmpty) {
        _runMergePlan();
      } else {
        setState(() {
          _plan = null;
        });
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
        _copiedSummary = false;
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
      _copiedSummary = false;
    });
  }

  void _clearDraft() {
    _textController.clear();
    setState(() {
      _plan = null;
      _emptyHint = null;
      _issueFilter = _MergeIssueFilter.all;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary(doc.CaptionSidecarImportMergePlan plan) async {
    final text =
        CaptionSidecarImportMergeStrip.buildDeterministicMergePlanSummaryText(
      plan,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call(text);
  }

  String _formatLabel(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => 'SRT',
    doc.CaptionFormat.vtt => 'WebVTT',
    doc.CaptionFormat.ass => 'ASS',
  };

  String _modeLabel(doc.CaptionSidecarImportMergeMode mode) => switch (mode) {
    doc.CaptionSidecarImportMergeMode.replaceUnlocked => '保留手改并替换未锁定',
    doc.CaptionSidecarImportMergeMode.appendNonOverlapping => '仅追加无重叠',
    doc.CaptionSidecarImportMergeMode.strictNonOverlapping => '严格无重叠',
  };

  Widget _buildToggleButton({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: OutlinedButton(
          key: key,
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
            backgroundColor: selected ? _accent : _bgCard,
            foregroundColor: selected ? _onAccent : _textPrimary,
            side: BorderSide(color: selected ? _accent : _borderColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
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
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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

  Widget _buildHeaderStatusBadge(doc.CaptionSidecarImportMergePlan? plan) {
    final String label;
    final Color color;
    if (plan == null) {
      label = '状态：未生成预案';
      color = _textMuted;
    } else if (plan.ok) {
      label = '状态：预案就绪';
      color = _accentReady;
    } else {
      label = '状态：预案已阻断';
      color = _accentBlocked;
    }
    return Semantics(
      liveRegion: true,
      child: Container(
      key: CaptionSidecarImportMergeStrip.statusBadgeKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: plan == null ? _bgRaised : color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: plan == null ? _borderColor : color.withValues(alpha: 0.55),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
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
    final blockingCount = plan?.blockingIssues.length ?? 0;
    final warningCount = plan?.warningDescriptions.length ?? 0;
    final totalIssueCount = blockingCount + warningCount;
    final showBlocking =
        plan != null &&
        blockingCount > 0 &&
        (_issueFilter == _MergeIssueFilter.all ||
            _issueFilter == _MergeIssueFilter.blocking);
    final showWarnings =
        plan != null &&
        warningCount > 0 &&
        (_issueFilter == _MergeIssueFilter.all ||
            _issueFilter == _MergeIssueFilter.warnings);
    final showFilterEmpty = plan != null && !showBlocking && !showWarnings;

    return Material(
      type: MaterialType.transparency,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      child: Container(
      key: CaptionSidecarImportMergeStrip.stripKey,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius + 4),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              const Text(
                '字幕边车安全合并导入（行内预案）',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _buildHeaderStatusBadge(plan),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            '字幕边车仅写入文档字幕轨，绝不烧录进 MP4 或预览帧；手改字段与锁定字幕轨受 fail-closed 保护。',
            style: TextStyle(color: _textMuted, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: const Text(
              CaptionSidecarImportMergeStrip.separateFeaturesNotice,
              key: CaptionSidecarImportMergeStrip.separateFeaturesNoteKey,
              style: TextStyle(color: _textMuted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final fmt in doc.CaptionFormat.values)
                _buildToggleButton(
                  key: CaptionSidecarImportMergeStrip.formatToggleKey(fmt),
                  label: _formatLabel(fmt),
                  selected: _format == fmt,
                  onPressed: () {
                    setState(() {
                      _format = fmt;
                      _copiedSummary = false;
                    });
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
                  key: CaptionSidecarImportMergeStrip.modeToggleKey(mode),
                  label: _modeLabel(mode),
                  selected: _mode == mode,
                  onPressed: () {
                    setState(() {
                      _mode = mode;
                      _copiedSummary = false;
                    });
                    if (_textController.text.trim().isNotEmpty) {
                      _runMergePlan();
                    }
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: CaptionSidecarImportMergeStrip.sourceInputKey,
            controller: _textController,
            onChanged: (_) {
              if (_copiedSummary) {
                setState(() {
                  _copiedSummary = false;
                });
              }
            },
            maxLines: 5,
            style: const TextStyle(color: _textPrimary, fontSize: 12),
            decoration: InputDecoration(
              filled: true,
              fillColor: _bgCard,
              hintText: '粘贴 SRT / WebVTT / ASS 边车内容…',
              hintStyle: const TextStyle(color: _textMuted),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
                borderSide: const BorderSide(color: _borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
                borderSide: const BorderSide(color: _borderColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MergeSemantics(
                child: Semantics(
                  button: true,
                  enabled: true,
                  child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: FilledButton(
                  key: CaptionSidecarImportMergeStrip.runButtonKey,
                  onPressed: _runMergePlan,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    backgroundColor: _accent,
                    foregroundColor: _onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                  ),
                  child: const Text('生成合并预案'),
                ),
              ),
                ),
              ),
              MergeSemantics(
                child: Semantics(
                  button: true,
                  enabled: canApply,
                  child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: FilledButton(
                  key: CaptionSidecarImportMergeStrip.applyButtonKey,
                  onPressed: canApply
                      ? () => widget.onApplyMergePlan!(plan)
                      : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    backgroundColor: _accentReady,
                    foregroundColor: _onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                  ),
                  child: const Text('确认合并至工程'),
                ),
              ),
                ),
              ),
              MergeSemantics(
                child: Semantics(
                  button: true,
                  enabled: true,
                  child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: OutlinedButton(
                  key: CaptionSidecarImportMergeStrip.clearButtonKey,
                  onPressed: _clearDraft,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    backgroundColor: _bgCard,
                    foregroundColor: _textPrimary,
                    side: const BorderSide(color: _borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                  ),
                  child: const Text('清空输入'),
                ),
              ),
                ),
              ),
              if (plan != null)
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: OutlinedButton(
                    key: CaptionSidecarImportMergeStrip.copySummaryButtonKey,
                    onPressed: () => _copySummary(plan),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      backgroundColor: _bgRaised,
                      foregroundColor: _textPrimary,
                      side: const BorderSide(color: _borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                    ),
                    child: const Text('复制预案摘要'),
                  ),
                ),
                  ),
                ),
              if (plan != null && _copiedSummary)
                Semantics(
                  liveRegion: true,
                  child: Container(
                  key: CaptionSidecarImportMergeStrip.copiedBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _accentReady.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: _accentReady.withValues(alpha: 0.5),
                    ),
                  ),
                  child: const Text(
                    '已复制合并预案摘要',
                    style: TextStyle(
                      color: _accentReady,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ),
            ],
          ),
          if (_emptyHint != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                _emptyHint!,
                style: const TextStyle(color: _accentWarn, fontSize: 12),
              ),
            ),
          ],
          if (plan != null) ...[
            const SizedBox(height: 12),
            Container(
              key: CaptionSidecarImportMergeStrip.planCardKey,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius + 2,
                ),
                border: Border.all(
                  color: plan.ok ? _accentReady : _accentBlocked,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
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
                      Text(
                        '${_formatLabel(plan.format)} · ${_modeLabel(plan.mode)}',
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 12,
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
                        key: CaptionSidecarImportMergeStrip.countImportedKey,
                        label: '新增 ${plan.importedCueIds.length}',
                        accent: _accentReady,
                      ),
                      _buildStatChip(
                        key: CaptionSidecarImportMergeStrip.countPreservedKey,
                        label: '保留手改 ${plan.preservedManualCueIds.length}',
                        accent: _textPrimary,
                      ),
                      _buildStatChip(
                        key: CaptionSidecarImportMergeStrip.countSkippedKey,
                        label: '跳过冲突 ${plan.skippedCueIds.length}',
                        accent: _accentWarn,
                      ),
                      _buildStatChip(
                        key: CaptionSidecarImportMergeStrip.countDroppedKey,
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
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildToggleButton(
                        key: CaptionSidecarImportMergeStrip.filterAllKey,
                        label: '全部问题 ($totalIssueCount)',
                        selected: _issueFilter == _MergeIssueFilter.all,
                        onPressed: () {
                          setState(() {
                            _issueFilter = _MergeIssueFilter.all;
                            _copiedSummary = false;
                          });
                        },
                      ),
                      _buildToggleButton(
                        key: CaptionSidecarImportMergeStrip.filterBlockingKey,
                        label: '仅阻断 ($blockingCount)',
                        selected: _issueFilter == _MergeIssueFilter.blocking,
                        onPressed: () {
                          setState(() {
                            _issueFilter = _MergeIssueFilter.blocking;
                            _copiedSummary = false;
                          });
                        },
                      ),
                      _buildToggleButton(
                        key: CaptionSidecarImportMergeStrip.filterWarningsKey,
                        label: '仅告警 ($warningCount)',
                        selected: _issueFilter == _MergeIssueFilter.warnings,
                        onPressed: () {
                          setState(() {
                            _issueFilter = _MergeIssueFilter.warnings;
                            _copiedSummary = false;
                          });
                        },
                      ),
                    ],
                  ),
                  if (showFilterEmpty) ...[
                    const SizedBox(height: 10),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: CaptionSidecarImportMergeStrip.filterEmptyKey,
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _bgRaised,
                          borderRadius: BorderRadius.circular(
                            EditingBayTokens.cardRadius,
                          ),
                          border: Border.all(color: _borderColor),
                        ),
                        child: const Text(
                          '当前筛选条件下无匹配阻断或合并告警。',
                          style: TextStyle(color: _textMuted, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                  if (showWarnings) ...[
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
                  if (showBlocking) ...[
                    const SizedBox(height: 10),
                    Column(
                      key: CaptionSidecarImportMergeStrip.blockingListKey,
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
      ),
    );
  }
}
