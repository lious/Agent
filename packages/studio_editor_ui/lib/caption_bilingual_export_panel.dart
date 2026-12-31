import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'caption_bilingual_motion_i18n.dart';
import 'workbench_editing_bay_theme.dart';

/// ASS font fallback preset used for bilingual sidecar preflight audits.
enum CaptionBilingualFontPreset {
  /// No fallback policy: cross-script / missing-glyph cues are flagged/blocked.
  strictNone,

  /// Multi-script fallback chain covering Latin, CJK, Arabic/Hebrew, and Emoji.
  crossScriptFallback,

  /// Requested display font unavailable with no fallback chain (triggers block).
  missingRequested,
}

/// CapCut-aligned bilingual subtitle side-by-side editor & SRT/VTT/ASS sidecar
/// roundtrip audit panel (Slice C7, 100% Web-safe, zero burn-in).
class CaptionBilingualExportPanel extends StatefulWidget {
  const CaptionBilingualExportPanel({
    super.key,
    required this.controller,
    this.initialStack = doc.BilingualStack.secondaryBelow,
    this.initialSecondaryLanguage = 'en',
    this.initialSecondaryDirection = doc.CaptionDirection.auto,
    this.initialFontPreset = CaptionBilingualFontPreset.crossScriptFallback,
  });

  final ProfessionalWorkbenchController controller;
  final doc.BilingualStack initialStack;
  final String initialSecondaryLanguage;
  final doc.CaptionDirection initialSecondaryDirection;
  final CaptionBilingualFontPreset initialFontPreset;

  static const Key statusBadgeKey = Key('c7-bilingual-status-badge');
  static const Key emptyCardKey = Key('c7-bilingual-empty-card');
  static const Key copySummaryButtonKey = Key('c7-bilingual-copy-summary');
  static const Key copiedBadgeKey = Key('c7-bilingual-copied-badge');
  static const Key auditPreviewLtrKey = Key('c44-bilingual-audit-ltr');

  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyNoBurnIn=true',
    'timelineReadOnlyNoMutation=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'sixPlatformHardwareVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  static String buildDeterministicBilingualSummary({
    required String primaryLanguage,
    required String secondaryLanguage,
    required doc.CaptionDirection secondaryDirection,
    required doc.BilingualStack stack,
    required CaptionBilingualFontPreset fontPreset,
    required int cueCount,
    required int filledSecondaryCount,
    required int blockingCount,
    required int warningCount,
    required String? errorCode,
  }) {
    final buffer = StringBuffer()
      ..writeln('panel=CaptionBilingualExportPanel')
      ..writeln('primaryLanguage=$primaryLanguage')
      ..writeln('secondaryLanguage=$secondaryLanguage')
      ..writeln('secondaryDirection=${secondaryDirection.name}')
      ..writeln('stack=${stack.name}')
      ..writeln('fontPreset=${fontPreset.name}')
      ..writeln('cueCount=$cueCount')
      ..writeln('filledSecondaryCount=$filledSecondaryCount')
      ..writeln('blockingCount=$blockingCount')
      ..writeln('warningCount=$warningCount')
      ..writeln('errorCode=${errorCode ?? "none"}');
    for (final lock in permanentHonestyLocks) {
      buffer.writeln(lock);
    }
    return buffer.toString().trimRight();
  }

  @override
  State<CaptionBilingualExportPanel> createState() =>
      _CaptionBilingualExportPanelState();
}

class _CaptionBilingualExportPanelState
    extends State<CaptionBilingualExportPanel> {
  late doc.BilingualStack _stack;
  late String _secondaryLanguage;
  late doc.CaptionDirection _secondaryDirection;
  late CaptionBilingualFontPreset _fontPreset;

  final Map<String, TextEditingController> _secondaryControllers =
      <String, TextEditingController>{};
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _stack = widget.initialStack;
    _secondaryLanguage = widget.initialSecondaryLanguage;
    _secondaryDirection = widget.initialSecondaryDirection;
    _fontPreset = widget.initialFontPreset;
    widget.controller.session.addListener(_onSessionChanged);
    _syncControllersWithDocument();
  }

  @override
  void didUpdateWidget(covariant CaptionBilingualExportPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onSessionChanged);
      widget.controller.session.addListener(_onSessionChanged);
      _copiedSummary = false;
      _syncControllersWithDocument();
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    for (final c in _secondaryControllers.values) {
      c.dispose();
    }
    _secondaryControllers.clear();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    _syncControllersWithDocument();
    setState(() {
      _copiedSummary = false;
    });
  }

  List<doc.CaptionCue> _readSortedCues() {
    final raw =
        (widget.controller.nleDocument.toJson()['captions'] as List?) ??
        const <dynamic>[];
    final cues = <doc.CaptionCue>[
      for (final item in raw)
        doc.CaptionCue.fromProjectJson(item as Map<String, dynamic>),
    ];
    cues.sort((a, b) {
      final cmp = a.range.start.compareTo(b.range.start);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });
    return cues;
  }

  void _syncControllersWithDocument() {
    final cues = _readSortedCues();
    final activeIds = <String>{for (final c in cues) c.id};
    final staleIds = _secondaryControllers.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _secondaryControllers.remove(id)?.dispose();
    }
    for (final cue in cues) {
      _secondaryControllers.putIfAbsent(
        cue.id,
        () => TextEditingController(text: _defaultSecondarySeed(cue)),
      );
    }
  }

  String _defaultSecondarySeed(doc.CaptionCue cue) {
    return 'EN: ${cue.id}';
  }

  int _toMs(doc.Q q) => ((q.n * BigInt.from(1000)) ~/ q.d).toInt();

  String _formatTimeMs(int ms) {
    final clamped = ms < 0 ? 0 : ms;
    final totalSec = clamped ~/ 1000;
    final remMs = clamped % 1000;
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}.'
        '${remMs.toString().padLeft(3, '0')}';
  }

  doc.AssFontLayoutPolicy? _buildFontPolicy() {
    switch (_fontPreset) {
      case CaptionBilingualFontPreset.strictNone:
        return null;
      case CaptionBilingualFontPreset.crossScriptFallback:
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
      case CaptionBilingualFontPreset.missingRequested:
        return doc.AssFontLayoutPolicy(
          requestedFontFamily: 'MissingDisplayFont',
          availableFontFamilies: const <String>{'UnrelatedFont'},
          fallbackFontFamilies: const <String>[],
          scriptCoverage: const <String, Set<String>>{
            'UnrelatedFont': <String>{'Latn'},
          },
        );
    }
  }

  doc.BilingualLayoutRequest _buildLayoutRequest(List<doc.CaptionCue> cues) {
    var maxPrimaryLines = 1;
    var maxSecondaryLines = 1;
    for (final cue in cues) {
      final pLines = cue.text.split('\n').length;
      if (pLines > maxPrimaryLines) maxPrimaryLines = pLines;
      final secText = _secondaryControllers[cue.id]?.text ?? '';
      final sLines = secText.split('\n').length;
      if (sLines > maxSecondaryLines) maxSecondaryLines = sLines;
    }
    return doc.BilingualLayoutRequest(
      playResX: 1920,
      playResY: 1080,
      safeAreaInsets: const <double>[0.05, 0.05, 0.05, 0.05],
      primaryFontSize: 48,
      secondaryToPrimaryRatio: 0.8,
      primaryLineCount: maxPrimaryLines,
      secondaryLineCount: maxSecondaryLines,
      stack: _stack,
    );
  }

  _BilingualAuditBundle _computeAudit(List<doc.CaptionCue> cues) {
    if (cues.isEmpty) {
      return const _BilingualAuditBundle.empty();
    }
    final primaryLang = cues.first.language.trim().isEmpty
        ? 'zh'
        : cues.first.language.trim();
    try {
      final biCues = <doc.BilingualSubtitleCue>[];
      for (final cue in cues) {
        final secText = _secondaryControllers[cue.id]?.text ?? '';
        biCues.add(
          doc.BilingualSubtitleCue(
            id: cue.id,
            startMs: _toMs(cue.range.start),
            endMs: _toMs(cue.range.end),
            primaryText: cue.text,
            secondaryText: secText,
            primaryLanguage: cue.language.trim().isEmpty
                ? primaryLang
                : cue.language.trim(),
            secondaryLanguage: _secondaryLanguage,
            primaryDirection: doc.CaptionDirection.auto,
            secondaryDirection: _secondaryDirection,
          ),
        );
      }
      final track = doc.BilingualSubtitleTrack(
        primaryLanguage: primaryLang,
        secondaryLanguage: _secondaryLanguage,
        cues: biCues,
        primaryDirection: doc.CaptionDirection.auto,
        secondaryDirection: _secondaryDirection,
      );
      final layoutReq = _buildLayoutRequest(cues);
      final layoutResult = const doc.BilingualSafeAreaLayout().layout(
        layoutReq,
      );
      final fontPolicy = _buildFontPolicy();
      final reports =
          <doc.CaptionFormat, doc.BilingualCaptionSidecarAuditReport>{
            for (final fmt in const <doc.CaptionFormat>[
              doc.CaptionFormat.srt,
              doc.CaptionFormat.vtt,
              doc.CaptionFormat.ass,
            ])
              fmt: doc.auditBilingualCaptionSidecar(
                track,
                fmt,
                stack: _stack,
                fontPolicy: fontPolicy,
                layoutRequest: layoutReq,
              ),
          };
      return _BilingualAuditBundle(
        primaryLanguage: primaryLang,
        track: track,
        layoutResult: layoutResult,
        reports: reports,
      );
    } catch (e) {
      return _BilingualAuditBundle.error(
        code: 'BILINGUAL_AUDIT_FAILED',
        message: e.toString(),
        primaryLanguage: primaryLang,
      );
    }
  }

  Widget _buildToggleChip({
    required EditingBayPalette palette,
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    final bg = selected
        ? Color(palette.accent)
        : Color(palette.surfaceRaised);
    final fg = selected
        ? Color(palette.onAccent)
        : Color(palette.textPrimary);
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: OutlinedButton(
            key: key,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: bg,
              foregroundColor: fg,
              side: BorderSide(
                color: selected
                    ? Color(palette.accent)
                    : Color(palette.hairline),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }

  ({int blockingCount, int warningCount}) _countAuditIssues(
    _BilingualAuditBundle bundle,
  ) {
    final reports = bundle.reports;
    if (reports == null) {
      return (blockingCount: bundle.errorCode != null ? 1 : 0, warningCount: 0);
    }
    var blocking = bundle.errorCode != null ? 1 : 0;
    var warnings = 0;
    for (final report in reports.values) {
      blocking += report.blockingIssues.length;
      warnings += report.exportWarnings.length + report.importWarnings.length;
    }
    return (blockingCount: blocking, warningCount: warnings);
  }

  Widget _buildStatusBadge({
    required EditingBayPalette palette,
    required CaptionBilingualMotionStrings strings,
    required bool isEmpty,
    required int blockingCount,
    required int warningCount,
  }) {
    final String label;
    final int tone;
    if (isEmpty) {
      label = strings.bilingualStatusEmpty;
      tone = palette.textSecondary;
    } else if (blockingCount > 0) {
      label = strings.bilingualStatusError;
      tone = palette.statusError;
    } else if (warningCount > 0) {
      label = strings.bilingualStatusWarn;
      tone = palette.statusWarn;
    } else {
      label = strings.bilingualStatusReady;
      tone = palette.statusOk;
    }

    return Semantics(
      liveRegion: true,
      label: label,
      child: Container(
        key: CaptionBilingualExportPanel.statusBadgeKey,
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
    required _BilingualAuditBundle bundle,
    required int blockingCount,
    required int warningCount,
  }) {
    var filledSecondary = 0;
    for (final cue in cues) {
      final ctrl = _secondaryControllers[cue.id];
      if (ctrl != null && ctrl.text.trim().isNotEmpty) {
        filledSecondary++;
      }
    }
    final summaryText =
        CaptionBilingualExportPanel.buildDeterministicBilingualSummary(
          primaryLanguage: bundle.primaryLanguage,
          secondaryLanguage: _secondaryLanguage,
          secondaryDirection: _secondaryDirection,
          stack: _stack,
          fontPreset: _fontPreset,
          cueCount: cues.length,
          filledSecondaryCount: filledSecondary,
          blockingCount: blockingCount,
          warningCount: warningCount,
          errorCode: bundle.errorCode,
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
                key: CaptionBilingualExportPanel.copySummaryButtonKey,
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
                child: Text(strings.copyAuditSummaryButton),
              ),
            ),
          ),
        ),
        if (_copiedSummary)
          Semantics(
            liveRegion: true,
            label: strings.copiedBilingualSummarySemantic,
            child: Container(
              key: CaptionBilingualExportPanel.copiedBadgeKey,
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

  String _formatAuditLine(
    CaptionBilingualMotionStrings strings,
    String tag,
    doc.BilingualCaptionSidecarAuditReport report,
  ) {
    final warnCount =
        report.exportWarnings.length + report.importWarnings.length;
    return strings.formatAuditLine(
      tag: tag,
      ready: report.ready,
      blockingCount: report.blockingIssues.length,
      roundtrippedCueCount: report.roundtrippedCueCount,
      cueCount: report.cueCount,
      combinedScripts: report.combinedScripts,
      isAss: report.format == doc.CaptionFormat.ass,
      resolvedAssFontFamily: report.resolvedAssFontFamily,
      fallbackFontUsed: report.fallbackFontUsed,
      missingScripts: report.missingScripts,
      warnCount: warnCount,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final strings = CaptionBilingualMotionStrings.of(context);
    final cues = _readSortedCues();
    final bundle = _computeAudit(cues);
    final counts = _countAuditIssues(bundle);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        border: Border.all(color: Color(palette.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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
                strings.bilingualTitle,
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _buildStatusBadge(
                palette: palette,
                strings: strings,
                isEmpty: cues.isEmpty,
                blockingCount: counts.blockingCount,
                warningCount: counts.warningCount,
              ),
              if (cues.isNotEmpty)
                _buildCopySummaryControls(
                  palette: palette,
                  strings: strings,
                  cues: cues,
                  bundle: bundle,
                  blockingCount: counts.blockingCount,
                  warningCount: counts.warningCount,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            strings.bilingualSummaryLine(
              stackName: _stack.name,
              secondaryLanguage: _secondaryLanguage,
              secondaryDirectionName: _secondaryDirection.name,
              cueCount: cues.length,
            ),
            key: const Key('c7-summary'),
            style: TextStyle(
              color: Color(palette.textSecondary),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-stack-secondaryBelow'),
                label: strings.stackSecondaryBelow,
                selected: _stack == doc.BilingualStack.secondaryBelow,
                onPressed: () => setState(() {
                  _stack = doc.BilingualStack.secondaryBelow;
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-stack-primaryBelow'),
                label: strings.stackPrimaryBelow,
                selected: _stack == doc.BilingualStack.primaryBelow,
                onPressed: () => setState(() {
                  _stack = doc.BilingualStack.primaryBelow;
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-lang-en'),
                label: strings.secondaryLangChip('EN'),
                selected: _secondaryLanguage == 'en',
                onPressed: () => setState(() {
                  _secondaryLanguage = 'en';
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-lang-zh'),
                label: strings.secondaryLangChip('ZH'),
                selected: _secondaryLanguage == 'zh',
                onPressed: () => setState(() {
                  _secondaryLanguage = 'zh';
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-lang-ar'),
                label: strings.secondaryLangChip('AR'),
                selected: _secondaryLanguage == 'ar',
                onPressed: () => setState(() {
                  _secondaryLanguage = 'ar';
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-dir-auto'),
                label: strings.directionChip('Auto'),
                selected: _secondaryDirection == doc.CaptionDirection.auto,
                onPressed: () => setState(() {
                  _secondaryDirection = doc.CaptionDirection.auto;
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-dir-ltr'),
                label: strings.directionChip('LTR'),
                selected: _secondaryDirection == doc.CaptionDirection.ltr,
                onPressed: () => setState(() {
                  _secondaryDirection = doc.CaptionDirection.ltr;
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-dir-rtl'),
                label: strings.directionChip('RTL'),
                selected: _secondaryDirection == doc.CaptionDirection.rtl,
                onPressed: () => setState(() {
                  _secondaryDirection = doc.CaptionDirection.rtl;
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-font-strictNone'),
                label: strings.assFontStrictNone,
                selected: _fontPreset == CaptionBilingualFontPreset.strictNone,
                onPressed: () => setState(() {
                  _fontPreset = CaptionBilingualFontPreset.strictNone;
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-font-crossScriptFallback'),
                label: strings.assFontCrossScript,
                selected:
                    _fontPreset ==
                    CaptionBilingualFontPreset.crossScriptFallback,
                onPressed: () => setState(() {
                  _fontPreset = CaptionBilingualFontPreset.crossScriptFallback;
                  _copiedSummary = false;
                }),
              ),
              _buildToggleChip(
                palette: palette,
                key: const Key('c7-font-missingRequested'),
                label: strings.assFontMissingRequested,
                selected:
                    _fontPreset == CaptionBilingualFontPreset.missingRequested,
                onPressed: () => setState(() {
                  _fontPreset = CaptionBilingualFontPreset.missingRequested;
                  _copiedSummary = false;
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (cues.isEmpty)
            KeyedSubtree(
              key: CaptionBilingualExportPanel.emptyCardKey,
              child: Container(
                key: const Key('c7-empty-state'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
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
                  strings.bilingualEmptyHint,
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else ...[
            if (bundle.errorCode != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Color(palette.surfaceRaised),
                  border: Border.all(
                    color: Color(palette.statusError),
                  ),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Text(
                  '${bundle.errorCode}: ${bundle.errorMessage ?? ""}',
                  key: const Key('c7-error-banner'),
                  style: TextStyle(
                    color: Color(palette.statusError),
                    fontSize: 12,
                  ),
                ),
              ),
            if (bundle.layoutResult != null) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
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
                  strings.safeAreaLayoutLine(
                    primaryPx: bundle.layoutResult!.primaryFontSize
                        .toStringAsFixed(1),
                    secondaryPx: bundle.layoutResult!.secondaryFontSize
                        .toStringAsFixed(1),
                    scale: bundle.layoutResult!.scale.toStringAsFixed(2),
                    compressed: bundle.layoutResult!.compressed,
                    clamped: bundle.layoutResult!.clamped,
                    overlaps: bundle.layoutResult!.overlaps,
                  ),
                  key: const Key('c7-layout-summary'),
                  style: TextStyle(
                    color: Color(palette.textPrimary),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            if (bundle.reports != null) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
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
                child: Directionality(
                  key: CaptionBilingualExportPanel.auditPreviewLtrKey,
                  textDirection: TextDirection.ltr,
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatAuditLine(
                        strings,
                        'SRT',
                        bundle.reports![doc.CaptionFormat.srt]!,
                      ),
                      key: const Key('c7-audit-srt'),
                      style: TextStyle(
                        color: bundle.reports![doc.CaptionFormat.srt]!.ready
                            ? Color(palette.statusOk)
                            : Color(palette.statusWarn),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatAuditLine(
                        strings,
                        'VTT',
                        bundle.reports![doc.CaptionFormat.vtt]!,
                      ),
                      key: const Key('c7-audit-vtt'),
                      style: TextStyle(
                        color: bundle.reports![doc.CaptionFormat.vtt]!.ready
                            ? Color(palette.statusOk)
                            : Color(palette.statusWarn),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatAuditLine(
                        strings,
                        'ASS',
                        bundle.reports![doc.CaptionFormat.ass]!,
                      ),
                      key: const Key('c7-audit-ass'),
                      style: TextStyle(
                        color: bundle.reports![doc.CaptionFormat.ass]!.ready
                            ? Color(palette.statusOk)
                            : Color(palette.statusWarn),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ],
            for (final cue in cues) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${cue.id} · ${_formatTimeMs(_toMs(cue.range.start))} -> '
                      '${_formatTimeMs(_toMs(cue.range.end))}'
                      '${cue.manualFields.isNotEmpty ? strings.manualLockSuffix(cue.manualFields.join(",")) : ""}',
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.primaryCueLine(cue.text.replaceAll('\n', ' / ')),
                      style: TextStyle(
                        color: Color(palette.textPrimary),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: Key('c7-secondary-input-${cue.id}'),
                      controller: _secondaryControllers[cue.id],
                      onChanged: (_) => setState(() => _copiedSummary = false),
                      style: TextStyle(
                        color: Color(palette.textPrimary),
                        fontSize: 12,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: strings.secondaryDraftInputLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 8),
          Text(
            strings.bilingualHonestyLocksLine,
            key: const Key('c7-honesty-locks'),
            style: TextStyle(
              color: Color(palette.textSecondary),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

final class _BilingualAuditBundle {
  const _BilingualAuditBundle({
    required this.primaryLanguage,
    this.track,
    this.layoutResult,
    this.reports,
  }) : errorCode = null,
       errorMessage = null;

  const _BilingualAuditBundle.empty()
    : primaryLanguage = 'zh',
      track = null,
      layoutResult = null,
      reports = null,
      errorCode = null,
      errorMessage = null;

  const _BilingualAuditBundle.error({
    required String code,
    required String message,
    required this.primaryLanguage,
  }) : track = null,
       layoutResult = null,
       reports = null,
       errorCode = code,
       errorMessage = message;

  final String primaryLanguage;
  final doc.BilingualSubtitleTrack? track;
  final doc.BilingualLayoutResult? layoutResult;
  final Map<doc.CaptionFormat, doc.BilingualCaptionSidecarAuditReport>? reports;
  final String? errorCode;
  final String? errorMessage;
}
