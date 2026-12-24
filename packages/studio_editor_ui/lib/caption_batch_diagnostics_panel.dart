/// Slice C2 (2026-12-25): CapCut-style batch caption list editor, I-010
/// diagnostics strip, and in-memory read-only SRT/VTT/ASS sidecar export
/// preview panel.
///
/// Web-safe pure Flutter/Dart using material_ui and EditingBayTokens only:
/// no host file I/O, no modal dialogs, no hardcoded hex colors, and no wall-clock
/// or async timer dependencies.
///
/// Never burns subtitles into MP4 or preview frames (`styleEffectId` stays
/// `null`). Preserves ASR manual-edit protection (`MANUAL_FIELD_LOCKED`) and
/// `CaptionStore` fail-closed admission.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;

/// Supported sidecar export preview modes.
enum CaptionSidecarPreviewMode {
  srt('SRT', doc.CaptionFormat.srt, false),
  vtt('VTT', doc.CaptionFormat.vtt, false),
  assStatic('ASS 静态', doc.CaptionFormat.ass, false),
  assAnimated('ASS 动效', doc.CaptionFormat.ass, true);

  const CaptionSidecarPreviewMode(this.label, this.format, this.includeMotion);

  final String label;
  final doc.CaptionFormat format;
  final bool includeMotion;
}

/// CapCut-aligned batch caption editor + I-010 diagnostics + sidecar export
/// preview backed directly by `controller.nleDocument`.
class CaptionBatchDiagnosticsPanel extends StatefulWidget {
  const CaptionBatchDiagnosticsPanel({
    super.key,
    required this.controller,
    this.assFontPolicy,
    this.diagnosticCuesOverride,
  });

  final ProfessionalWorkbenchController controller;
  final doc.AssFontLayoutPolicy? assFontPolicy;

  /// Optional non-destructive cue list override for overlap diagnostics badge
  /// rendering without weakening [doc.CaptionStore]'s fail-closed admission.
  final List<doc.CaptionCue>? diagnosticCuesOverride;

  @override
  State<CaptionBatchDiagnosticsPanel> createState() =>
      _CaptionBatchDiagnosticsPanelState();
}

class _CaptionBatchDiagnosticsPanelState
    extends State<CaptionBatchDiagnosticsPanel> {
  final TextEditingController _textController = TextEditingController();
  String? _selectedCueId;
  String? _lastSyncedCueText;
  CaptionSidecarPreviewMode _previewMode = CaptionSidecarPreviewMode.srt;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onControllerChanged);
    _syncSelectionFromDocument();
  }

  @override
  void didUpdateWidget(covariant CaptionBatchDiagnosticsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onControllerChanged);
      widget.controller.session.addListener(_onControllerChanged);
      _syncSelectionFromDocument();
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onControllerChanged);
    _textController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(_syncSelectionFromDocument);
  }

  List<doc.CaptionCue> _readCues(Map<String, dynamic> docJson) {
    final rawList = (docJson['captions'] as List?) ?? const <Object?>[];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(doc.CaptionCue.fromProjectJson)
        .toList(growable: false);
  }

  void _syncSelectionFromDocument() {
    final cues = _readCues(widget.controller.nleDocument.toJson());
    if (cues.isEmpty) {
      _selectedCueId = null;
      _lastSyncedCueText = null;
      _textController.text = '';
      return;
    }
    final existing = cues.where((c) => c.id == _selectedCueId).toList();
    final target = existing.isNotEmpty ? existing.first : cues.first;
    final selectionChanged = target.id != _selectedCueId;
    final savedTextChanged = target.text != _lastSyncedCueText;
    _selectedCueId = target.id;
    _lastSyncedCueText = target.text;
    if (selectionChanged || savedTextChanged) {
      _textController.text = target.text;
    }
  }

  void _selectCue(doc.CaptionCue cue) {
    setState(() {
      _selectedCueId = cue.id;
      _lastSyncedCueText = cue.text;
      _textController.text = cue.text;
      _statusMessage = null;
      _statusIsError = false;
    });
  }

  void _saveManualEdit(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) return;
    final nextText = _textController.text;
    final updated = <doc.CaptionCue>[
      for (final cue in cues)
        if (cue.id == targetId)
          cue.editText(nextText, automatic: false)
        else
          cue,
    ];
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(updated), automatic: false),
      okMessage: '已保存字幕手改（$targetId）',
      idPrefix: 'caption_batch_manual',
    );
    setState(() {
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _simulateAsrRerun(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) return;
    final proposed = <doc.CaptionCue>[
      for (final cue in cues)
        if (cue.id == targetId)
          doc.CaptionCue(
            cue.id,
            cue.range,
            'ASR 自动识别文本',
            language: cue.language,
            manualFields: cue.manualFields,
            anchorKind: cue.anchorKind,
            anchorClipId: cue.anchorClipId,
            anchorRange: cue.anchorRange,
          )
        else
          cue,
    ];
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(proposed), automatic: true),
      okMessage: 'ASR 自动重跑已更新未手改条目（$targetId）',
      idPrefix: 'caption_batch_asr',
    );
    setState(() {
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: 已保护手改字幕，拒绝 ASR 覆盖';
      _statusIsError = !outcome.ok;
    });
  }

  void _undo() {
    widget.controller.session.undo();
    setState(() {
      _syncSelectionFromDocument();
      _statusMessage = '已撤销一步';
      _statusIsError = false;
    });
  }

  void _redo() {
    widget.controller.session.redo();
    setState(() {
      _syncSelectionFromDocument();
      _statusMessage = '已重做一步';
      _statusIsError = false;
    });
  }

  ({int num, int den}) _readSequenceFrameRate(Map<String, dynamic> docJson) {
    final sequences = (docJson['sequences'] as List?) ?? const <Object?>[];
    if (sequences.isEmpty || sequences.first is! Map) {
      return (num: 30, den: 1);
    }
    final seq = sequences.first as Map;
    final fr = seq['frameRate'];
    if (fr is Map) {
      final n = fr['n'] ?? fr['num'];
      final d = fr['d'] ?? fr['den'];
      final nInt = n is int ? n : int.tryParse('$n') ?? 30;
      final dInt = d is int ? d : int.tryParse('$d') ?? 1;
      if (nInt > 0 && dInt > 0) {
        return (num: nInt, den: dInt);
      }
    }
    return (num: 30, den: 1);
  }

  bool _allStylesZeroBurnIn(Map<String, dynamic> docJson) {
    final cues = _readCues(docJson);
    for (final cue in cues) {
      final style = doc.readProjectCaptionStyle(docJson, cue.id);
      if (style != null && style['styleEffectId'] != null) {
        return false;
      }
    }
    return true;
  }

  ({doc.CaptionExport? export, String? errorCode}) _computeSidecarPreview(
    doc.ProjectDocument document,
  ) {
    try {
      final result = doc.exportCaptionSidecar(
        document,
        _previewMode.format,
        fontPolicy: widget.assFontPolicy,
        includeMotion: _previewMode.includeMotion,
      );
      return (export: result, errorCode: null);
    } on StudioException catch (e) {
      return (export: null, errorCode: e.code);
    }
  }

  String _formatRationalTime(doc.Q q) {
    final totalMs = ((q.n * BigInt.from(1000)) ~/ q.d).toInt();
    final safeMs = totalMs < 0 ? 0 : totalMs;
    final minutes = safeMs ~/ 60000;
    final seconds = (safeMs % 60000) ~/ 1000;
    final ms = safeMs % 1000;
    final mStr = minutes.toString().padLeft(2, '0');
    final sStr = seconds.toString().padLeft(2, '0');
    final msStr = ms.toString().padLeft(3, '0');
    return '$mStr:$sStr.$msStr';
  }

  Widget _buildDiagBadge({
    required Key key,
    required String label,
    required int colorHex,
  }) {
    final color = Color(colorHex);
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    bool primary = false,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: _kMinTouch,
        minHeight: _kMinTouch,
      ),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(_kMinTouch, _kMinTouch),
          backgroundColor: primary
              ? const Color(EditingBayTokens.accent)
              : const Color(EditingBayTokens.surfaceRaised),
          foregroundColor: primary
              ? const Color(EditingBayTokens.onAccent)
              : const Color(EditingBayTokens.textPrimary),
          side: BorderSide(
            color: primary
                ? const Color(EditingBayTokens.accent)
                : const Color(EditingBayTokens.hairline),
          ),
        ),
        child: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final document = widget.controller.nleDocument;
    final docJson = document.toJson();
    final cues = _readCues(docJson);
    final overlaps = doc.diagnoseCaptionOverlaps(widget.diagnosticCuesOverride ?? cues);
    final fps = _readSequenceFrameRate(docJson);
    final zeroBurnIn = _allStylesZeroBurnIn(docJson);
    final preview = _computeSidecarPreview(document);
    final warningLines = preview.export == null
        ? const <String>[]
        : doc.describeCaptionSidecarWarnings(preview.export!.warnings);

    final styleDiagColor = preview.errorCode != null
        ? EditingBayTokens.statusError
        : (warningLines.isNotEmpty
              ? EditingBayTokens.statusWarn
              : EditingBayTokens.statusOk);
    final styleDiagLabel = preview.errorCode != null
        ? '导出阻断: ${preview.errorCode}'
        : (warningLines.isNotEmpty
              ? '样式/格式告警: ${warningLines.length} 项'
              : '样式与字体无告警');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '字幕批量编辑 · I-010 诊断与旁挂导出预览',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          // Section 2: I-010 Diagnostics Strip
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildDiagBadge(
                key: const Key('caption-diag-overlap'),
                label: overlaps.isEmpty
                    ? '无时间重叠'
                    : '发现 ${overlaps.length} 处重叠',
                colorHex: overlaps.isEmpty
                    ? EditingBayTokens.statusOk
                    : EditingBayTokens.statusWarn,
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-fps'),
                label: '${fps.num}/${fps.den} fps · Q精确',
                colorHex: EditingBayTokens.statusInfo,
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-style'),
                label: styleDiagLabel,
                colorHex: styleDiagColor,
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-burnin'),
                label: zeroBurnIn ? '独立旁挂 · 零烧录' : '检测到异常烧录标记',
                colorHex: zeroBurnIn
                    ? EditingBayTokens.statusOk
                    : EditingBayTokens.statusError,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Section 1: CapCut Batch Caption List
          if (cues.isEmpty)
            const Text(
              '当前工程暂无字幕条目。',
              style: TextStyle(color: Color(EditingBayTokens.textSecondary)),
            )
          else ...[
            for (final cue in cues)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  key: Key('caption-batch-row-${cue.id}'),
                  onTap: () => _selectCue(cue),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: _kMinTouch,
                      minHeight: _kMinTouch,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surfaceRaised),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: cue.id == _selectedCueId
                              ? const Color(EditingBayTokens.accent)
                              : const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${cue.id} · ${_formatRationalTime(cue.range.start)} – ${_formatRationalTime(cue.range.end)}',
                                style: const TextStyle(
                                  color: Color(EditingBayTokens.textSecondary),
                                  fontSize: 12,
                                ),
                              ),
                              if (cue.manualFields.isNotEmpty)
                                Text(
                                  '已手改: ${(cue.manualFields.toList()..sort()).join(',')}',
                                  style: const TextStyle(
                                    color: Color(EditingBayTokens.statusInfo),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            cue.text,
                            style: const TextStyle(
                              color: Color(EditingBayTokens.textPrimary),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('caption-batch-text-field'),
              controller: _textController,
              maxLines: 3,
              minLines: 2,
              style: const TextStyle(
                color: Color(EditingBayTokens.textPrimary),
              ),
              decoration: const InputDecoration(
                labelText: '编辑选中字幕正文（保留 Emoji / RTL / 换行）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildActionButton(
                  key: const Key('caption-batch-save-manual'),
                  label: '保存手改',
                  primary: true,
                  onPressed: () => _saveManualEdit(cues),
                ),
                _buildActionButton(
                  key: const Key('caption-batch-asr-rerun'),
                  label: '模拟 ASR 重跑',
                  onPressed: () => _simulateAsrRerun(cues),
                ),
                _buildActionButton(
                  key: const Key('caption-batch-undo'),
                  label: '撤销',
                  onPressed: widget.controller.session.canUndo ? _undo : null,
                ),
                _buildActionButton(
                  key: const Key('caption-batch-redo'),
                  label: '重做',
                  onPressed: widget.controller.session.canRedo ? _redo : null,
                ),
              ],
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('caption-batch-status-banner'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: Color(
                    _statusIsError
                        ? EditingBayTokens.statusError
                        : EditingBayTokens.statusOk,
                  ),
                ),
              ),
              child: Text(
                _statusMessage!,
                style: TextStyle(
                  color: Color(
                    _statusIsError
                        ? EditingBayTokens.statusError
                        : EditingBayTokens.statusOk,
                  ),
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Section 3: SRT / VTT / ASS Sidecar Export Preview
          const Text(
            '旁挂字幕导出只读预览（纯内存 · 零烧录）',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in CaptionSidecarPreviewMode.values)
                _buildActionButton(
                  key: Key(switch (mode) {
                    CaptionSidecarPreviewMode.srt => 'caption-export-chip-srt',
                    CaptionSidecarPreviewMode.vtt => 'caption-export-chip-vtt',
                    CaptionSidecarPreviewMode.assStatic =>
                      'caption-export-chip-ass-static',
                    CaptionSidecarPreviewMode.assAnimated =>
                      'caption-export-chip-ass-animated',
                  }),
                  label: mode.label,
                  primary: _previewMode == mode,
                  onPressed: () => setState(() => _previewMode = mode),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (preview.errorCode != null)
            Container(
              key: const Key('caption-batch-export-error'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: const Color(EditingBayTokens.statusError),
                ),
              ),
              child: Text(
                '无法导出 ${_previewMode.label}：${preview.errorCode}（需显式配置 AssFontLayoutPolicy）',
                style: const TextStyle(
                  color: Color(EditingBayTokens.statusError),
                  fontSize: 12,
                ),
              ),
            )
          else ...[
            if (warningLines.isNotEmpty)
              Container(
                key: const Key('caption-batch-export-warnings'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surfaceRaised),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusWarn),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in warningLines)
                      Text(
                        '• $line',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusWarn),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            Container(
              key: const Key('caption-batch-export-preview'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
              ),
              child: Text(
                preview.export?.text ?? '',
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
