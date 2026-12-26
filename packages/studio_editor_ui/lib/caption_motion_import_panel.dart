/// CapCut-aligned inline caption motion presets and external SRT/VTT/ASS
/// sidecar import + ASR-safe merge panel (Slice C3).
///
/// Web-safe: relies only on `material_ui`, `EditingBayTokens`, and pure-Dart
/// `studio_document` APIs. Never burns captions into MP4 or preview frames.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

/// Inline CapCut-style panel for per-cue dynamic caption motion presets
/// (`SetCaptionMotion`) and external SRT/VTT/ASS import + ASR-safe merge
/// (`planCaptionSidecarImportMerge` + `SetCaptions`).
class CaptionMotionImportPanel extends StatefulWidget {
  const CaptionMotionImportPanel({
    super.key,
    required this.controller,
    this.assFontPolicy,
  });

  final ProfessionalWorkbenchController controller;
  final doc.AssFontLayoutPolicy? assFontPolicy;

  static const Key statusBadgeKey = Key('c3-motion-import-status-badge');
  static const Key emptyCardKey = Key('c3-motion-import-empty-card');
  static const Key copySummaryButtonKey = Key('c3-motion-import-copy-summary');
  static const Key copiedBadgeKey = Key('c3-motion-import-copied-badge');

  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyNoBurnIn=true',
    'asrNeverOverwritesManualEdits=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'sixPlatformHardwareVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  static String buildDeterministicMotionImportSummary({
    required int cueCount,
    required String? selectedCueId,
    required bool hasMotion,
    required doc.CaptionFormat importFormat,
    required doc.CaptionSidecarImportMergeMode mergeMode,
    required int manualProtectedCount,
    required bool motionIsError,
    required bool importIsError,
  }) {
    final buffer = StringBuffer()
      ..writeln('panel=CaptionMotionImportPanel')
      ..writeln('cueCount=$cueCount')
      ..writeln('selectedCueId=${selectedCueId ?? "none"}')
      ..writeln('hasMotion=$hasMotion')
      ..writeln('importFormat=${importFormat.name}')
      ..writeln('mergeMode=${mergeMode.name}')
      ..writeln('manualProtectedCount=$manualProtectedCount')
      ..writeln('motionIsError=$motionIsError')
      ..writeln('importIsError=$importIsError');
    for (final lock in permanentHonestyLocks) {
      buffer.writeln(lock);
    }
    return buffer.toString().trimRight();
  }

  @override
  State<CaptionMotionImportPanel> createState() =>
      _CaptionMotionImportPanelState();
}

class _CaptionMotionImportPanelState extends State<CaptionMotionImportPanel> {
  final TextEditingController _importController = TextEditingController();
  String? _selectedCueId;
  doc.CaptionFormat _importFormat = doc.CaptionFormat.srt;
  doc.CaptionSidecarImportMergeMode _mergeMode =
      doc.CaptionSidecarImportMergeMode.replaceUnlocked;
  String? _motionStatus;
  bool _motionIsError = false;
  String? _importStatus;
  bool _importIsError = false;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onSessionChanged);
    _importController.addListener(_onImportDraftChanged);
  }

  @override
  void didUpdateWidget(covariant CaptionMotionImportPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onSessionChanged);
      widget.controller.session.addListener(_onSessionChanged);
      _selectedCueId = null;
      _motionStatus = null;
      _motionIsError = false;
      _importStatus = null;
      _importIsError = false;
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    _importController.removeListener(_onImportDraftChanged);
    _importController.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    // Preserve unsaved import draft across playhead scrub/step notifications.
    if (mounted) {
      setState(() {
        _copiedSummary = false;
      });
    }
  }

  void _onImportDraftChanged() {
    if (mounted) {
      setState(() {
        _copiedSummary = false;
      });
    }
  }

  List<doc.CaptionCue> _readCues(doc.ProjectDocument document) {
    final raw = (document.toJson()['captions'] as List?) ?? const <dynamic>[];
    return [
      for (final item in raw)
        doc.CaptionCue.fromProjectJson(item as Map<String, dynamic>),
    ];
  }

  String? _resolveSelectedCueId(List<doc.CaptionCue> cues) {
    if (cues.isEmpty) return null;
    if (_selectedCueId != null && cues.any((c) => c.id == _selectedCueId)) {
      return _selectedCueId;
    }
    return cues.first.id;
  }

  void _applyMotion(String cueId, doc.CaptionMotionSpec? spec, String label) {
    final okMsg = spec == null ? '已清除字幕 $cueId 动效' : '已应用「$label」至 $cueId';
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptionMotion(captionId: cueId, spec: spec),
      okMessage: okMsg,
      idPrefix: 'c3-motion',
    );
    setState(() {
      _motionStatus = outcome.ok
          ? okMsg
          : '动效写入被拒绝：${outcome.code ?? outcome.message}';
      _motionIsError = !outcome.ok;
      _copiedSummary = false;
    });
  }

  void _applyImportMerge({required bool automatic}) {
    final document = widget.controller.nleDocument;
    final rawText = _importController.text;
    if (rawText.trim().isEmpty) {
      setState(() {
        _importStatus = '请先粘贴 SRT / VTT / ASS 外挂字幕内容';
        _importIsError = true;
        _copiedSummary = false;
      });
      return;
    }
    final plan = doc.planCaptionSidecarImportMerge(
      document,
      _importFormat,
      rawText,
      mode: _mergeMode,
      fontPolicy: widget.assFontPolicy,
    );
    if (!plan.ok || plan.merged == null) {
      final codes = plan.blockingIssues.map((i) => i.code).join(', ');
      setState(() {
        _importStatus = codes.isEmpty
            ? '导入合并被拒绝：CAPTION_IMPORT_MERGE_REFUSED'
            : '导入合并被拒绝：$codes';
        _importIsError = true;
        _copiedSummary = false;
      });
      return;
    }
    final op = automatic
        ? plan.toSetCaptions()
        : doc.SetCaptions(plan.merged!, automatic: false);
    final skipped = plan.skippedCueIds.length;
    final preserved = plan.preservedManualCueIds.length;
    final modeLabel = automatic ? 'ASR 自动安全合并' : '手动导入合并';
    final okMsg =
        '$modeLabel完成：新增 ${plan.importedCueIds.length} 条，保留手改 $preserved 条，跳过冲突 $skipped 条';
    final outcome = widget.controller.applyDocumentEditOperation(
      op,
      okMessage: okMsg,
      idPrefix: automatic ? 'c3-asr-merge' : 'c3-import-merge',
    );
    setState(() {
      _importStatus = outcome.ok
          ? okMsg
          : '字幕写入被拒绝：${outcome.code ?? outcome.message}';
      _importIsError = !outcome.ok;
      _copiedSummary = false;
    });
  }

  Widget _touchChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback? onPressed,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: onPressed != null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: OutlinedButton(
            key: key,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: Color(
                selected
                    ? EditingBayTokens.accent
                    : EditingBayTokens.surfaceRaised,
              ),
              foregroundColor: Color(
                selected
                    ? EditingBayTokens.onAccent
                    : EditingBayTokens.textPrimary,
              ),
              side: BorderSide(
                color: Color(
                  selected
                      ? EditingBayTokens.accent
                      : EditingBayTokens.hairline,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge({required bool isEmpty, required bool hasMotion}) {
    final String label;
    final int tone;
    if (_motionIsError || _importIsError) {
      label = '状态：操作异常';
      tone = EditingBayTokens.statusError;
    } else if (isEmpty) {
      label = '状态：无字幕';
      tone = EditingBayTokens.textSecondary;
    } else if (hasMotion) {
      label = '状态：已设动效';
      tone = EditingBayTokens.statusOk;
    } else {
      label = '状态：待设动效';
      tone = EditingBayTokens.statusInfo;
    }

    return Semantics(
      liveRegion: true,
      label: label,
      child: Container(
        key: CaptionMotionImportPanel.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(EditingBayTokens.surfaceRaised),
          border: Border.all(color: Color(tone)),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: Color(tone),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildCopySummaryControls({
    required List<doc.CaptionCue> cues,
    required String? selectedCueId,
    required bool hasMotion,
  }) {
    final manualProtectedCount = cues
        .where((c) => c.manualFields.isNotEmpty)
        .length;
    final summaryText =
        CaptionMotionImportPanel.buildDeterministicMotionImportSummary(
          cueCount: cues.length,
          selectedCueId: selectedCueId,
          hasMotion: hasMotion,
          importFormat: _importFormat,
          mergeMode: _mergeMode,
          manualProtectedCount: manualProtectedCount,
          motionIsError: _motionIsError,
          importIsError: _importIsError,
        );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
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
              child: OutlinedButton(
                key: CaptionMotionImportPanel.copySummaryButtonKey,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: summaryText));
                  setState(() {
                    _copiedSummary = true;
                  });
                },
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(EditingBayTokens.surfaceRaised),
                  foregroundColor: const Color(EditingBayTokens.textPrimary),
                  side: const BorderSide(
                    color: Color(EditingBayTokens.hairline),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                child: const Text('复制动效/导入摘要'),
              ),
            ),
          ),
        ),
        if (_copiedSummary)
          Semantics(
            liveRegion: true,
            label: '已复制字幕动效与导入摘要',
            child: Container(
              key: CaptionMotionImportPanel.copiedBadgeKey,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                border: Border.all(
                  color: const Color(EditingBayTokens.statusOk),
                ),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
              ),
              child: const Text(
                '已复制',
                style: TextStyle(
                  color: Color(EditingBayTokens.statusOk),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _badge(String text, int tokenColor) {
    final color = Color(tokenColor);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final document = widget.controller.nleDocument;
    final cues = _readCues(document);
    final selectedCueId = _resolveSelectedCueId(cues);
    final motionDoc = doc.readProjectCaptionMotion(document.toJson());
    final currentSpec = selectedCueId == null
        ? null
        : motionDoc.byCaptionId[selectedCueId];

    final draftText = _importController.text;
    final doc.CaptionSidecarImportMergePlan? previewPlan =
        draftText.trim().isEmpty
        ? null
        : doc.planCaptionSidecarImportMerge(
            document,
            _importFormat,
            draftText,
            mode: _mergeMode,
            fontPolicy: widget.assFontPolicy,
          );
    final doc.CaptionSidecarImportReport? inspectReport =
        previewPlan?.importReport;

    return Container(
      key: const Key('caption-motion-import-panel'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '字幕动效与外挂导入 / ASR 安全合并',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _buildStatusBadge(
                isEmpty: cues.isEmpty,
                hasMotion: currentSpec != null,
              ),
              if (cues.isNotEmpty ||
                  draftText.trim().isNotEmpty ||
                  _importStatus != null)
                _buildCopySummaryControls(
                  cues: cues,
                  selectedCueId: selectedCueId,
                  hasMotion: currentSpec != null,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _badge('captionBurnIn == false', EditingBayTokens.statusInfo),
              _badge(
                'arbitraryAssLosslessRoundtrip == false',
                EditingBayTokens.statusWarn,
              ),
              _badge(
                'previewExportConsistent == false',
                EditingBayTokens.statusWarn,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            '1. 剪映式字幕动效预设（入场 / 出场 / 循环 / 卡拉OK）',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          if (cues.isEmpty)
            Container(
              key: CaptionMotionImportPanel.emptyCardKey,
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
              ),
              child: const Text(
                '当前文档暂无字幕条目，可在下方导入外挂字幕。',
                style: TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              ),
            )
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cue in cues)
                  _touchChip(
                    key: Key('c3-cue-chip-${cue.id}'),
                    label:
                        '${cue.id}${cue.manualFields.isNotEmpty ? '（手改锁定）' : ''}',
                    selected: cue.id == selectedCueId,
                    onPressed: () {
                      setState(() {
                        _selectedCueId = cue.id;
                        _copiedSummary = false;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              currentSpec == null
                  ? '当前动效：无（静态外挂）'
                  : '当前动效：入场=${currentSpec.enter.preset} · 出场=${currentSpec.exit.preset} · 循环=${currentSpec.loop.preset} · 高亮=${currentSpec.wordHighlight.mode}',
              key: const Key('c3-motion-summary'),
              style: const TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _touchChip(
                  key: const Key('c3_motion_preset_fade_in'),
                  label: '渐显入场',
                  selected: currentSpec?.enter.preset == 'fadeIn',
                  onPressed: selectedCueId == null
                      ? null
                      : () => _applyMotion(
                          selectedCueId,
                          (currentSpec ?? doc.CaptionMotionSpec()).copyWith(
                            enter: doc.CaptionMotionEnter(
                              preset: 'fadeIn',
                              durationMs: 300,
                              easing: 'easeOut',
                            ),
                          ),
                          '渐显入场',
                        ),
                ),
                _touchChip(
                  key: const Key('c3_motion_preset_slide_up'),
                  label: '上滑入场',
                  selected: currentSpec?.enter.preset == 'slideIn',
                  onPressed: selectedCueId == null
                      ? null
                      : () => _applyMotion(
                          selectedCueId,
                          (currentSpec ?? doc.CaptionMotionSpec()).copyWith(
                            enter: doc.CaptionMotionEnter(
                              preset: 'slideIn',
                              durationMs: 350,
                              direction: 'up',
                              easing: 'easeOut',
                            ),
                          ),
                          '上滑入场',
                        ),
                ),
                _touchChip(
                  key: const Key('c3_motion_preset_fade_out'),
                  label: '渐隐出场',
                  selected: currentSpec?.exit.preset == 'fadeOut',
                  onPressed: selectedCueId == null
                      ? null
                      : () => _applyMotion(
                          selectedCueId,
                          (currentSpec ?? doc.CaptionMotionSpec()).copyWith(
                            exit: doc.CaptionMotionExit(
                              preset: 'fadeOut',
                              durationMs: 250,
                              easing: 'easeIn',
                            ),
                          ),
                          '渐隐出场',
                        ),
                ),
                _touchChip(
                  key: const Key('c3_motion_preset_karaoke'),
                  label: '卡拉OK高亮',
                  selected: currentSpec?.wordHighlight.mode == 'karaoke',
                  onPressed: selectedCueId == null
                      ? null
                      : () => _applyMotion(
                          selectedCueId,
                          (currentSpec ?? doc.CaptionMotionSpec()).copyWith(
                            wordHighlight: doc.CaptionWordHighlight(
                              mode: 'karaoke',
                            ),
                          ),
                          '卡拉OK高亮',
                        ),
                ),
                _touchChip(
                  key: const Key('c3_motion_clear'),
                  label: '清除动效',
                  selected: currentSpec == null,
                  onPressed: selectedCueId == null
                      ? null
                      : () => _applyMotion(selectedCueId, null, '清除字幕动效'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          _badge(
            '格式降级提示：SRT/VTT 导出会触发 CAPTION_MOTION_DROPPED_FOR_FORMAT，仅动效 ASS 外挂保留且绝不烧录进 MP4/预览',
            EditingBayTokens.statusInfo,
          ),
          if (_motionStatus != null) ...[
            const SizedBox(height: 6),
            Text(
              _motionStatus!,
              key: const Key('c3-motion-status'),
              style: TextStyle(
                color: Color(
                  _motionIsError
                      ? EditingBayTokens.statusError
                      : EditingBayTokens.statusOk,
                ),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            '2. 外部 SRT / VTT / ASS 导入与 ASR 安全合并',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                key: const Key('c3_format_srt'),
                label: 'SRT',
                selected: _importFormat == doc.CaptionFormat.srt,
                onPressed: () => setState(() {
                  _importFormat = doc.CaptionFormat.srt;
                  _copiedSummary = false;
                }),
              ),
              _touchChip(
                key: const Key('c3_format_vtt'),
                label: 'WebVTT',
                selected: _importFormat == doc.CaptionFormat.vtt,
                onPressed: () => setState(() {
                  _importFormat = doc.CaptionFormat.vtt;
                  _copiedSummary = false;
                }),
              ),
              _touchChip(
                key: const Key('c3_format_ass'),
                label: 'ASS',
                selected: _importFormat == doc.CaptionFormat.ass,
                onPressed: () => setState(() {
                  _importFormat = doc.CaptionFormat.ass;
                  _copiedSummary = false;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                key: const Key('c3_mode_replace_unlocked'),
                label: '替换未手改',
                selected:
                    _mergeMode ==
                    doc.CaptionSidecarImportMergeMode.replaceUnlocked,
                onPressed: () => setState(() {
                  _mergeMode =
                      doc.CaptionSidecarImportMergeMode.replaceUnlocked;
                  _copiedSummary = false;
                }),
              ),
              _touchChip(
                key: const Key('c3_mode_append'),
                label: '仅追加无重叠',
                selected:
                    _mergeMode ==
                    doc.CaptionSidecarImportMergeMode.appendNonOverlapping,
                onPressed: () => setState(() {
                  _mergeMode =
                      doc.CaptionSidecarImportMergeMode.appendNonOverlapping;
                  _copiedSummary = false;
                }),
              ),
              _touchChip(
                key: const Key('c3_mode_strict'),
                label: '严格零重叠',
                selected:
                    _mergeMode ==
                    doc.CaptionSidecarImportMergeMode.strictNonOverlapping,
                onPressed: () => setState(() {
                  _mergeMode =
                      doc.CaptionSidecarImportMergeMode.strictNonOverlapping;
                  _copiedSummary = false;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('c3_import_text_field'),
            controller: _importController,
            maxLines: 5,
            minLines: 3,
            style: const TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 12,
            ),
            decoration: const InputDecoration(
              hintText: '在此粘贴 SRT / WebVTT / ASS 外挂字幕文本（播放头步进不会清空未提交草稿）',
              hintStyle: TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 12,
              ),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          if (inspectReport != null && previewPlan != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _badge(
                  '可导入 ${previewPlan.importedCueIds.length} 条',
                  previewPlan.ok
                      ? EditingBayTokens.statusOk
                      : EditingBayTokens.statusError,
                ),
                _badge(
                  '保护手改 ${previewPlan.preservedManualCueIds.length} 条',
                  EditingBayTokens.statusInfo,
                ),
                if (previewPlan.skippedCueIds.isNotEmpty)
                  _badge(
                    '跳过冲突 ${previewPlan.skippedCueIds.length} 条',
                    EditingBayTokens.statusWarn,
                  ),
                if (inspectReport.hasRtl)
                  _badge('含 RTL', EditingBayTokens.statusInfo),
                if (inspectReport.hasEmoji)
                  _badge('含 Emoji', EditingBayTokens.statusInfo),
                if (inspectReport.hasMultiline)
                  _badge('含多行', EditingBayTokens.statusInfo),
                for (final issue in previewPlan.blockingIssues)
                  _badge('阻塞：${issue.code}', EditingBayTokens.statusError),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                key: const Key('c3_import_apply_manual'),
                label: '手动导入合并',
                selected: true,
                onPressed: () => _applyImportMerge(automatic: false),
              ),
              _touchChip(
                key: const Key('c3_import_apply_asr'),
                label: 'ASR 安全合并',
                selected: false,
                onPressed: () => _applyImportMerge(automatic: true),
              ),
            ],
          ),
          if (_importStatus != null) ...[
            const SizedBox(height: 6),
            Text(
              _importStatus!,
              key: const Key('c3-import-status'),
              style: TextStyle(
                color: Color(
                  _importIsError
                      ? EditingBayTokens.statusError
                      : EditingBayTokens.statusOk,
                ),
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
