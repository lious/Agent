/// Slice C4 (2026-12-25): CapCut-aligned inline caption timeline cue editor
/// (add / delete / split / merge / +/-100ms timing nudge via `SetCaptions`)
/// plus interactive ASS font fallback policy selector and SRT/VTT/ASS sidecar
/// delivery package SHA-256 verification and release gate panel.
///
/// Web-safe pure Flutter/Dart using `material_ui` and `EditingBayTokens` only:
/// no host file I/O, no modal dialogs, no hardcoded hex color literals, and no
/// wall-clock or async timer dependencies. Never burns captions into MP4 or
/// preview frames (`styleEffectId` stays `null`).
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'caption_delivery_diagnostics_builder.dart';
import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'caption_qa_timeline_i18n.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;

/// Interactive ASS font layout & fallback presets for sidecar delivery audit.
enum CaptionFontFallbackPreset {
  strictNone('无回退（严格拦截）'),
  crossScriptFallback('跨脚本回退链'),
  missingRequested('缺失主字体（无回退）');

  const CaptionFontFallbackPreset(this.label);

  final String label;
}

/// CapCut-aligned caption timeline cue operations + ASS font fallback &
/// multi-format sidecar delivery release gate panel.
class CaptionTimelineDeliveryPanel extends StatefulWidget {
  const CaptionTimelineDeliveryPanel({
    super.key,
    required this.controller,
    this.initialFontPreset = CaptionFontFallbackPreset.crossScriptFallback,
  });

  static const Key statusBadgeKey = Key('c4-status-badge');
  static const Key emptyCardKey = Key('c4-empty-card');
  static const Key copySummaryButtonKey = Key('c4-copy-delivery-summary');
  static const Key copiedBadgeKey = Key('c4-delivery-copied-badge');
  static const Key deliveryTechnicalLtrKey = Key('c45-delivery-technical-ltr');

  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyNoBurnIn=true',
    'asrManualEditProtected=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'sixPlatformHardwareVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  static String buildDeterministicDeliverySummary({
    required int cueCount,
    required CaptionFontFallbackPreset fontPreset,
    required String includedFormats,
    required String excludedFormats,
    required String packageSha256,
    required bool packageVerified,
    required bool canRelease,
  }) {
    final buf = StringBuffer()
      ..writeln('panel=CaptionTimelineDeliveryPanel')
      ..writeln('cueCount=$cueCount')
      ..writeln('fontPreset=${fontPreset.name}')
      ..writeln('includedFormats=$includedFormats')
      ..writeln('excludedFormats=${excludedFormats.isEmpty ? 'none' : excludedFormats}')
      ..writeln('packageSha256=$packageSha256')
      ..writeln('packageVerified=$packageVerified')
      ..writeln('canRelease=$canRelease');
    for (final lock in permanentHonestyLocks) {
      buf.writeln(lock);
    }
    return buf.toString().trimRight();
  }

  final ProfessionalWorkbenchController controller;
  final CaptionFontFallbackPreset initialFontPreset;

  @override
  State<CaptionTimelineDeliveryPanel> createState() =>
      _CaptionTimelineDeliveryPanelState();
}

class _CaptionTimelineDeliveryPanelState
    extends State<CaptionTimelineDeliveryPanel> {
  String? _selectedCueId;
  late CaptionFontFallbackPreset _fontPreset;
  String Function(CaptionQaTimelineStrings)? _statusMessageBuilder;
  bool _statusIsError = false;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _fontPreset = widget.initialFontPreset;
    widget.controller.session.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(covariant CaptionTimelineDeliveryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onSessionChanged);
      widget.controller.session.addListener(_onSessionChanged);
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) {
      setState(() {
        _copiedSummary = false;
      });
    }
  }

  List<doc.CaptionCue> _readCues(doc.ProjectDocument document) {
    final raw = (document.toJson()['captions'] as List?) ?? const <dynamic>[];
    final cues = [
      for (final item in raw)
        doc.CaptionCue.fromProjectJson(item as Map<String, dynamic>),
    ];
    cues.sort((a, b) {
      final byStart = a.range.start.compareTo(b.range.start);
      if (byStart != 0) return byStart;
      return a.id.compareTo(b.id);
    });
    return cues;
  }

  String? _resolveSelectedCueId(List<doc.CaptionCue> cues) {
    if (cues.isEmpty) return null;
    if (_selectedCueId != null && cues.any((c) => c.id == _selectedCueId)) {
      return _selectedCueId;
    }
    return cues.first.id;
  }

  String _nextDeterministicCueId(List<doc.CaptionCue> cues) {
    final used = {for (final c in cues) c.id};
    var idx = 1;
    while (used.contains('cap-$idx')) {
      idx++;
    }
    return 'cap-$idx';
  }

  String _nextDeterministicSplitId(String baseId, List<doc.CaptionCue> cues) {
    final used = {for (final c in cues) c.id};
    var part = 2;
    while (used.contains('$baseId-part$part')) {
      part++;
    }
    return '$baseId-part$part';
  }

  doc.Q _playheadSeconds() {
    final ms = widget.controller.session.playheadUs ~/ 1000;
    return doc.Q.of(ms < 0 ? 0 : ms, 1000);
  }

  void _commitCueList(
    List<doc.CaptionCue> nextCues, {
    required String okMessage,
    required String Function(CaptionQaTimelineStrings) okMessageBuilder,
    required String idPrefix,
    String? selectCueId,
  }) {
    late final doc.CaptionStore store;
    try {
      store = doc.CaptionStore(nextCues);
    } on StudioException catch (e) {
      final code = e.code;
      setState(() {
        _statusMessageBuilder = (t) => t.deliveryInvalidRangeStatus(code);
        _statusIsError = true;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(store, automatic: false),
      okMessage: okMessage,
      idPrefix: idPrefix,
    );
    setState(() {
      if (outcome.ok && selectCueId != null) {
        _selectedCueId = selectCueId;
      }
      _statusMessageBuilder = outcome.ok
          ? okMessageBuilder
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
      _copiedSummary = false;
    });
  }

  void _addCue(List<doc.CaptionCue> cues) {
    final newId = _nextDeterministicCueId(cues);
    final playhead = _playheadSeconds();
    final defaultDur = doc.Q.of(2);
    var start = playhead;
    final overlapsPlayhead = cues.any(
      (c) => start < c.range.end && (start + defaultDur) > c.range.start,
    );
    if (overlapsPlayhead && cues.isNotEmpty) {
      start = cues.last.range.end + doc.Q.of(100, 1000);
    }
    final newCue = doc.CaptionCue(
      newId,
      doc.TimeRange(start, defaultDur),
      '新字幕 $newId',
      manualFields: const <String>{'text', 'timing'},
    );
    _commitCueList(
      [...cues, newCue],
      okMessage: '已新建字幕（$newId）',
      okMessageBuilder: (t) => t.deliveryAddedStatus(newId),
      idPrefix: 'c4_add_cue',
      selectCueId: newId,
    );
  }

  void _deleteSelectedCue(List<doc.CaptionCue> cues, String? selectedId) {
    if (selectedId == null) return;
    final idx = cues.indexWhere((c) => c.id == selectedId);
    if (idx < 0) return;
    final remaining = [...cues]..removeAt(idx);
    String? nextSelect;
    if (remaining.isNotEmpty) {
      nextSelect = remaining[idx < remaining.length ? idx : remaining.length - 1].id;
    }
    _commitCueList(
      remaining,
      okMessage: '已删除字幕（$selectedId）',
      okMessageBuilder: (t) => t.deliveryDeletedStatus(selectedId),
      idPrefix: 'c4_delete_cue',
      selectCueId: nextSelect,
    );
  }

  void _splitSelectedCue(List<doc.CaptionCue> cues, String? selectedId) {
    if (selectedId == null) return;
    final idx = cues.indexWhere((c) => c.id == selectedId);
    if (idx < 0) return;
    final target = cues[idx];
    final minSplitDur = doc.Q.of(200, 1000);
    final margin = doc.Q.of(100, 1000);
    if (target.range.duration < minSplitDur) {
      setState(() {
        _statusMessageBuilder = (t) => t.deliverySplitTooShortStatus;
        _statusIsError = true;
      });
      return;
    }
    final playhead = _playheadSeconds();
    final canUsePlayhead =
        playhead >= (target.range.start + margin) &&
        playhead <= (target.range.end - margin);
    final splitAt = canUsePlayhead
        ? playhead
        : target.range.start + (target.range.duration / doc.Q.of(2));
    final rightId = _nextDeterministicSplitId(target.id, cues);
    final parts = target.split(splitAt, rightId);
    final next = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      ...parts,
      ...cues.sublist(idx + 1),
    ];
    _commitCueList(
      next,
      okMessage: '已分割字幕（${target.id} → ${target.id} / $rightId）',
      okMessageBuilder: (t) => t.deliverySplitStatus(target.id, rightId),
      idPrefix: 'c4_split_cue',
      selectCueId: target.id,
    );
  }

  void _mergeWithNextCue(List<doc.CaptionCue> cues, String? selectedId) {
    if (selectedId == null) return;
    final idx = cues.indexWhere((c) => c.id == selectedId);
    if (idx < 0 || idx + 1 >= cues.length) {
      setState(() {
        _statusMessageBuilder = (t) => t.deliveryNoNextToMergeStatus;
        _statusIsError = true;
      });
      return;
    }
    final first = cues[idx];
    final second = cues[idx + 1];
    final merged = doc.CaptionCue(
      first.id,
      doc.TimeRange(first.range.start, second.range.end - first.range.start),
      '${first.text}\n${second.text}',
      language: first.language,
      manualFields: <String>{
        ...first.manualFields,
        ...second.manualFields,
        'text',
        'timing',
      },
      anchorKind: first.anchorKind,
      anchorClipId: first.anchorClipId,
      anchorRange: first.anchorRange,
    );
    final next = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      merged,
      ...cues.sublist(idx + 2),
    ];
    _commitCueList(
      next,
      okMessage: '已合并字幕（${first.id} + ${second.id}）',
      okMessageBuilder: (t) => t.deliveryMergedStatus(first.id, second.id),
      idPrefix: 'c4_merge_cue',
      selectCueId: first.id,
    );
  }

  void _nudgeTiming(
    List<doc.CaptionCue> cues,
    String? selectedId, {
    required int startDeltaMs,
    required int endDeltaMs,
  }) {
    if (selectedId == null) return;
    final idx = cues.indexWhere((c) => c.id == selectedId);
    if (idx < 0) return;
    final target = cues[idx];
    final nextStart = target.range.start + doc.Q.of(startDeltaMs, 1000);
    final nextEnd = target.range.end + doc.Q.of(endDeltaMs, 1000);
    if (nextStart < doc.Q.of(0) || nextEnd <= nextStart) {
      setState(() {
        _statusMessageBuilder = (t) => t.deliveryRangeInvalidStatus;
        _statusIsError = true;
      });
      return;
    }
    final updated = doc.CaptionCue(
      target.id,
      doc.TimeRange(nextStart, nextEnd - nextStart),
      target.text,
      language: target.language,
      manualFields: <String>{...target.manualFields, 'timing'},
      anchorKind: target.anchorKind,
      anchorClipId: target.anchorClipId,
      anchorRange: target.anchorRange,
    );
    final next = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      updated,
      ...cues.sublist(idx + 1),
    ];
    _commitCueList(
      next,
      okMessage: '已微调字幕区间（${target.id}）',
      okMessageBuilder: (t) => t.deliveryNudgedStatus(target.id),
      idPrefix: 'c4_nudge_timing',
      selectCueId: target.id,
    );
  }

  doc.AssFontLayoutPolicy? _buildFontPolicy() {
    switch (_fontPreset) {
      case CaptionFontFallbackPreset.strictNone:
        return null;
      case CaptionFontFallbackPreset.crossScriptFallback:
        return doc.AssFontLayoutPolicy(
          requestedFontFamily: 'Inter',
          availableFontFamilies: const <String>{
            'Noto Sans',
            'Noto Sans CJK SC',
            'Noto Sans Arabic',
            'Noto Color Emoji',
          },
          fallbackFontFamilies: const <String>[
            'Noto Sans',
            'Noto Sans CJK SC',
            'Noto Sans Arabic',
            'Noto Color Emoji',
          ],
          scriptCoverage: const <String, Set<String>>{
            'Noto Sans': <String>{
              'Latn',
              'Han',
              'Hira',
              'Kana',
              'Hang',
              'Arab',
              'Hebr',
              'Zsye',
            },
            'Noto Sans CJK SC': <String>{'Han', 'Hira', 'Kana', 'Hang'},
            'Noto Sans Arabic': <String>{'Arab', 'Hebr'},
            'Noto Color Emoji': <String>{'Zsye'},
          },
        );
      case CaptionFontFallbackPreset.missingRequested:
        return doc.AssFontLayoutPolicy(
          requestedFontFamily: 'MissingDisplayFont',
          availableFontFamilies: const <String>{'UnrelatedFont'},
          fallbackFontFamilies: const <String>[],
        );
    }
  }

  String _formatSeconds(doc.Q value) =>
      '${(value.n.toDouble() / value.d.toDouble()).toStringAsFixed(2)}s';

  Widget _actionButton({
    required EditingBayPalette palette,
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    bool selected = false,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: onPressed != null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _kMinTouch,
            minHeight: _kMinTouch,
          ),
          child: OutlinedButton(
            key: key,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(_kMinTouch, _kMinTouch),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              ),
              backgroundColor: selected
                  ? Color(palette.accent)
                  : Color(palette.surface),
              foregroundColor: selected
                  ? Color(palette.onAccent)
                  : Color(palette.textPrimary),
              side: BorderSide(
                color: selected
                    ? Color(palette.accent)
                    : Color(palette.hairline),
              ),
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }

  Future<void> _copyDeterministicSummary(String summaryText) async {
    await Clipboard.setData(ClipboardData(text: summaryText));
    if (!mounted) return;
    setState(() {
      _copiedSummary = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final t = CaptionQaTimelineStrings.of(context);
    final document = widget.controller.nleDocument;
    final cues = _readCues(document);
    final selectedId = _resolveSelectedCueId(cues);
    final selectedIdx = selectedId == null
        ? -1
        : cues.indexWhere((c) => c.id == selectedId);
    final selectedCue = selectedIdx >= 0 ? cues[selectedIdx] : null;
    final canMergeNext = selectedIdx >= 0 && selectedIdx + 1 < cues.length;

    final policy = _buildFontPolicy();
    String fontSummary;
    if (policy == null) {
      fontSummary = t.fontPolicyMissingSummary;
    } else {
      try {
        final resolved = policy.resolve(texts: cues.map((c) => c.text));
        fontSummary = t.fontPolicyResolvedSummary(
          requested: policy.requestedFontFamily,
          used: resolved.usedFontFamily,
          warningCount: resolved.warnings.length,
        );
      } on StudioException catch (e) {
        fontSummary = t.fontPolicyBlockedSummary(
          policy.requestedFontFamily,
          e.code,
        );
      }
    }

    final diag = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
      document,
      fontPolicy: policy,
    );
    final manifest = diag.deliveryManifest;
    final bundle = diag.deliveryBundle;
    final baseName = diag.deliveryPackageBaseName ?? 'captions';

    String deliverySummary = t.deliverySummaryEmpty;
    String gateSummary = t.gateSummaryWaiting;

    String statusBadgeLabel = t.deliveryStatusEmpty;
    int statusBadgeColor = palette.textSecondary;
    String? deterministicSummaryToCopy;

    if (manifest != null && bundle != null && manifest.manifestSha256 != null) {
      final pkg = doc.assembleCaptionSidecarDeliveryPackage(
        baseFileName: baseName,
        manifest: manifest,
        bundle: bundle,
      );
      final verify = doc.verifyCaptionSidecarDeliveryPackage(pkg);
      final gate = doc.evaluateCaptionSidecarDeliveryReleaseGate(
        candidate: pkg,
      );
      final included = pkg.includedFiles.map((f) => f.format.name.toUpperCase()).join('/');
      final excluded = pkg.excludedFormats
          .map((f) => f.format.name.toUpperCase())
          .join(', ');
      final shortHash = pkg.packageSha256.substring(0, 16);
      deliverySummary = t.deliveryPackageSummary(
        included: included,
        shortHash: shortHash,
        valid: verify.valid,
        excluded: excluded,
      );
      gateSummary = t.gateEvaluatedSummary(
        canRelease: gate.canRelease,
        violationCount: gate.violations.length,
      );
      if (verify.valid && gate.canRelease) {
        statusBadgeLabel = t.deliveryStatusReady;
        statusBadgeColor = palette.statusOk;
        deterministicSummaryToCopy =
            CaptionTimelineDeliveryPanel.buildDeterministicDeliverySummary(
          cueCount: cues.length,
          fontPreset: _fontPreset,
          includedFormats: included,
          excludedFormats: excluded,
          packageSha256: pkg.packageSha256,
          packageVerified: verify.valid,
          canRelease: gate.canRelease,
        );
      } else {
        statusBadgeLabel = t.deliveryStatusBlocked;
        statusBadgeColor = palette.statusError;
      }
    } else if (cues.isNotEmpty) {
      final gateReport = diag.readinessGate;
      final blocked = gateReport == null
          ? 'ASS_EXPORT_FONT_POLICY_REQUIRED'
          : gateReport.formats
              .where((f) => !f.canExport)
              .map((f) => '${f.format.name.toUpperCase()}: ${f.blockingIssues.join(",")}')
              .join('; ');
      deliverySummary = t.deliveryPolicyBlockedSummary(blocked);
      statusBadgeLabel = t.deliveryStatusPolicyBlocked;
      statusBadgeColor = palette.statusWarn;
    }

    final bool canCopySummary = deterministicSummaryToCopy != null;
    final statusMessage = _statusMessageBuilder?.call(t);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(palette.hairline)),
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
                t.deliveryTitle,
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: CaptionTimelineDeliveryPanel.statusBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Color(palette.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(color: Color(statusBadgeColor)),
                  ),
                  child: Text(
                    statusBadgeLabel,
                    style: TextStyle(
                      color: Color(statusBadgeColor),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (canCopySummary)
                _actionButton(
                  palette: palette,
                  key: CaptionTimelineDeliveryPanel.copySummaryButtonKey,
                  label: t.copyDeliverySummaryButton,
                  onPressed: () =>
                      _copyDeterministicSummary(deterministicSummaryToCopy!),
                ),
              if (canCopySummary && _copiedSummary)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: CaptionTimelineDeliveryPanel.copiedBadgeKey,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Color(palette.surface),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(color: Color(palette.statusOk)),
                    ),
                    child: Text(
                      t.copiedDeliverySummaryBadge,
                      style: TextStyle(
                        color: Color(palette.statusOk),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (cues.isEmpty)
            Container(
              key: CaptionTimelineDeliveryPanel.emptyCardKey,
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(palette.surface),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: Color(palette.hairline)),
              ),
              child: Text(
                t.deliveryEmptyHint,
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cue in cues)
                  _actionButton(
                    palette: palette,
                    key: Key('c4-cue-${cue.id}'),
                    label:
                        '${cue.id} [${_formatSeconds(cue.range.start)}-${_formatSeconds(cue.range.end)}]',
                    selected: cue.id == selectedId,
                    onPressed: () {
                      setState(() {
                        _selectedCueId = cue.id;
                        _statusMessageBuilder = null;
                        _statusIsError = false;
                        _copiedSummary = false;
                      });
                    },
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _actionButton(
                palette: palette,
                key: const Key('c4-add-cue'),
                label: t.addCueButton,
                onPressed: () => _addCue(cues),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-delete-cue'),
                label: t.deleteSelectedButton,
                onPressed: selectedCue == null
                    ? null
                    : () => _deleteSelectedCue(cues, selectedId),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-split-cue'),
                label: t.splitCueButton,
                onPressed: selectedCue == null
                    ? null
                    : () => _splitSelectedCue(cues, selectedId),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-merge-next-cue'),
                label: t.mergeNextButton,
                onPressed: canMergeNext
                    ? () => _mergeWithNextCue(cues, selectedId)
                    : null,
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-undo'),
                label: t.undo,
                onPressed: widget.controller.session.canUndo
                    ? () {
                        widget.controller.session.undo();
                        setState(() {
                          _statusMessageBuilder = (s) => s.deliveryUndoStatus;
                          _statusIsError = false;
                          _copiedSummary = false;
                        });
                      }
                    : null,
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-redo'),
                label: t.redo,
                onPressed: widget.controller.session.canRedo
                    ? () {
                        widget.controller.session.redo();
                        setState(() {
                          _statusMessageBuilder = (s) => s.deliveryRedoStatus;
                          _statusIsError = false;
                          _copiedSummary = false;
                        });
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _actionButton(
                palette: palette,
                key: const Key('c4-start-minus'),
                label: t.startMinus100,
                onPressed: selectedCue == null
                    ? null
                    : () => _nudgeTiming(
                          cues,
                          selectedId,
                          startDeltaMs: -100,
                          endDeltaMs: 0,
                        ),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-start-plus'),
                label: t.startPlus100,
                onPressed: selectedCue == null
                    ? null
                    : () => _nudgeTiming(
                          cues,
                          selectedId,
                          startDeltaMs: 100,
                          endDeltaMs: 0,
                        ),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-end-minus'),
                label: t.endMinus100,
                onPressed: selectedCue == null
                    ? null
                    : () => _nudgeTiming(
                          cues,
                          selectedId,
                          startDeltaMs: 0,
                          endDeltaMs: -100,
                        ),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c4-end-plus'),
                label: t.endPlus100,
                onPressed: selectedCue == null
                    ? null
                    : () => _nudgeTiming(
                          cues,
                          selectedId,
                          startDeltaMs: 0,
                          endDeltaMs: 100,
                        ),
              ),
            ],
          ),
          if (statusMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              statusMessage,
              key: const Key('c4-status'),
              style: TextStyle(
                color: _statusIsError
                    ? Color(palette.statusError)
                    : Color(palette.statusOk),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            t.deliverySectionHeading,
            style: TextStyle(
              color: Color(palette.textPrimary),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in CaptionFontFallbackPreset.values)
                _actionButton(
                  palette: palette,
                  key: Key('c4-font-preset-${preset.name}'),
                  label: t.fontPresetLabel(preset.name),
                  selected: _fontPreset == preset,
                  onPressed: () {
                    setState(() {
                      _fontPreset = preset;
                      _copiedSummary = false;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            key: CaptionTimelineDeliveryPanel.deliveryTechnicalLtrKey,
            textDirection: TextDirection.ltr,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fontSummary,
                  key: const Key('c4-font-summary'),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  deliverySummary,
                  key: const Key('c4-delivery-summary'),
                  style: TextStyle(
                    color: Color(palette.textPrimary),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  gateSummary,
                  key: const Key('c4-gate-summary'),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
