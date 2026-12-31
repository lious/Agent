/// Slice C6 (2026-12-25): CapCut-aligned real timeline caption QA inspection
/// and safe one-click auto-fix panel backed by `CaptionQaEngine`,
/// `CaptionAutoFixer`, and `SetCaptions(updatedStore, automatic: true)`.
///
/// Web-safe pure Flutter/Dart using `material_ui` and `EditingBayTokens` only:
/// no host file I/O, no modal dialogs, no hardcoded hex color literals, and no
/// wall-clock or async timer dependencies. Never burns captions into MP4 or
/// preview frames (`styleEffectId` stays `null`) and never overwrites cues
/// protected by `manualFields`.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'caption_qa_timeline_i18n.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;

/// Supported platform QA presets exposed by `studio_document`.
enum CaptionQaPresetOption {
  netflix('Netflix 规范', 'netflix'),
  youtube('YouTube 规范', 'youtube'),
  shortVideoVertical('竖屏短视频', 'short_video_vertical');

  const CaptionQaPresetOption(this.label, this.presetId);

  final String label;
  final String presetId;

  doc.CaptionQaPreset toPreset() {
    return switch (this) {
      CaptionQaPresetOption.netflix => doc.CaptionQaPreset.netflix,
      CaptionQaPresetOption.youtube => doc.CaptionQaPreset.youtube,
      CaptionQaPresetOption.shortVideoVertical =>
        doc.CaptionQaPreset.shortVideoVertical,
    };
  }
}

/// CapCut-aligned caption QA diagnostics and safe auto-fix panel for the real
/// timeline `ProjectDocument`.
class CaptionQaAutoFixPanel extends StatefulWidget {
  const CaptionQaAutoFixPanel({
    super.key,
    required this.controller,
    this.initialPreset = CaptionQaPresetOption.netflix,
  });

  static const Key statusBadgeKey = Key('c6-qa-status-badge');
  static const Key emptyCardKey = Key('c6-qa-empty-card');
  static const Key copySummaryButtonKey = Key('c6-qa-copy-summary');
  static const Key copiedBadgeKey = Key('c6-qa-copied-badge');
  static const Key qaTechnicalLtrKey = Key('c45-qa-technical-ltr');

  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyNoBurnIn=true',
    'asrManualEditProtected=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'sixPlatformHardwareVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  static String buildDeterministicQaSummary({
    required CaptionQaPresetOption preset,
    required int cueCount,
    required int protectedCount,
    required int errorCount,
    required int warningCount,
    required int affectedCueCount,
    required List<String> violationCodes,
  }) {
    final codes = violationCodes.isEmpty ? 'none' : violationCodes.join(',');
    final buf = StringBuffer()
      ..writeln('panel=CaptionQaAutoFixPanel')
      ..writeln('preset=${preset.presetId}')
      ..writeln('cueCount=$cueCount')
      ..writeln('protectedCount=$protectedCount')
      ..writeln('errorCount=$errorCount')
      ..writeln('warningCount=$warningCount')
      ..writeln('affectedCueCount=$affectedCueCount')
      ..writeln('violationCodes=$codes');
    for (final lock in permanentHonestyLocks) {
      buf.writeln(lock);
    }
    return buf.toString().trimRight();
  }

  final ProfessionalWorkbenchController controller;
  final CaptionQaPresetOption initialPreset;

  @override
  State<CaptionQaAutoFixPanel> createState() => _CaptionQaAutoFixPanelState();
}

class _CaptionQaAutoFixPanelState extends State<CaptionQaAutoFixPanel> {
  late CaptionQaPresetOption _selectedPreset;
  doc.CaptionQaReport? _lastReport;
  String Function(CaptionQaTimelineStrings)? _statusMessageBuilder;
  bool _statusIsError = false;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _selectedPreset = widget.initialPreset;
    widget.controller.session.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(covariant CaptionQaAutoFixPanel oldWidget) {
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

  int _countCaptionTracks(doc.ProjectDocument document) {
    final sequences =
        (document.toJson()['sequences'] as List?) ?? const <dynamic>[];
    var count = 0;
    for (final seq in sequences) {
      if (seq is! Map<String, dynamic>) continue;
      final tracks = (seq['tracks'] as List?) ?? const <dynamic>[];
      for (final track in tracks) {
        if (track is Map<String, dynamic> && track['kind'] == 'caption') {
          count++;
        }
      }
    }
    return count;
  }

  int _qToMs(doc.Q value) {
    return ((value.n * BigInt.from(1000)) ~/ value.d).toInt();
  }

  List<doc.CaptionQaCue> _toQaCues(List<doc.CaptionCue> cues) {
    return [
      for (final cue in cues)
        doc.CaptionQaCue(
          id: cue.id,
          startMs: _qToMs(cue.range.start),
          endMs: _qToMs(cue.range.end),
          text: cue.text,
          language: cue.language,
          userEdited: cue.manualFields.isNotEmpty,
          manualFields: cue.manualFields,
        ),
    ];
  }

  void _runInspect(List<doc.CaptionCue> cues) {
    final engine = doc.CaptionQaEngine(preset: _selectedPreset.toPreset());
    final report = engine.inspect(_toQaCues(cues));
    final presetId = _selectedPreset.presetId;
    setState(() {
      _lastReport = report;
      _statusMessageBuilder = report.isClean
          ? (t) => t.qaInspectCleanStatus(presetId)
          : (t) => t.qaInspectIssuesStatus(
              presetId,
              report.errorCount,
              report.warningCount,
            );
      _statusIsError = !report.passed;
      _copiedSummary = false;
    });
  }

  void _runAutoFix(doc.ProjectDocument document, List<doc.CaptionCue> cues) {
    final captionTrackCount = _countCaptionTracks(document);
    if (captionTrackCount > 1) {
      setState(() {
        _statusMessageBuilder = (t) =>
            t.qaMultiTrackRefusedStatus(captionTrackCount);
        _statusIsError = true;
        _copiedSummary = false;
      });
      return;
    }
    if (cues.isEmpty) {
      setState(() {
        _statusMessageBuilder = (t) => t.qaNoCuesFixStatus;
        _statusIsError = false;
        _copiedSummary = false;
      });
      return;
    }

    final preset = _selectedPreset.toPreset();
    final qaCues = _toQaCues(cues);
    final result = doc.CaptionAutoFixer(preset: preset).fix(qaCues);
    final fixedById = <String, doc.CaptionQaCue>{
      for (final item in result.cues) item.id: item,
    };

    var updatedCount = 0;
    final nextCues = <doc.CaptionCue>[];
    for (final cue in cues) {
      // Strictly preserve every cue with manualFields untouched so
      // SetCaptions(..., automatic: true) never overwrites user edits.
      if (cue.manualFields.isNotEmpty) {
        nextCues.add(cue);
        continue;
      }
      final fixed = fixedById[cue.id];
      if (fixed == null) {
        nextCues.add(cue);
        continue;
      }
      final origStartMs = _qToMs(cue.range.start);
      final origEndMs = _qToMs(cue.range.end);
      final fixedDurationMs = fixed.endMs - fixed.startMs;
      if (fixedDurationMs <= 0 ||
          (fixed.text == cue.text &&
              fixed.startMs == origStartMs &&
              fixed.endMs == origEndMs)) {
        nextCues.add(cue);
        continue;
      }
      nextCues.add(
        doc.CaptionCue(
          cue.id,
          doc.TimeRange(
            doc.Q.of(fixed.startMs, 1000),
            doc.Q.of(fixedDurationMs, 1000),
          ),
          fixed.text,
          language: cue.language,
          manualFields: cue.manualFields,
          anchorKind: cue.anchorKind,
          anchorClipId: cue.anchorClipId,
          anchorRange: cue.anchorRange,
        ),
      );
      updatedCount++;
    }

    if (updatedCount == 0) {
      setState(() {
        _lastReport = result.reportAfter;
        final skipped = result.skippedUserEditedCount;
        _statusMessageBuilder = (t) => t.qaNothingToFixStatus(skipped);
        _statusIsError = false;
        _copiedSummary = false;
      });
      return;
    }

    late final doc.CaptionStore store;
    try {
      store = doc.CaptionStore(nextCues);
    } on StudioException catch (e) {
      setState(() {
        final code = e.code;
        _statusMessageBuilder = (t) => t.qaInvalidFixedRangeStatus(code);
        _statusIsError = true;
        _copiedSummary = false;
      });
      return;
    }

    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(store, automatic: true),
      okMessage:
          '已完成自动修复：更新 $updatedCount 条，已保护手改字幕 ${result.skippedUserEditedCount} 条（支持单步撤销）',
      idPrefix: 'c6_qa_autofix',
    );
    setState(() {
      if (outcome.ok) {
        _lastReport = result.reportAfter;
      }
      final skipped = result.skippedUserEditedCount;
      _statusMessageBuilder = outcome.ok
          ? (t) => t.qaAutoFixDoneStatus(updatedCount, skipped)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
      _copiedSummary = false;
    });
  }

  Widget _presetButton(
    CaptionQaPresetOption option,
    EditingBayPalette palette,
    CaptionQaTimelineStrings t,
  ) {
    final selected = option == _selectedPreset;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _kMinTouch,
            minHeight: _kMinTouch,
          ),
          child: OutlinedButton(
            key: Key('c6-qa-preset-${option.name}'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(_kMinTouch, _kMinTouch),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
              ),
              backgroundColor: selected
                  ? Color(palette.surfaceRaised)
                  : Color(palette.surface),
              foregroundColor: selected
                  ? Color(palette.accent)
                  : Color(palette.textPrimary),
              side: BorderSide(
                color: Color(selected ? palette.accent : palette.hairline),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            onPressed: () {
              setState(() {
                _selectedPreset = option;
                _lastReport = null;
                _copiedSummary = false;
              });
            },
            child: Text(t.qaPresetLabel(option.presetId)),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required EditingBayPalette palette,
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    bool primary = false,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _kMinTouch,
            minHeight: _kMinTouch,
          ),
          child: OutlinedButton(
            key: key,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(_kMinTouch, _kMinTouch),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
              ),
              backgroundColor: primary
                  ? Color(palette.surfaceRaised)
                  : Color(palette.surface),
              foregroundColor: primary
                  ? Color(palette.accent)
                  : Color(palette.textPrimary),
              side: BorderSide(
                color: Color(primary ? palette.accent : palette.hairline),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: onPressed,
            child: Text(label),
          ),
        ),
      ),
    );
  }

  Future<void> _copySummary(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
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
    final protectedCount = cues.where((c) => c.manualFields.isNotEmpty).length;
    final report =
        _lastReport ??
        doc.CaptionQaEngine(preset: _selectedPreset.toPreset())
            .inspect(_toQaCues(cues));

    final String statusBadgeLabel;
    final int statusBadgeColor;
    if (cues.isEmpty) {
      statusBadgeLabel = t.qaStatusEmpty;
      statusBadgeColor = palette.textSecondary;
    } else if (report.errorCount > 0) {
      statusBadgeLabel = t.qaStatusError;
      statusBadgeColor = palette.statusError;
    } else if (report.warningCount > 0) {
      statusBadgeLabel = t.qaStatusWarn;
      statusBadgeColor = palette.statusWarn;
    } else {
      statusBadgeLabel = t.qaStatusPassed;
      statusBadgeColor = palette.statusOk;
    }
    final statusMessage = _statusMessageBuilder?.call(t);

    final bool canCopySummary = cues.isNotEmpty;
    final String? summaryText = canCopySummary
        ? CaptionQaAutoFixPanel.buildDeterministicQaSummary(
            preset: _selectedPreset,
            cueCount: cues.length,
            protectedCount: protectedCount,
            errorCount: report.errorCount,
            warningCount: report.warningCount,
            affectedCueCount: report.affectedCueIds.length,
            violationCodes: [for (final v in report.violations) v.code],
          )
        : null;

    return Container(
      key: const Key('c6-qa-panel'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        border: Border.all(color: Color(palette.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                t.qaTitle,
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: CaptionQaAutoFixPanel.statusBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Color(palette.surfaceRaised),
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
                  key: CaptionQaAutoFixPanel.copySummaryButtonKey,
                  label: t.copyQaSummaryButton,
                  onPressed: () => _copySummary(summaryText!),
                ),
              if (canCopySummary && _copiedSummary)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: CaptionQaAutoFixPanel.copiedBadgeKey,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Color(palette.surfaceRaised),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(color: Color(palette.statusOk)),
                    ),
                    child: Text(
                      t.copiedQaSummaryBadge,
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in CaptionQaPresetOption.values)
                _presetButton(option, palette, t),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _actionButton(
                palette: palette,
                key: const Key('c6-qa-inspect-btn'),
                label: t.runQaInspectButton,
                onPressed: () => _runInspect(cues),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c6-qa-autofix-btn'),
                label: t.runAutoFixButton,
                primary: true,
                onPressed: () => _runAutoFix(document, cues),
              ),
              _actionButton(
                palette: palette,
                key: const Key('c6-qa-undo-btn'),
                label: t.undo,
                onPressed: widget.controller.session.canUndo
                    ? () {
                        widget.controller.session.undo();
                        setState(() {
                          _lastReport = null;
                          _statusMessageBuilder = (s) => s.qaUndoStatus;
                          _statusIsError = false;
                          _copiedSummary = false;
                        });
                      }
                    : null,
              ),
              _actionButton(
                palette: palette,
                key: const Key('c6-qa-redo-btn'),
                label: t.redo,
                onPressed: widget.controller.session.canRedo
                    ? () {
                        widget.controller.session.redo();
                        setState(() {
                          _lastReport = null;
                          _statusMessageBuilder = (s) => s.qaRedoStatus;
                          _statusIsError = false;
                          _copiedSummary = false;
                        });
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (cues.isEmpty)
            Container(
              key: CaptionQaAutoFixPanel.emptyCardKey,
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: Color(palette.hairline)),
              ),
              child: Text(
                t.qaEmptyHint,
                key: const Key('c6-qa-empty-state'),
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              ),
            )
          else ...[
            Text(
              t.qaSummaryLine(
                presetId: _selectedPreset.presetId,
                cueCount: cues.length,
                protectedCount: protectedCount,
                errorCount: report.errorCount,
                warningCount: report.warningCount,
                affectedCount: report.affectedCueIds.length,
              ),
              key: const Key('c6-qa-summary'),
              style: TextStyle(
                color: Color(palette.textPrimary),
                fontSize: 12,
              ),
            ),
            if (report.violations.isNotEmpty) ...[
              const SizedBox(height: 6),
              Column(
                key: const Key('c6-qa-violations'),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final v in report.violations.take(6))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '[${v.severity.name}] ${v.cueIds.join(",")} · ${v.code}: ${v.message}',
                        style: TextStyle(
                          color: Color(
                            v.severity == doc.CaptionQaSeverity.error
                                ? palette.statusError
                                : palette.statusWarn,
                          ),
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
          if (statusMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              statusMessage,
              key: const Key('c6-qa-status'),
              style: TextStyle(
                color: Color(
                  _statusIsError ? palette.statusError : palette.statusOk,
                ),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Directionality(
            key: CaptionQaAutoFixPanel.qaTechnicalLtrKey,
            textDirection: TextDirection.ltr,
            child: Text(
              t.qaHonestyLocksLine,
              key: const Key('c6-qa-honesty-locks'),
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
