/// CapCut-aligned inline caption motion presets and external SRT/VTT/ASS
/// sidecar import + ASR-safe merge panel (Slice C3).
///
/// Web-safe: relies only on `material_ui`, `EditingBayTokens`, and pure-Dart
/// `studio_document` APIs. Never burns captions into MP4 or preview frames.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'caption_bilingual_motion_i18n.dart';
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
  static const Key honestyBadgesLtrKey = Key('c44-motion-honesty-ltr');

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
  String Function(CaptionBilingualMotionStrings)? _motionStatusBuilder;
  bool _motionIsError = false;
  String Function(CaptionBilingualMotionStrings)? _importStatusBuilder;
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
      _motionStatusBuilder = null;
      _motionIsError = false;
      _importStatusBuilder = null;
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

  void _applyMotion(
    String cueId,
    doc.CaptionMotionSpec? spec,
    String presetId,
  ) {
    final zh = CaptionBilingualMotionStrings.forLocale(StudioUiLocale.zhHans);
    final okMsg = spec == null
        ? zh.motionClearedStatus(cueId)
        : zh.motionAppliedStatus(cueId, presetId);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptionMotion(captionId: cueId, spec: spec),
      okMessage: okMsg,
      idPrefix: 'c3-motion',
    );
    final detail = outcome.code ?? outcome.message;
    setState(() {
      _motionStatusBuilder = outcome.ok
          ? (s) => spec == null
                ? s.motionClearedStatus(cueId)
                : s.motionAppliedStatus(cueId, presetId)
          : (s) => s.motionRejectedStatus(detail);
      _motionIsError = !outcome.ok;
      _copiedSummary = false;
    });
  }

  void _applyImportMerge({required bool automatic}) {
    final document = widget.controller.nleDocument;
    final rawText = _importController.text;
    if (rawText.trim().isEmpty) {
      setState(() {
        _importStatusBuilder = (s) => s.importEmptyError;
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
      final resolvedCodes = codes.isEmpty
          ? 'CAPTION_IMPORT_MERGE_REFUSED'
          : codes;
      setState(() {
        _importStatusBuilder = (s) => s.importMergeRefused(resolvedCodes);
        _importIsError = true;
        _copiedSummary = false;
      });
      return;
    }
    final op = automatic
        ? plan.toSetCaptions()
        : doc.SetCaptions(plan.merged!, automatic: false);
    final imported = plan.importedCueIds.length;
    final skipped = plan.skippedCueIds.length;
    final preserved = plan.preservedManualCueIds.length;
    final zh = CaptionBilingualMotionStrings.forLocale(StudioUiLocale.zhHans);
    final okMsg = zh.importCompletedStatus(
      automatic: automatic,
      imported: imported,
      preserved: preserved,
      skipped: skipped,
    );
    final outcome = widget.controller.applyDocumentEditOperation(
      op,
      okMessage: okMsg,
      idPrefix: automatic ? 'c3-asr-merge' : 'c3-import-merge',
    );
    final detail = outcome.code ?? outcome.message;
    setState(() {
      _importStatusBuilder = outcome.ok
          ? (s) => s.importCompletedStatus(
              automatic: automatic,
              imported: imported,
              preserved: preserved,
              skipped: skipped,
            )
          : (s) => s.importWriteRefused(detail);
      _importIsError = !outcome.ok;
      _copiedSummary = false;
    });
  }

  Widget _touchChip({
    required EditingBayPalette palette,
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
                    ? palette.accent
                    : palette.surfaceRaised,
              ),
              foregroundColor: Color(
                selected
                    ? palette.onAccent
                    : palette.textPrimary,
              ),
              side: BorderSide(
                color: Color(
                  selected
                      ? palette.accent
                      : palette.hairline,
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

  Widget _buildStatusBadge({
    required EditingBayPalette palette,
    required CaptionBilingualMotionStrings strings,
    required bool isEmpty,
    required bool hasMotion,
  }) {
    final String label;
    final int tone;
    if (_motionIsError || _importIsError) {
      label = strings.motionStatusError;
      tone = palette.statusError;
    } else if (isEmpty) {
      label = strings.motionStatusEmpty;
      tone = palette.textSecondary;
    } else if (hasMotion) {
      label = strings.motionStatusApplied;
      tone = palette.statusOk;
    } else {
      label = strings.motionStatusPending;
      tone = palette.statusInfo;
    }

    return Semantics(
      liveRegion: true,
      label: label,
      child: Container(
        key: CaptionMotionImportPanel.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Color(palette.surfaceRaised),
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
    required EditingBayPalette palette,
    required CaptionBilingualMotionStrings strings,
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
                  backgroundColor: Color(palette.surfaceRaised),
                  foregroundColor: Color(palette.textPrimary),
                  side: BorderSide(
                    color: Color(palette.hairline),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                child: Text(strings.copyMotionSummaryButton),
              ),
            ),
          ),
        ),
        if (_copiedSummary)
          Semantics(
            liveRegion: true,
            label: strings.copiedMotionSummarySemantic,
            child: Container(
              key: CaptionMotionImportPanel.copiedBadgeKey,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                border: Border.all(
                  color: Color(palette.statusOk),
                ),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
              ),
              child: Text(
                strings.copiedBadge,
                style: TextStyle(
                  color: Color(palette.statusOk),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _badge(EditingBayPalette palette, String text, int tokenColor) {
    final color = Color(tokenColor);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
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
    final palette = EditingBayPalette.of(context);
    final strings = CaptionBilingualMotionStrings.of(context);
    final motionStatusText = _motionStatusBuilder?.call(strings);
    final importStatusText = _importStatusBuilder?.call(strings);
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
        color: Color(palette.surface),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                strings.motionTitle,
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _buildStatusBadge(
                palette: palette,
                strings: strings,
                isEmpty: cues.isEmpty,
                hasMotion: currentSpec != null,
              ),
              if (cues.isNotEmpty ||
                  draftText.trim().isNotEmpty ||
                  _importStatusBuilder != null)
                _buildCopySummaryControls(
                  palette: palette,
                  strings: strings,
                  cues: cues,
                  selectedCueId: selectedCueId,
                  hasMotion: currentSpec != null,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            key: CaptionMotionImportPanel.honestyBadgesLtrKey,
            textDirection: TextDirection.ltr,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _badge(palette, 'captionBurnIn == false', palette.statusInfo),
                _badge(
                  palette,
                  'arbitraryAssLosslessRoundtrip == false',
                  palette.statusWarn,
                ),
                _badge(
                  palette,
                  'previewExportConsistent == false',
                  palette.statusWarn,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            strings.motionSectionHeading,
            style: TextStyle(
              color: Color(palette.textPrimary),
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
                color: Color(palette.surfaceRaised),
                border: Border.all(
                  color: Color(palette.hairline),
                ),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
              ),
              child: Text(
                strings.motionEmptyHint,
                style: TextStyle(
                  color: Color(palette.textSecondary),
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
                    palette: palette,
                    key: Key('c3-cue-chip-${cue.id}'),
                    label:
                        '${cue.id}${cue.manualFields.isNotEmpty ? strings.cueChipManualSuffix() : ''}',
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
                  ? strings.motionSummaryNone
                  : strings.motionSummaryActive(
                      enter: currentSpec.enter.preset,
                      exit: currentSpec.exit.preset,
                      loop: currentSpec.loop.preset,
                      highlight: currentSpec.wordHighlight.mode,
                    ),
              key: const Key('c3-motion-summary'),
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _touchChip(
                  palette: palette,
                  key: const Key('c3_motion_preset_fade_in'),
                  label: strings.presetLabel('fade_in'),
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
                          'fade_in',
                        ),
                ),
                _touchChip(
                  palette: palette,
                  key: const Key('c3_motion_preset_slide_up'),
                  label: strings.presetLabel('slide_up'),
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
                          'slide_up',
                        ),
                ),
                _touchChip(
                  palette: palette,
                  key: const Key('c3_motion_preset_fade_out'),
                  label: strings.presetLabel('fade_out'),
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
                          'fade_out',
                        ),
                ),
                _touchChip(
                  palette: palette,
                  key: const Key('c3_motion_preset_karaoke'),
                  label: strings.presetLabel('karaoke'),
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
                          'karaoke',
                        ),
                ),
                _touchChip(
                  palette: palette,
                  key: const Key('c3_motion_clear'),
                  label: strings.presetLabel('clear'),
                  selected: currentSpec == null,
                  onPressed: selectedCueId == null
                      ? null
                      : () => _applyMotion(selectedCueId, null, 'clear'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          _badge(
            palette,
            strings.formatDegradationNotice,
            palette.statusInfo,
          ),
          if (motionStatusText != null) ...[
            const SizedBox(height: 6),
            Text(
              motionStatusText,
              key: const Key('c3-motion-status'),
              style: TextStyle(
                color: Color(
                  _motionIsError
                      ? palette.statusError
                      : palette.statusOk,
                ),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            strings.importSectionHeading,
            style: TextStyle(
              color: Color(palette.textPrimary),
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
                palette: palette,
                key: const Key('c3_format_srt'),
                label: 'SRT',
                selected: _importFormat == doc.CaptionFormat.srt,
                onPressed: () => setState(() {
                  _importFormat = doc.CaptionFormat.srt;
                  _copiedSummary = false;
                }),
              ),
              _touchChip(
                palette: palette,
                key: const Key('c3_format_vtt'),
                label: 'WebVTT',
                selected: _importFormat == doc.CaptionFormat.vtt,
                onPressed: () => setState(() {
                  _importFormat = doc.CaptionFormat.vtt;
                  _copiedSummary = false;
                }),
              ),
              _touchChip(
                palette: palette,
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
                palette: palette,
                key: const Key('c3_mode_replace_unlocked'),
                label: strings.mergeModeReplaceUnlocked,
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
                palette: palette,
                key: const Key('c3_mode_append'),
                label: strings.mergeModeAppend,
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
                palette: palette,
                key: const Key('c3_mode_strict'),
                label: strings.mergeModeStrict,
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
            style: TextStyle(
              color: Color(palette.textPrimary),
              fontSize: 12,
            ),
            decoration: InputDecoration(
              hintText: strings.importFieldHint,
              hintStyle: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 12,
              ),
              border: const OutlineInputBorder(),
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
                  palette,
                  strings.previewImportableBadge(previewPlan.importedCueIds.length),
                  previewPlan.ok
                      ? palette.statusOk
                      : palette.statusError,
                ),
                _badge(
                  palette,
                  strings.previewProtectedBadge(previewPlan.preservedManualCueIds.length),
                  palette.statusInfo,
                ),
                if (previewPlan.skippedCueIds.isNotEmpty)
                  _badge(
                    palette,
                    strings.previewSkippedBadge(previewPlan.skippedCueIds.length),
                    palette.statusWarn,
                  ),
                if (inspectReport.hasRtl)
                  _badge(palette, strings.badgeHasRtl, palette.statusInfo),
                if (inspectReport.hasEmoji)
                  _badge(palette, strings.badgeHasEmoji, palette.statusInfo),
                if (inspectReport.hasMultiline)
                  _badge(palette, strings.badgeHasMultiline, palette.statusInfo),
                for (final issue in previewPlan.blockingIssues)
                  _badge(palette, strings.previewBlockingBadge(issue.code), palette.statusError),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _touchChip(
                palette: palette,
                key: const Key('c3_import_apply_manual'),
                label: strings.applyManualImportButton,
                selected: true,
                onPressed: () => _applyImportMerge(automatic: false),
              ),
              _touchChip(
                palette: palette,
                key: const Key('c3_import_apply_asr'),
                label: strings.applyAsrSafeMergeButton,
                selected: false,
                onPressed: () => _applyImportMerge(automatic: true),
              ),
            ],
          ),
          if (importStatusText != null) ...[
            const SizedBox(height: 6),
            Text(
              importStatusText,
              key: const Key('c3-import-status'),
              style: TextStyle(
                color: Color(
                  _importIsError
                      ? palette.statusError
                      : palette.statusOk,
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
