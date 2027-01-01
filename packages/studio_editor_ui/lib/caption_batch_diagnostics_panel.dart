/// Slice C2 / C20 (2026-12-25): CapCut-style batch caption list editor,
/// 4-state inline cue filter, I-010 diagnostics strip, and in-memory read-only
/// SRT/VTT/ASS sidecar export preview with deterministic summary copy.
///
/// Web-safe pure Flutter/Dart using material_ui, flutter/services, and
/// EditingBayTokens only: no host file I/O, no modal dialogs, no hardcoded hex
/// colors, and no wall-clock or async timer dependencies.
///
/// Never burns subtitles into MP4 or preview frames (`styleEffectId` stays
/// `null`). Preserves ASR manual-edit protection (`MANUAL_FIELD_LOCKED`) and
/// `CaptionStore` fail-closed admission.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'caption_batch_i18n.dart';
import 'caption_batch_pro_timeline_i18n.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;

/// Supported sidecar export preview modes.
enum CaptionSidecarPreviewMode {
  srt(doc.CaptionFormat.srt, false),
  vtt(doc.CaptionFormat.vtt, false),
  assStatic(doc.CaptionFormat.ass, false),
  assAnimated(doc.CaptionFormat.ass, true);

  const CaptionSidecarPreviewMode(this.format, this.includeMotion);

  final doc.CaptionFormat format;
  final bool includeMotion;

  String get label => localizedLabel(StudioUiLocale.zhHans);

  String localizedLabel(StudioUiLocale locale) =>
      CaptionBatchProTimelineStrings(locale).previewModeLabel(name);
}

/// CapCut-aligned inline cue filter modes for [CaptionBatchDiagnosticsPanel].
enum CaptionBatchCueFilter {
  all,
  manual,
  unlocked,
  overlaps;

  String get label => localizedLabel(StudioUiLocale.zhHans);

  String localizedLabel(StudioUiLocale locale) =>
      CaptionBatchProTimelineStrings(locale).cueFilterLabel(name);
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

  static const Key statusBadgeKey = Key('caption-batch-status-badge');
  static const Key emptyCardKey = Key('caption-batch-empty-card');
  static const Key filterAllKey = Key('caption-batch-filter-all');
  static const Key filterManualKey = Key('caption-batch-filter-manual');
  static const Key filterUnlockedKey = Key('caption-batch-filter-unlocked');
  static const Key filterOverlapsKey = Key('caption-batch-filter-overlaps');
  static const Key filterEmptyKey = Key('caption-batch-filter-empty');
  static const Key copyPreviewButtonKey = Key(
    'caption-batch-copy-preview-button',
  );
  static const Key copiedBadgeKey = Key('caption-batch-copied-badge');
  static const Key searchInputKey = Key('caption-batch-search-input');
  static const Key searchClearButtonKey = Key('caption-batch-search-clear');
  static const Key findInputKey = Key('caption-batch-find-input');
  static const Key replaceInputKey = Key('caption-batch-replace-input');
  static const Key caseSensitiveToggleKey = Key(
    'caption-batch-find-case-sensitive',
  );
  static const Key replaceAllButtonKey = Key(
    'caption-batch-replace-all-button',
  );
  static const Key shiftMinus500Key = Key('caption-batch-shift-minus-500');
  static const Key shiftMinus100Key = Key('caption-batch-shift-minus-100');
  static const Key shiftPlus100Key = Key('caption-batch-shift-plus-100');
  static const Key shiftPlus500Key = Key('caption-batch-shift-plus-500');
  static const Key splitCueButtonKey = Key('caption-batch-split-cue-button');
  static const Key mergeNextCueButtonKey = Key(
    'caption-batch-merge-next-cue-button',
  );
  static const Key insertCueButtonKey = Key('caption-batch-insert-cue-button');
  static const Key deleteCueButtonKey = Key('caption-batch-delete-cue-button');
  static const Key resolveOverlapsButtonKey = Key(
    'caption-batch-resolve-overlaps-button',
  );
  static const Key importFormatSrtKey = Key('caption-batch-import-format-srt');
  static const Key importFormatVttKey = Key('caption-batch-import-format-vtt');
  static const Key importFormatAssKey = Key('caption-batch-import-format-ass');
  static const Key importModeReplaceUnlockedKey = Key(
    'caption-batch-import-mode-replace-unlocked',
  );
  static const Key importModeAppendKey = Key(
    'caption-batch-import-mode-append',
  );
  static const Key importModeStrictKey = Key(
    'caption-batch-import-mode-strict',
  );
  static const Key importTextInputKey = Key('caption-batch-import-text-input');
  static const Key importApplyButtonKey = Key(
    'caption-batch-import-apply-button',
  );
  static const Key importResultKey = Key('caption-batch-import-result');
  static const Key stylePresetStandardKey = Key(
    'caption-batch-style-preset-standard',
  );
  static const Key stylePresetHighContrastKey = Key(
    'caption-batch-style-preset-high-contrast',
  );
  static const Key stylePresetTopNoteKey = Key(
    'caption-batch-style-preset-top-note',
  );
  static const Key styleApplySelectedButtonKey = Key(
    'caption-batch-style-apply-selected',
  );
  static const Key styleApplyAllButtonKey = Key(
    'caption-batch-style-apply-all',
  );
  static const Key styleClearAllButtonKey = Key(
    'caption-batch-style-clear-all',
  );
  static const Key styleAuditSummaryKey = Key(
    'caption-batch-style-audit-summary',
  );
  static const Key styleResultKey = Key('caption-batch-style-result');
  static const Key panelRootKey = Key('caption-batch-panel-root');
  static const Key fpsBadgeLtrKey = Key('caption-batch-fps-ltr');
  static const Key importInputLtrKey = Key('caption-batch-import-input-ltr');
  static const Key sidecarPreviewLtrKey = Key('caption-batch-sidecar-preview-ltr');
  static Key cueTimecodeLtrKey(String cueId) =>
      Key('caption-batch-cue-timecode-ltr-$cueId');
  static Key cueStyleBadgeKey(String cueId) =>
      Key('caption-batch-cue-style-badge-$cueId');

  /// Pure batch find & replace planner. Matched cues are updated via
  /// `cue.editText(..., automatic: false)` so `'text'` is automatically added
  /// to `manualFields` and protected against future ASR overwrites.
  static ({
    List<doc.CaptionCue> cues,
    int matchedCues,
    int totalReplacements,
  }) planBatchFindReplace(
    List<doc.CaptionCue> cues, {
    required String query,
    required String replacement,
    bool caseSensitive = false,
  }) {
    if (query.isEmpty) {
      return (cues: cues, matchedCues: 0, totalReplacements: 0);
    }
    final pattern = RegExp(RegExp.escape(query), caseSensitive: caseSensitive);
    var matchedCues = 0;
    var totalReplacements = 0;
    final updated = <doc.CaptionCue>[];
    for (final cue in cues) {
      final matches = pattern.allMatches(cue.text).length;
      if (matches == 0) {
        updated.add(cue);
        continue;
      }
      final nextText = cue.text.replaceAll(pattern, replacement);
      if (nextText == cue.text) {
        updated.add(cue);
        continue;
      }
      matchedCues += 1;
      totalReplacements += matches;
      updated.add(cue.editText(nextText, automatic: false));
    }
    return (
      cues: updated,
      matchedCues: matchedCues,
      totalReplacements: totalReplacements,
    );
  }

  /// Pure exact-rational batch timing shift planner. Fails closed if any cue's
  /// shifted start would be `< 0`, returning that cue's id in
  /// `outOfBoundsCueId` without truncating or mutating cues.
  static ({List<doc.CaptionCue> cues, String? outOfBoundsCueId})
  planBatchTimingShift(
    List<doc.CaptionCue> cues, {
    required int deltaMs,
  }) {
    if (cues.isEmpty || deltaMs == 0) {
      return (cues: cues, outOfBoundsCueId: null);
    }
    final delta = doc.Q.of(deltaMs, 1000);
    final zero = doc.Q.of(0);
    final shifted = <doc.CaptionCue>[];
    for (final cue in cues) {
      final nextStart = cue.range.start + delta;
      if (nextStart < zero) {
        return (cues: cues, outOfBoundsCueId: cue.id);
      }
      shifted.add(
        doc.CaptionCue(
          cue.id,
          doc.TimeRange(nextStart, cue.range.duration),
          cue.text,
          language: cue.language,
          manualFields: cue.manualFields,
          anchorKind: cue.anchorKind,
          anchorClipId: cue.anchorClipId,
          anchorRange: cue.anchorRange,
        ),
      );
    }
    return (cues: shifted, outOfBoundsCueId: null);
  }

  /// Pure CapCut-style cue split planner.
  ///
  /// Uses [playhead] when it lies strictly inside the selected cue's
  /// `[start, end)` range; otherwise falls back to the exact rational midpoint.
  /// Multi-line text splits at the line boundary; single-line text stays intact
  /// on both halves so Emoji and RTL grapheme clusters are never corrupted.
  /// Marks both halves with `'timing'` and `'text'` in `manualFields` to
  /// prevent future ASR overwrites.
  static ({
    List<doc.CaptionCue> cues,
    String? rightCueId,
    doc.Q? splitAt,
    String? errorMessage,
  }) planSplitSelectedCue(
    List<doc.CaptionCue> cues, {
    required String targetId,
    required doc.Q playhead,
  }) {
    final idx = cues.indexWhere((c) => c.id == targetId);
    if (idx < 0) {
      return (
        cues: cues,
        rightCueId: null,
        splitAt: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).splitTargetNotFound(targetId),
      );
    }
    final cue = cues[idx];
    final zero = doc.Q.of(0);
    if (cue.range.duration <= zero) {
      return (
        cues: cues,
        rightCueId: null,
        splitAt: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).splitDurationTooShort,
      );
    }
    final usePlayhead =
        playhead > cue.range.start && playhead < cue.range.end;
    final at = usePlayhead
        ? playhead
        : cue.range.start + (cue.range.duration * doc.Q.of(1, 2));
    if (at <= cue.range.start || at >= cue.range.end) {
      return (
        cues: cues,
        rightCueId: null,
        splitAt: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).splitPointOutOfRange,
      );
    }
    final existingIds = <String>{for (final c in cues) c.id};
    var suffix = 2;
    var rightId = '$targetId-p$suffix';
    while (existingIds.contains(rightId)) {
      suffix += 1;
      rightId = '$targetId-p$suffix';
    }
    final lines = cue.text.split('\n');
    final String leftText;
    final String rightText;
    if (lines.length >= 2) {
      final splitLine = lines.length ~/ 2;
      leftText = lines.sublist(0, splitLine).join('\n');
      rightText = lines.sublist(splitLine).join('\n');
    } else {
      final clusters = cue.text.characters.toList(growable: false);
      if (clusters.length <= 1) {
        return (
          cues: cues,
          rightCueId: null,
          splitAt: null,
          errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).splitSingleGrapheme,
        );
      }
      final ratio = (at - cue.range.start) / cue.range.duration;
      final rawIdx =
          ((ratio.n * BigInt.from(clusters.length) +
                  (ratio.d ~/ BigInt.two)) ~/
              ratio.d)
              .toInt();
      final targetIdx = rawIdx.clamp(1, clusters.length - 1);
      final spaceCandidates = <int>[
        for (var i = 1; i < clusters.length - 1; i++)
          if (clusters[i].trim().isEmpty &&
              clusters.sublist(0, i).join().trim().isNotEmpty &&
              clusters.sublist(i + 1).join().trim().isNotEmpty)
            i,
      ];
      if (spaceCandidates.isNotEmpty) {
        var bestSpace = spaceCandidates.first;
        var bestDist = (bestSpace - targetIdx).abs();
        for (final idxCandidate in spaceCandidates.skip(1)) {
          final dist = (idxCandidate - targetIdx).abs();
          if (dist < bestDist) {
            bestSpace = idxCandidate;
            bestDist = dist;
          }
        }
        leftText = clusters.sublist(0, bestSpace).join().trimRight();
        rightText = clusters.sublist(bestSpace + 1).join().trimLeft();
      } else {
        leftText = clusters.sublist(0, targetIdx).join();
        rightText = clusters.sublist(targetIdx).join();
      }
    }
    final parts = cue.split(at, rightId);
    final leftPart = parts[0];
    final rightPart = parts[1];
    final leftCue = doc.CaptionCue(
      leftPart.id,
      leftPart.range,
      leftText,
      language: leftPart.language,
      manualFields: {...leftPart.manualFields, 'timing', 'text'},
      anchorKind: leftPart.anchorKind,
      anchorClipId: leftPart.anchorClipId,
      anchorRange: leftPart.anchorRange,
    );
    final rightCue = doc.CaptionCue(
      rightPart.id,
      rightPart.range,
      rightText,
      language: rightPart.language,
      manualFields: {...rightPart.manualFields, 'timing', 'text'},
      anchorKind: rightPart.anchorKind,
      anchorClipId: rightPart.anchorClipId,
      anchorRange: rightPart.anchorRange,
    );
    final updated = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      leftCue,
      rightCue,
      ...cues.sublist(idx + 1),
    ];
    return (
      cues: updated,
      rightCueId: rightId,
      splitAt: at,
      errorMessage: null,
    );
  }

  /// Pure CapCut-style adjacent cue merge planner.
  ///
  /// Merges [targetId] with the immediately following cue in the caption list,
  /// preserving exact rational bounds, concatenating text with `'\n'`, and
  /// unioning `manualFields` with `'text'` and `'timing'` for ASR protection.
  /// Fails closed when [targetId] is missing or already the last cue.
  static ({
    List<doc.CaptionCue> cues,
    String? mergedNextCueId,
    String? errorMessage,
  }) planMergeWithNextCue(
    List<doc.CaptionCue> cues, {
    required String targetId,
  }) {
    final idx = cues.indexWhere((c) => c.id == targetId);
    if (idx < 0) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).mergeTargetNotFound(targetId),
      );
    }
    if (idx + 1 >= cues.length) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).mergeLastCue,
      );
    }
    final first = cues[idx];
    final second = cues[idx + 1];
    final start = first.range.start <= second.range.start
        ? first.range.start
        : second.range.start;
    final end = first.range.end >= second.range.end
        ? first.range.end
        : second.range.end;
    final duration = end - start;
    if (duration <= doc.Q.of(0)) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).mergeInvalidDuration,
      );
    }
    final mergedText = _joinMergedCaptionText(first.text, second.text);
    if (mergedText.length > 4096) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).mergeExceedsMaxLength,
      );
    }
    var mergedAnchorKind = 'absolute';
    String? mergedAnchorClipId;
    doc.TimeRange? mergedAnchorRange;
    if (first.anchorKind == second.anchorKind &&
        (first.anchorKind == 'clipLocal' || first.anchorKind == 'source') &&
        first.anchorClipId != null &&
        first.anchorClipId == second.anchorClipId &&
        first.anchorRange != null &&
        second.anchorRange != null) {
      final aStart = first.anchorRange!.start <= second.anchorRange!.start
          ? first.anchorRange!.start
          : second.anchorRange!.start;
      final aEnd = first.anchorRange!.end >= second.anchorRange!.end
          ? first.anchorRange!.end
          : second.anchorRange!.end;
      final aDuration = aEnd - aStart;
      if (aDuration > doc.Q.of(0)) {
        mergedAnchorKind = first.anchorKind;
        mergedAnchorClipId = first.anchorClipId;
        mergedAnchorRange = doc.TimeRange(aStart, aDuration);
      }
    }
    final mergedCue = doc.CaptionCue(
      first.id,
      doc.TimeRange(start, duration),
      mergedText,
      language: first.language,
      manualFields: {
        ...first.manualFields,
        ...second.manualFields,
        'text',
        'timing',
      },
      anchorKind: mergedAnchorKind,
      anchorClipId: mergedAnchorClipId,
      anchorRange: mergedAnchorRange,
    );
    final updated = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      mergedCue,
      ...cues.sublist(idx + 2),
    ];
    return (
      cues: updated,
      mergedNextCueId: second.id,
      errorMessage: null,
    );
  }

  static bool _isCjkOrIdeograph(int rune) {
    return (rune >= 0x3400 && rune <= 0x4DBF) ||
        (rune >= 0x4E00 && rune <= 0x9FFF) ||
        (rune >= 0xF900 && rune <= 0xFAFF) ||
        (rune >= 0x3040 && rune <= 0x30FF) ||
        (rune >= 0xAC00 && rune <= 0xD7AF);
  }

  static String _joinMergedCaptionText(String left, String right) {
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;
    if (left.contains('\n') || right.contains('\n')) {
      return '$left\n$right';
    }
    if (_isCjkOrIdeograph(left.runes.last) &&
        _isCjkOrIdeograph(right.runes.first)) {
      return '$left$right';
    }
    if (left.endsWith(' ') || right.startsWith(' ')) {
      return '$left$right';
    }
    return '$left $right';
  }

  /// Pure planner that inserts a new caption cue at [playhead] (clamped to
  /// `>= 0`) with a deterministic non-colliding ID, sorted by `range.start`,
  /// and marked with `'text'` and `'timing'` in `manualFields` to protect
  /// against future ASR overwrites.
  static ({
    List<doc.CaptionCue> cues,
    String? insertedCueId,
    doc.Q? startAt,
    String? errorMessage,
  }) planInsertCueAtPlayhead(
    List<doc.CaptionCue> cues, {
    required doc.Q playhead,
    doc.Q? defaultDuration,
    String? defaultText,
  }) {
    final zero = doc.Q.of(0);
    final start = playhead < zero ? zero : playhead;
    final desiredDuration = (defaultDuration != null && defaultDuration > zero)
        ? defaultDuration
        : doc.Q.of(2);
    for (final existing in cues) {
      if (start >= existing.range.start && start < existing.range.end) {
        return (
          cues: cues,
          insertedCueId: null,
          startAt: null,
          errorMessage:
              const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).insertPlayheadInsideExisting(existing.id),
        );
      }
    }
    var duration = desiredDuration;
    for (final existing in cues) {
      if (existing.range.start > start) {
        final gap = existing.range.start - start;
        if (gap < duration) {
          duration = gap;
        }
      }
    }
    if (duration <= zero) {
      return (
        cues: cues,
        insertedCueId: null,
        startAt: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).insertNoAvailableGap,
      );
    }
    final existingIds = <String>{for (final c in cues) c.id};
    var seq = 1;
    var nextId = 'cap-$seq';
    while (existingIds.contains(nextId)) {
      seq += 1;
      nextId = 'cap-$seq';
    }
    final inserted = doc.CaptionCue(
      nextId,
      doc.TimeRange(start, duration),
      defaultText ??
          const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans)
              .defaultNewCueText,
      manualFields: const {'text', 'timing'},
    );
    final updated = <doc.CaptionCue>[...cues, inserted]
      ..sort((a, b) {
        final cmp = a.range.start.compareTo(b.range.start);
        if (cmp != 0) return cmp;
        return a.id.compareTo(b.id);
      });
    return (
      cues: updated,
      insertedCueId: nextId,
      startAt: start,
      errorMessage: null,
    );
  }

  /// Pure planner that removes [targetId] and returns the adjacent cue ID to
  /// focus next, or `null` when the list becomes empty. Fails closed when
  /// [targetId] is not found.
  static ({
    List<doc.CaptionCue> cues,
    String? nextSelectedCueId,
    String? errorMessage,
  }) planDeleteSelectedCue(
    List<doc.CaptionCue> cues, {
    required String targetId,
  }) {
    final idx = cues.indexWhere((c) => c.id == targetId);
    if (idx < 0) {
      return (
        cues: cues,
        nextSelectedCueId: null,
        errorMessage: const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).deleteTargetNotFound(targetId),
      );
    }
    final updated = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      ...cues.sublist(idx + 1),
    ];
    final String? nextSelected;
    if (updated.isEmpty) {
      nextSelected = null;
    } else if (idx < updated.length) {
      nextSelected = updated[idx].id;
    } else {
      nextSelected = updated.last.id;
    }
    return (
      cues: updated,
      nextSelectedCueId: nextSelected,
      errorMessage: null,
    );
  }

  /// Pure exact-rational overlap resolver.
  ///
  /// Trims each earlier overlapping cue's `end` to the next cue's `start`
  /// using exact `doc.Q` arithmetic, marks `'timing'` in `manualFields`, and
  /// proportionally trims valid clip/source `anchorRange` (falling back to
  /// `'absolute'` if anchor duration cannot remain positive).
  ///
  /// Fails closed without dropping any cue when two cues share the same start
  /// time (`next.range.start <= prev.range.start`), returning both IDs in
  /// `errorMessage`.
  static ({
    List<doc.CaptionCue> cues,
    int fixedCount,
    String? errorMessage,
  }) planResolveCaptionOverlaps(List<doc.CaptionCue> cues) {
    if (cues.length < 2) {
      return (cues: cues, fixedCount: 0, errorMessage: null);
    }
    final sorted = List<doc.CaptionCue>.of(cues)
      ..sort((a, b) {
        final cmp = a.range.start.compareTo(b.range.start);
        if (cmp != 0) return cmp;
        return a.id.compareTo(b.id);
      });
    final zero = doc.Q.of(0);
    var fixedCount = 0;
    final resolved = <doc.CaptionCue>[];
    for (var i = 0; i < sorted.length; i++) {
      final current = sorted[i];
      if (i + 1 >= sorted.length) {
        resolved.add(current);
        continue;
      }
      final next = sorted[i + 1];
      if (current.range.end <= next.range.start) {
        resolved.add(current);
        continue;
      }
      final trimmedDuration = next.range.start - current.range.start;
      if (trimmedDuration <= zero) {
        return (
          cues: cues,
          fixedCount: 0,
          errorMessage:
              const CaptionBatchProTimelineStrings(StudioUiLocale.zhHans).overlapSameStartBlocked(current.id, next.id),
        );
      }
      var nextAnchorKind = current.anchorKind;
      var nextAnchorClipId = current.anchorClipId;
      var nextAnchorRange = current.anchorRange;
      if ((current.anchorKind == 'clipLocal' ||
              current.anchorKind == 'source') &&
          current.anchorRange != null &&
          current.range.duration > zero) {
        final ratio = trimmedDuration / current.range.duration;
        final nextAnchorDuration = current.anchorRange!.duration * ratio;
        if (nextAnchorDuration > zero) {
          nextAnchorRange = doc.TimeRange(
            current.anchorRange!.start,
            nextAnchorDuration,
          );
        } else {
          nextAnchorKind = 'absolute';
          nextAnchorClipId = null;
          nextAnchorRange = null;
        }
      }
      fixedCount += 1;
      resolved.add(
        doc.CaptionCue(
          current.id,
          doc.TimeRange(current.range.start, trimmedDuration),
          current.text,
          language: current.language,
          manualFields: {...current.manualFields, 'timing'},
          anchorKind: nextAnchorKind,
          anchorClipId: nextAnchorClipId,
          anchorRange: nextAnchorRange,
        ),
      );
    }
    return (cues: resolved, fixedCount: fixedCount, errorMessage: null);
  }

  /// Permanent anti-whitewash honesty locks included in every deterministic
  /// sidecar export preview summary.
  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyNoBurnIn=true',
    'asrManualEditProtected=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'sixPlatformHardwareVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  /// Pure, deterministic, zero-clock sidecar preview summary text.
  static String buildDeterministicPreviewSummaryText({
    required CaptionSidecarPreviewMode mode,
    required int cueCount,
    required int overlapCount,
    required int fpsNum,
    required int fpsDen,
    required List<String> warningLines,
    required String previewText,
  }) {
    final buf = StringBuffer()
      ..writeln('schema=studio.captionBatchSidecarPreview.v1')
      ..writeln('mode=${mode.name}')
      ..writeln('modeLabel=${mode.label}')
      ..writeln('cueCount=$cueCount')
      ..writeln('overlapCount=$overlapCount')
      ..writeln('fps=$fpsNum/$fpsDen')
      ..writeln('warningCount=${warningLines.length}');
    for (var i = 0; i < warningLines.length; i++) {
      buf.writeln('warning[$i]=${warningLines[i]}');
    }
    for (final lock in permanentHonestyLocks) {
      buf.writeln('honestyLock=$lock');
    }
    buf
      ..writeln('--- SIDECAR PREVIEW ---')
      ..write(previewText);
    return buf.toString();
  }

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
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _findController = TextEditingController();
  final TextEditingController _replaceController = TextEditingController();
  String _searchQuery = '';
  bool _caseSensitive = false;
  final TextEditingController _importTextController = TextEditingController();
  doc.CaptionFormat _importFormat = doc.CaptionFormat.srt;
  doc.CaptionSidecarImportMergeMode _importMode =
      doc.CaptionSidecarImportMergeMode.appendNonOverlapping;
  String Function(CaptionBatchProTimelineStrings)? _importResultBuilder;
  bool _importResultIsError = false;
  String _selectedStylePresetId = 'standard';
  String Function(CaptionBatchProTimelineStrings)? _styleResultBuilder;
  bool _styleResultIsError = false;
  String? _selectedCueId;
  String? _lastSyncedCueText;
  CaptionSidecarPreviewMode _previewMode = CaptionSidecarPreviewMode.srt;
  CaptionBatchCueFilter _cueFilter = CaptionBatchCueFilter.all;
  bool _copiedSummary = false;
  String Function(CaptionBatchProTimelineStrings)? _statusBuilder;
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
    if (oldWidget.controller != widget.controller ||
        oldWidget.assFontPolicy != widget.assFontPolicy ||
        oldWidget.diagnosticCuesOverride != widget.diagnosticCuesOverride) {
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onControllerChanged);
    _textController.dispose();
    _searchController.dispose();
    _findController.dispose();
    _replaceController.dispose();
    _importTextController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
    });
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
      _copiedSummary = false;
      _statusBuilder = null;
      _statusIsError = false;
    });
  }

  void _selectFilter(CaptionBatchCueFilter filter) {
    setState(() {
      _cueFilter = filter;
      _copiedSummary = false;
    });
  }

  void _selectPreviewMode(CaptionSidecarPreviewMode mode) {
    setState(() {
      _previewMode = mode;
      _copiedSummary = false;
    });
  }

  void _copyDeterministicSummary(String summaryText) {
    Clipboard.setData(ClipboardData(text: summaryText));
    setState(() {
      _copiedSummary = true;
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
      okMessage: CaptionBatchProTimelineStrings.of(context).savedManualEdit(targetId),
      idPrefix: 'caption_batch_manual',
    );
    setState(() {
      _copiedSummary = false;
      _statusBuilder = outcome.ok
          ? (c51) => c51.savedManualEdit(targetId)
          : (_) => '${outcome.code}: ${outcome.message}';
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
            CaptionBatchProTimelineStrings.of(context).simulatedAsrText,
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
      okMessage: CaptionBatchProTimelineStrings.of(context).asrUpdatedUnlocked(targetId),
      idPrefix: 'caption_batch_asr',
    );
    setState(() {
      _copiedSummary = false;
      _statusBuilder = outcome.ok
          ? (c51) => c51.asrUpdatedUnlocked(targetId)
          : (c51) => c51.asrProtectedManual('${outcome.code}');
      _statusIsError = !outcome.ok;
    });
  }

  void _undo() {
    widget.controller.session.undo();
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusBuilder = (c51) => c51.undoneOneStep;
      _statusIsError = false;
    });
  }

  void _redo() {
    widget.controller.session.redo();
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusBuilder = (c51) => c51.redoneOneStep;
      _statusIsError = false;
    });
  }

  void _applyBatchFindReplace(List<doc.CaptionCue> cues) {
    final query = _findController.text;
    if (query.isEmpty) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.enterFindKeyword;
        _statusIsError = true;
      });
      return;
    }
    final plan = CaptionBatchDiagnosticsPanel.planBatchFindReplace(
      cues,
      query: query,
      replacement: _replaceController.text,
      caseSensitive: _caseSensitive,
    );
    if (plan.matchedCues == 0) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.findNoMatch(query);
        _statusIsError = true;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: CaptionBatchProTimelineStrings.of(context).batchReplaced(
        plan.matchedCues,
        plan.totalReplacements,
      ),
      idPrefix: 'caption_batch_replace',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusBuilder = outcome.ok
          ? (c51) => c51.batchReplaced(plan.matchedCues, plan.totalReplacements)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applyBatchTimingShift(List<doc.CaptionCue> cues, int deltaMs) {
    if (cues.isEmpty) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.shiftNoCues;
        _statusIsError = true;
      });
      return;
    }
    final plan = CaptionBatchDiagnosticsPanel.planBatchTimingShift(
      cues,
      deltaMs: deltaMs,
    );
    if (plan.outOfBoundsCueId != null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.shiftOutOfBounds(plan.outOfBoundsCueId!);
        _statusIsError = true;
      });
      return;
    }
    final sign = deltaMs > 0 ? '+' : '';
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: CaptionBatchProTimelineStrings.of(context).shiftedTrack(
        cues.length,
        sign,
        deltaMs,
      ),
      idPrefix: 'caption_batch_shift',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusBuilder = outcome.ok
          ? (c51) => c51.shiftedTrack(cues.length, sign, deltaMs)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applySplitSelectedCue(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.selectCueToSplit;
        _statusIsError = true;
      });
      return;
    }
    final playhead = doc.Q.of(widget.controller.session.playheadUs, 1000000);
    final plan = CaptionBatchDiagnosticsPanel.planSplitSelectedCue(
      cues,
      targetId: targetId,
      playhead: playhead,
    );
    if (plan.errorMessage != null || plan.rightCueId == null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => plan.errorMessage ?? c51.cannotSplitCurrent;
        _statusIsError = true;
      });
      return;
    }
    final splitTimeStr = _formatRationalTime(plan.splitAt!);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: CaptionBatchProTimelineStrings.of(context).splitSucceeded(
        targetId,
        plan.rightCueId!,
        splitTimeStr,
      ),
      idPrefix: 'caption_batch_split',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusBuilder = outcome.ok
          ? (c51) => c51.splitSucceeded(targetId, plan.rightCueId!, splitTimeStr)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applyMergeWithNextCue(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.selectCueToMerge;
        _statusIsError = true;
      });
      return;
    }
    final plan = CaptionBatchDiagnosticsPanel.planMergeWithNextCue(
      cues,
      targetId: targetId,
    );
    if (plan.errorMessage != null || plan.mergedNextCueId == null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => plan.errorMessage ?? c51.cannotMergeNext;
        _statusIsError = true;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: CaptionBatchProTimelineStrings.of(context).mergeSucceeded(
        targetId,
        plan.mergedNextCueId!,
      ),
      idPrefix: 'caption_batch_merge',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusBuilder = outcome.ok
          ? (c51) => c51.mergeSucceeded(targetId, plan.mergedNextCueId!)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applyInsertCueAtPlayhead(List<doc.CaptionCue> cues) {
    final playhead = doc.Q.of(widget.controller.session.playheadUs, 1000000);
    final currentC51 = CaptionBatchProTimelineStrings.of(context);
    final defaultText = currentC51.defaultNewCueText;
    final plan = CaptionBatchDiagnosticsPanel.planInsertCueAtPlayhead(
      cues,
      playhead: playhead,
      defaultText: defaultText,
    );
    if (plan.errorMessage != null ||
        plan.insertedCueId == null ||
        plan.startAt == null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => plan.errorMessage ?? c51.cannotInsertAtPlayhead;
        _statusIsError = true;
      });
      return;
    }
    final startStr = _formatRationalTime(plan.startAt!);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: currentC51.insertSucceeded(startStr, plan.insertedCueId!),
      idPrefix: 'caption_batch_insert',
    );
    setState(() {
      _copiedSummary = false;
      if (outcome.ok) {
        _selectedCueId = plan.insertedCueId;
        _textController.text = defaultText;
      } else {
        _syncSelectionFromDocument();
      }
      _statusBuilder = outcome.ok
          ? (c51) => c51.insertSucceeded(startStr, plan.insertedCueId!)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applyDeleteSelectedCue(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.selectCueToDelete;
        _statusIsError = true;
      });
      return;
    }
    final plan = CaptionBatchDiagnosticsPanel.planDeleteSelectedCue(
      cues,
      targetId: targetId,
    );
    if (plan.errorMessage != null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (_) => plan.errorMessage!;
        _statusIsError = true;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: CaptionBatchProTimelineStrings.of(context).deleteSucceeded(targetId),
      idPrefix: 'caption_batch_delete',
    );
    setState(() {
      _copiedSummary = false;
      if (outcome.ok) {
        _selectedCueId = plan.nextSelectedCueId;
      }
      _syncSelectionFromDocument();
      _statusBuilder = outcome.ok
          ? (c51) => c51.deleteSucceeded(targetId)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applyResolveOverlaps(List<doc.CaptionCue> cues) {
    final plan = CaptionBatchDiagnosticsPanel.planResolveCaptionOverlaps(cues);
    if (plan.errorMessage != null) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (_) => plan.errorMessage!;
        _statusIsError = true;
      });
      return;
    }
    if (plan.fixedCount == 0) {
      setState(() {
        _copiedSummary = false;
        _statusBuilder = (c51) => c51.noOverlapsToFix;
        _statusIsError = false;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: CaptionBatchProTimelineStrings.of(context).fixedOverlaps(plan.fixedCount),
      idPrefix: 'caption_batch_resolve_overlaps',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusBuilder = outcome.ok
          ? (c51) => c51.fixedOverlaps(plan.fixedCount)
          : (_) => '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  doc.Q? _readSequenceDuration() {
    final sequences = widget.controller.nleDocument.toJson()['sequences'];
    if (sequences is! List || sequences.isEmpty) return null;
    final first = sequences.first;
    if (first is! Map<String, dynamic>) return null;
    final dur = first['duration'];
    if (dur is! Map<String, dynamic>) return null;
    final nRaw = dur['n'];
    final dRaw = dur['d'];
    if (nRaw == null || dRaw == null) return null;
    final n = nRaw is int ? BigInt.from(nRaw) : BigInt.tryParse('$nRaw');
    final d = dRaw is int ? BigInt.from(dRaw) : BigInt.tryParse('$dRaw');
    if (n == null || d == null || d <= BigInt.zero) return null;
    return doc.Q(n, d);
  }

  String Function(CaptionBatchProTimelineStrings) _formatImportBlockingBuilder(
    List<doc.CaptionSidecarPreflightIssue> issues,
  ) {
    if (issues.isEmpty) {
      return (c51) => c51.importNoValidCues;
    }
    final codes = issues.map((i) => i.code).toSet();
    if (codes.contains('CAPTION_TRACK_LOCKED')) {
      return (c51) => c51.importTrackLocked;
    }
    if (codes.contains('MANUAL_FIELD_LOCKED')) {
      return (c51) => c51.importStrictManualOverlap;
    }
    if (codes.any((c) => c.contains('OVERLAP'))) {
      return (c51) => c51.importOverlapBlocked;
    }
    if (codes.any((c) => c.contains('TOO_LARGE') || c.contains('LIMIT'))) {
      return (c51) => c51.importLimitExceeded;
    }
    return (c51) => c51.importNoValidCues;
  }

  void _setImportError(String Function(CaptionBatchProTimelineStrings) builder) {
    setState(() {
      _copiedSummary = false;
      _importResultBuilder = builder;
      _importResultIsError = true;
      _statusBuilder = builder;
      _statusIsError = true;
    });
  }

  void _applySidecarImport() {
    final rawText = _importTextController.text;
    if (rawText.trim().isEmpty) {
      _setImportError((c51) => c51.importPasteFirst);
      return;
    }
    final plan = doc.planCaptionSidecarImportMerge(
      widget.controller.nleDocument,
      _importFormat,
      rawText,
      mode: _importMode,
      fontPolicy: widget.assFontPolicy,
    );
    if (!plan.ok || plan.merged == null) {
      _setImportError(_formatImportBlockingBuilder(plan.blockingIssues));
      return;
    }
    // Fail-closed: never wipe unlocked cues when 0 valid cues were imported
    if (plan.importedCueIds.isEmpty) {
      if (plan.skippedCueIds.isNotEmpty) {
        _setImportError((c51) => c51.importAllProtectedOverlap);
      } else {
        _setImportError((c51) => c51.importNoValidCues);
      }
      return;
    }
    final importedIdSet = plan.importedCueIds.toSet();
    final importedCues = plan.merged!.cues
        .where((c) => importedIdSet.contains(c.id))
        .toList(growable: false);
    // Fail-closed: reject blank-body cues (e.g. timestamp-only SRT blocks)
    if (importedCues.any((c) => c.text.trim().isEmpty)) {
      _setImportError((c51) => c51.importBlankBody);
      return;
    }
    // Fail-closed: reject cues exceeding project sequence duration before commit
    final seqDuration = _readSequenceDuration();
    if (seqDuration != null &&
        importedCues.any((c) => c.range.end > seqDuration)) {
      _setImportError((c51) => c51.importExceedsProjectDuration);
      return;
    }

    String buildSummary(CaptionBatchProTimelineStrings c51) => c51.importSummary(
      importedCount: plan.importedCueIds.length,
      preservedManualCount: plan.preservedManualCueIds.length,
      droppedUnlockedCount: plan.droppedUnlockedCueIds.length,
      skippedCount: plan.skippedCueIds.length,
      warningDescriptions: plan.warningDescriptions,
    );
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(plan.merged!, automatic: false),
      okMessage: buildSummary(CaptionBatchProTimelineStrings.of(context)),
      idPrefix: 'caption_batch_sidecar_import',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      if (outcome.ok) {
        _importResultBuilder = buildSummary;
        _importResultIsError = false;
        _statusBuilder = buildSummary;
        _statusIsError = false;
      } else {
        String errBuilder(CaptionBatchProTimelineStrings c51) =>
            outcome.code == 'FIELD_LOCKED'
            ? c51.importTrackLocked
            : c51.importFailed(outcome.message);
        _importResultBuilder = errBuilder;
        _importResultIsError = true;
        _statusBuilder = errBuilder;
        _statusIsError = true;
      }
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

  Key _filterKeyFor(CaptionBatchCueFilter filter) {
    return switch (filter) {
      CaptionBatchCueFilter.all => CaptionBatchDiagnosticsPanel.filterAllKey,
      CaptionBatchCueFilter.manual =>
        CaptionBatchDiagnosticsPanel.filterManualKey,
      CaptionBatchCueFilter.unlocked =>
        CaptionBatchDiagnosticsPanel.filterUnlockedKey,
      CaptionBatchCueFilter.overlaps =>
        CaptionBatchDiagnosticsPanel.filterOverlapsKey,
    };
  }

  Widget _buildDiagBadge({
    required Key key,
    required String label,
    required int colorHex,
  }) {
    final palette = EditingBayPalette.of(context);
    final color = Color(colorHex);
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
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
    bool? selected,
  }) {
    final palette = EditingBayPalette.of(context);
    final button = ConstrainedBox(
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
          backgroundColor: primary
              ? Color(palette.accent)
              : Color(palette.surfaceRaised),
          foregroundColor: primary
              ? Color(palette.onAccent)
              : Color(palette.textPrimary),
          side: BorderSide(
            color: primary
                ? Color(palette.accent)
                : Color(palette.hairline),
          ),
        ),
        child: Text(label),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        selected: selected,
        child: button,
      ),
    );
  }

  Map<String, Object?> _currentStylePresetParams() {
    switch (_selectedStylePresetId) {
      case 'high_contrast':
        return const <String, Object?>{
          'presetId': 'high_contrast',
          'fontFamily': 'DejaVu Sans',
          'fontSize': 54.0,
          'outlinePx': 3.0,
          'shadowPx': 1.5,
          'alignment': 2,
          'primaryColor': '#FFE066',
          'outlineColor': '#000000',
        };
      case 'top_note':
        return const <String, Object?>{
          'presetId': 'top_note',
          'fontFamily': 'DejaVu Sans',
          'fontSize': 36.0,
          'outlinePx': 1.5,
          'shadowPx': 0.0,
          'alignment': 8,
          'primaryColor': '#FFFFFF',
          'outlineColor': '#000000',
        };
      default:
        return const <String, Object?>{
          'presetId': 'standard',
          'fontFamily': 'DejaVu Sans',
          'fontSize': 48.0,
          'outlinePx': 2.0,
          'shadowPx': 0.0,
          'alignment': 2,
          'primaryColor': '#FFFFFF',
          'outlineColor': '#000000',
        };
    }
  }

  void _setStyleResult(
    String Function(CaptionBatchProTimelineStrings) builder, {
    required bool isError,
  }) {
    setState(() {
      _copiedSummary = false;
      _styleResultBuilder = builder;
      _styleResultIsError = isError;
      _statusBuilder = builder;
      _statusIsError = isError;
    });
  }

  String Function(CaptionBatchProTimelineStrings) _formatStyleWriteError(
    String? code,
    String message,
  ) {
    if (code == 'FIELD_LOCKED') {
      return (c51) => c51.styleTrackLocked;
    }
    return (c51) => c51.styleUpdateIncomplete(message);
  }

  bool _hasSameCaptionStyle(
    Map<String, Object?>? existing,
    Map<String, Object?> target,
  ) {
    if (existing == null) return false;
    if (existing['styleEffectId'] != null) return false;
    final rawParams = existing['parameters'];
    if (rawParams is! Map) return false;
    if (rawParams.length != target.length) return false;
    for (final entry in target.entries) {
      if (!rawParams.containsKey(entry.key)) return false;
      final a = rawParams[entry.key];
      final b = entry.value;
      if (a is num && b is num) {
        if (a.toDouble() != b.toDouble()) return false;
      } else if (a != b) {
        return false;
      }
    }
    return true;
  }

  String _stylePresetLabelFor(
    Map<String, Object?> style,
    CaptionBatchProTimelineStrings c51,
  ) {
    final rawParams = style['parameters'];
    final presetId = rawParams is Map ? rawParams['presetId'] : style['presetId'];
    return c51.stylePresetShortLabel(presetId);
  }

  void _applyStyleToSelected() {
    final targetId = _selectedCueId;
    final projectJson = widget.controller.nleDocument.toJson();
    final cues = _readCues(projectJson);
    if (targetId == null || !cues.any((c) => c.id == targetId)) {
      _setStyleResult((c51) => c51.styleNoTargetCue, isError: true);
      return;
    }
    final params = _currentStylePresetParams();
    final presetId = _selectedStylePresetId;
    final existing = doc.readProjectCaptionStyle(projectJson, targetId);
    if (_hasSameCaptionStyle(existing, params)) {
      _setStyleResult(
        (c51) => c51.styleAlreadyAppliedSingle(presetId),
        isError: false,
      );
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptionStyle(
        captionId: targetId,
        parameters: params,
      ),
      okMessage: CaptionBatchProTimelineStrings.of(context).styleAppliedSingle(presetId),
      idPrefix: 'caption_batch_style_selected',
    );
    if (outcome.ok) {
      _setStyleResult((c51) => c51.styleAppliedSingle(presetId), isError: false);
    } else {
      _setStyleResult(
        _formatStyleWriteError(outcome.code, outcome.message),
        isError: true,
      );
    }
  }

  void _applyStyleToAll() {
    final projectJson = widget.controller.nleDocument.toJson();
    final cues = _readCues(projectJson);
    if (cues.isEmpty) {
      _setStyleResult((c51) => c51.styleNoCuesForBatch, isError: true);
      return;
    }
    final params = _currentStylePresetParams();
    final presetId = _selectedStylePresetId;
    final changedCues = <doc.CaptionCue>[
      for (final c in cues)
        if (!_hasSameCaptionStyle(
          doc.readProjectCaptionStyle(projectJson, c.id),
          params,
        ))
          c,
    ];
    if (changedCues.isEmpty) {
      _setStyleResult(
        (c51) => c51.styleAlreadyAppliedAll(presetId),
        isError: false,
      );
      return;
    }
    final ops = <doc.EditOperation>[
      for (final c in changedCues)
        doc.SetCaptionStyle(captionId: c.id, parameters: params),
    ];
    final count = changedCues.length;
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops),
      okMessage: CaptionBatchProTimelineStrings.of(context).styleAppliedAll(presetId, count),
      idPrefix: 'caption_batch_style_all',
    );
    if (outcome.ok) {
      _setStyleResult((c51) => c51.styleAppliedAll(presetId, count), isError: false);
    } else {
      _setStyleResult(
        _formatStyleWriteError(outcome.code, outcome.message),
        isError: true,
      );
    }
  }

  void _clearAllCaptionStyles() {
    final cues = _readCues(widget.controller.nleDocument.toJson());
    if (cues.isEmpty) {
      _setStyleResult((c51) => c51.styleNoneToClear, isError: true);
      return;
    }
    final projectJson = widget.controller.nleDocument.toJson();
    final styledIds = <String>[
      for (final c in cues)
        if (doc.readProjectCaptionStyle(projectJson, c.id) != null) c.id,
    ];
    if (styledIds.isEmpty) {
      _setStyleResult((c51) => c51.styleNoneToClear, isError: true);
      return;
    }
    final ops = <doc.EditOperation>[
      for (final id in styledIds) doc.RemoveCaptionStyle(captionId: id),
    ];
    final count = styledIds.length;
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.CompoundEditOperation(ops),
      okMessage: CaptionBatchProTimelineStrings.of(context).styleClearedAll(count),
      idPrefix: 'caption_batch_style_clear_all',
    );
    if (outcome.ok) {
      _setStyleResult((c51) => c51.styleClearedAll(count), isError: false);
    } else {
      _setStyleResult(
        _formatStyleWriteError(outcome.code, outcome.message),
        isError: true,
      );
    }
  }

  String _buildStyleSubsetAuditSummary(
    List<doc.CaptionCue> cues,
    bool isNonIntegerFps,
    CaptionBatchProTimelineStrings c51,
  ) {
    final params = _currentStylePresetParams();
    final sampleText = cues.map((c) => c.text).join('\n');
    final hasMultiline = cues.any((c) => c.text.contains('\n'));
    final hasRtl = RegExp(r'[֐-ࣿ]').hasMatch(sampleText);
    final hasEmoji = sampleText.runes.any((r) => r >= 0x1F300);
    final alignment = params['alignment'] as int? ?? 2;
    final profile = doc.CaptionStyleProfileInput(
      fontFamily: params['fontFamily'] as String,
      fontSize: params['fontSize'] as double,
      hasOutlineOrShadow: true,
      hasCustomAlignment: alignment != 2,
      hasRtlText: hasRtl,
      hasEmoji: hasEmoji,
      hasMultiline: hasMultiline,
      usesNonIntegerFrameRate: isNonIntegerFps,
      sampleText: sampleText,
    );
    final report = doc.auditCaptionStyleSubsetCompatibility(
      profile: profile,
      formats: const <doc.CaptionFormat>[
        doc.CaptionFormat.srt,
        doc.CaptionFormat.vtt,
        doc.CaptionFormat.ass,
      ],
      assFontPolicy: widget.assFontPolicy,
    );
    final lines = <String>[
      c51.styleAuditHeader(_selectedStylePresetId),
    ];
    for (final item in report.formats) {
      final fmtName = switch (item.format) {
        doc.CaptionFormat.srt => 'SRT',
        doc.CaptionFormat.vtt => 'WebVTT',
        doc.CaptionFormat.ass => 'ASS',
      };
      final status = !item.ready
          ? c51.styleAuditBlocked(item.blockingIssues.length)
          : item.droppedCapabilities.isNotEmpty
          ? c51.styleAuditDropped(item.droppedCapabilities.length)
          : item.degradedCapabilities.isNotEmpty
          ? c51.styleAuditDegraded(item.degradedCapabilities.length)
          : c51.styleAuditPreserved(item.preservedCapabilities.length);
      final fallbackNote = item.fallbackFontUsed
          ? c51.styleAuditFallbackNote(item.resolvedAssFontFamily ?? '')
          : '';
      lines.add(c51.styleAuditLine(fmtName, status, fallbackNote));
    }
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final strings = CaptionBatchStrings.of(context);
    final c51 = CaptionBatchProTimelineStrings.of(context);
    final document = widget.controller.nleDocument;
    final docJson = document.toJson();
    final cues = _readCues(docJson);
    final overlaps = doc.diagnoseCaptionOverlaps(
      widget.diagnosticCuesOverride ?? cues,
    );
    final overlappingCueIds = <String>{
      for (final o in overlaps) ...[o.firstCueId, o.secondCueId],
    };
    final fps = _readSequenceFrameRate(docJson);
    final zeroBurnIn = _allStylesZeroBurnIn(docJson);
    final preview = _computeSidecarPreview(document);
    final warningLines = preview.export == null
        ? const <String>[]
        : doc.describeCaptionSidecarWarnings(preview.export!.warnings);

    final statusBadgeLabel = cues.isEmpty
        ? strings.statusNoCues
        : (overlaps.isNotEmpty
              ? strings.statusOverlapFound
              : strings.statusReady);
    final statusBadgeColor = cues.isEmpty
        ? palette.textSecondary
        : (overlaps.isNotEmpty
              ? palette.statusWarn
              : palette.statusOk);

    final manualCount = cues.where((c) => c.manualFields.isNotEmpty).length;
    final unlockedCount = cues.length - manualCount;
    final overlapCueCount = cues
        .where((c) => overlappingCueIds.contains(c.id))
        .length;

    final chipFilteredCues = switch (_cueFilter) {
      CaptionBatchCueFilter.all => cues,
      CaptionBatchCueFilter.manual => cues
          .where((c) => c.manualFields.isNotEmpty)
          .toList(growable: false),
      CaptionBatchCueFilter.unlocked => cues
          .where((c) => c.manualFields.isEmpty)
          .toList(growable: false),
      CaptionBatchCueFilter.overlaps => cues
          .where((c) => overlappingCueIds.contains(c.id))
          .toList(growable: false),
    };
    final normalizedSearch = _searchQuery.trim().toLowerCase();
    final filteredCues = normalizedSearch.isEmpty
        ? chipFilteredCues
        : chipFilteredCues
              .where((c) => c.text.toLowerCase().contains(normalizedSearch))
              .toList(growable: false);

    final styleDiagColor = preview.errorCode != null
        ? palette.statusError
        : (warningLines.isNotEmpty
              ? palette.statusWarn
              : palette.statusOk);
    final styleDiagLabel = preview.errorCode != null
        ? strings.exportBlockedBadge(preview.errorCode!)
        : (warningLines.isNotEmpty
              ? strings.styleWarningBadge(warningLines.length)
              : strings.styleNoWarningBadge);

    final previewText = preview.export?.text ?? '';
    final canCopyPreview = preview.errorCode == null;

    return Container(
      key: CaptionBatchDiagnosticsPanel.panelRootKey,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceColor,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                strings.panelTitle,
                style: TextStyle(
                color: Color(palette.textPrimary),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _buildDiagBadge(
                key: CaptionBatchDiagnosticsPanel.statusBadgeKey,
                label: statusBadgeLabel,
                colorHex: statusBadgeColor,
              ),
            ],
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
                    ? strings.noOverlapBadge
                    : strings.overlapCountBadge(overlaps.length),
                colorHex: overlaps.isEmpty
                    ? palette.statusOk
                    : palette.statusWarn,
              ),
              Directionality(
                key: CaptionBatchDiagnosticsPanel.fpsBadgeLtrKey,
                textDirection: TextDirection.ltr,
                child: _buildDiagBadge(
                  key: const Key('caption-diag-fps'),
                  label: strings.fpsExactBadge(fps.num, fps.den),
                  colorHex: palette.statusInfo,
                ),
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-style'),
                label: styleDiagLabel,
                colorHex: styleDiagColor,
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-burnin'),
                label: zeroBurnIn ? strings.zeroBurnInBadge : strings.burnInAnomalyBadge,
                colorHex: zeroBurnIn
                    ? palette.statusOk
                    : palette.statusError,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Section 1: CapCut Batch Caption List + 4-state inline filter
          if (cues.isEmpty)
            Container(
              key: CaptionBatchDiagnosticsPanel.emptyCardKey,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: Color(palette.hairline),
                ),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    c51.emptyCaptionsNotice,
                    style: TextStyle(
                color: Color(palette.textSecondary),
                    ),
                  ),
                  _buildActionButton(
                    key: CaptionBatchDiagnosticsPanel.insertCueButtonKey,
                    label: c51.insertAtPlayheadButton,
                    primary: true,
                    onPressed: () => _applyInsertCueAtPlayhead(cues),
                  ),
                ],
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final filter in CaptionBatchCueFilter.values)
                  _buildActionButton(
                    key: _filterKeyFor(filter),
                    label: switch (filter) {
                      CaptionBatchCueFilter.all =>
                        '${filter.localizedLabel(c51.locale)} (${cues.length})',
                      CaptionBatchCueFilter.manual =>
                        '${filter.localizedLabel(c51.locale)} ($manualCount)',
                      CaptionBatchCueFilter.unlocked =>
                        '${filter.localizedLabel(c51.locale)} ($unlockedCount)',
                      CaptionBatchCueFilter.overlaps =>
                        '${filter.localizedLabel(c51.locale)} ($overlapCueCount)',
                    },
                    primary: _cueFilter == filter,
                    selected: _cueFilter == filter,
                    onPressed: () => _selectFilter(filter),
                  ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 160,
                    maxWidth: 260,
                  ),
                  child: TextField(
                    key: CaptionBatchDiagnosticsPanel.searchInputKey,
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                        _copiedSummary = false;
                      });
                    },
                    style: TextStyle(
                      color: Color(palette.textPrimary),
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText:
                          c51.searchKeywordLabel(filteredCues.length, cues.length),
                      labelStyle: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 12,
                      ),
                      filled: true,
                      fillColor: Color(palette.surfaceRaised),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  _buildActionButton(
                    key: CaptionBatchDiagnosticsPanel.searchClearButtonKey,
                    label: c51.clearSearchButton,
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                        _copiedSummary = false;
                      });
                    },
                  ),
              ],
            ),

            const SizedBox(height: 8),
            const SizedBox(height: 8),
            if (filteredCues.isEmpty)
              Semantics(
                liveRegion: true,
                child: Container(
                  key: CaptionBatchDiagnosticsPanel.filterEmptyKey,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Color(palette.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(palette.hairline),
                    ),
                  ),
                  child: Text(
                    normalizedSearch.isEmpty
                        ? c51.emptyFilterNotice(_cueFilter.localizedLabel(c51.locale), '')
                        : c51.emptyFilterNotice(_cueFilter.localizedLabel(c51.locale), _searchQuery.trim()),
                    style: TextStyle(
                      color: Color(palette.textSecondary),
                      fontSize: 12,
                    ),
                  ),
                ),
              )
            else
              for (final cue in filteredCues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Semantics(
                    button: true,
                    selected: cue.id == _selectedCueId,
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
                            color: Color(palette.surfaceRaised),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: cue.id == _selectedCueId
                                  ? Color(palette.accent)
                                  : Color(palette.hairline),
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
                                  Directionality(
                                    key: CaptionBatchDiagnosticsPanel.cueTimecodeLtrKey(cue.id),
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      '${cue.id} · ${_formatRationalTime(cue.range.start)} – ${_formatRationalTime(cue.range.end)}',
                                      style: TextStyle(
                                        color: Color(palette.textSecondary),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  if (cue.manualFields.isNotEmpty)
                                    Text(
                                      c51.manualFieldsBadge((cue.manualFields.toList()..sort()).join(',')),
                                      style: TextStyle(
                                        color: Color(palette.statusInfo),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  if (doc.readProjectCaptionStyle(
                                        widget.controller.nleDocument.toJson(),
                                        cue.id,
                                      )
                                      case final cueStyle?)
                                    Text(
                                      c51.styleBadge(_stylePresetLabelFor(cueStyle, c51)),
                                      key: CaptionBatchDiagnosticsPanel
                                          .cueStyleBadgeKey(cue.id),
                                      style: TextStyle(
                                        color: palette.accentColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                cue.text,
                                style: TextStyle(
                                  color: Color(palette.textPrimary),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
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
              style: TextStyle(
                color: Color(palette.textPrimary),
              ),
              decoration: InputDecoration(
                labelText: strings.editorTextLabel,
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
                  label: strings.saveManualButton,
                  primary: true,
                  onPressed: () => _saveManualEdit(cues),
                ),
                _buildActionButton(
                  key: const Key('caption-batch-asr-rerun'),
                  label: c51.simulateAsrButton,
                  onPressed: () => _simulateAsrRerun(cues),
                ),
                _buildActionButton(
                  key: const Key('caption-batch-undo'),
                  label: c51.undoButton,
                  onPressed: widget.controller.session.canUndo ? _undo : null,
                ),
                _buildActionButton(
                  key: const Key('caption-batch-redo'),
                  label: c51.redoButton,
                  onPressed: widget.controller.session.canRedo ? _redo : null,
                ),
              ],
            ),
          ],
          if (_statusBuilder != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Container(
              key: const Key('caption-batch-status-banner'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: Color(
                    _statusIsError
                        ? palette.statusError
                        : palette.statusOk,
                  ),
                ),
              ),
              child: Text(
                _statusBuilder!(c51),
                style: TextStyle(
                  color: Color(
                    _statusIsError
                        ? palette.statusError
                        : palette.statusOk,
                  ),
                  fontSize: 12,
                ),
              ),
            ),
            ),
          ],
          const SizedBox(height: 12),
          // Section 3: SRT / VTT / ASS Sidecar Export Preview
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                c51.sidecarPreviewHeader,
                style: TextStyle(
                color: Color(palette.textPrimary),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (canCopyPreview)
                _buildActionButton(
                  key: CaptionBatchDiagnosticsPanel.copyPreviewButtonKey,
                  label: c51.copySidecarSummaryButton,
                  onPressed: () => _copyDeterministicSummary(
                    CaptionBatchDiagnosticsPanel
                        .buildDeterministicPreviewSummaryText(
                      mode: _previewMode,
                      cueCount: cues.length,
                      overlapCount: overlaps.length,
                      fpsNum: fps.num,
                      fpsDen: fps.den,
                      warningLines: warningLines,
                      previewText: previewText,
                    ),
                  ),
                ),
            ],
          ),
          if (canCopyPreview && _copiedSummary) ...[
            const SizedBox(height: 8),
            _buildDiagBadge(
              key: CaptionBatchDiagnosticsPanel.copiedBadgeKey,
              label: c51.copiedSidecarSummaryBadge,
              colorHex: palette.statusOk,
            ),
          ],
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
                  label: mode.localizedLabel(c51.locale),
                  primary: _previewMode == mode,
                  selected: _previewMode == mode,
                  onPressed: () => _selectPreviewMode(mode),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (preview.errorCode != null)
            Container(
              key: const Key('caption-batch-export-error'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: Color(palette.statusError),
                ),
              ),
              child: Text(
                c51.exportPreviewBlocked(_previewMode.localizedLabel(c51.locale), '${preview.errorCode}'),
                style: TextStyle(
                  color: Color(palette.statusError),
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
                  color: Color(palette.surfaceRaised),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(
                    color: Color(palette.statusWarn),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in warningLines)
                      Text(
                        '• $line',
                        style: TextStyle(
                          color: Color(palette.statusWarn),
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
                color: Color(palette.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: Color(palette.hairline),
                ),
              ),
              child: Directionality(
                key: CaptionBatchDiagnosticsPanel.sidecarPreviewLtrKey,
                textDirection: TextDirection.ltr,
                child: Text(
                  previewText,
                  style: TextStyle(
                    color: Color(palette.textPrimary),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
          if (cues.isNotEmpty) ...[
            const SizedBox(height: 10),
            // Slice C36: Inline batch find & replace + whole-track timing shift
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(palette.surfaceRaised),
                borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
                border: Border.all(
                  color: Color(palette.hairline),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    c51.batchToolsHeader,
                    style: TextStyle(
                color: Color(palette.textSecondary),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 140,
                          maxWidth: 220,
                        ),
                        child: TextField(
                          key: CaptionBatchDiagnosticsPanel.findInputKey,
                          controller: _findController,
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: c51.findInputLabel,
                            labelStyle: TextStyle(
                              color: Color(palette.textSecondary),
                              fontSize: 12,
                            ),
                            filled: true,
                            fillColor: Color(palette.surface),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                            ),
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 140,
                          maxWidth: 220,
                        ),
                        child: TextField(
                          key: CaptionBatchDiagnosticsPanel.replaceInputKey,
                          controller: _replaceController,
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: c51.replaceInputLabel,
                            labelStyle: TextStyle(
                              color: Color(palette.textSecondary),
                              fontSize: 12,
                            ),
                            filled: true,
                            fillColor: Color(palette.surface),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.caseSensitiveToggleKey,
                        label: c51.caseSensitiveToggle(_caseSensitive),
                        primary: _caseSensitive,
                        selected: _caseSensitive,
                        onPressed: () {
                          setState(() {
                            _caseSensitive = !_caseSensitive;
                            _copiedSummary = false;
                          });
                        },
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.replaceAllButtonKey,
                        label: c51.replaceAllButton,
                        primary: true,
                        onPressed: () => _applyBatchFindReplace(cues),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        c51.trackShiftSectionLabel,
                        style: TextStyle(
                color: Color(palette.textSecondary),
                          fontSize: 12,
                        ),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftMinus500Key,
                        label: '-500ms',
                        onPressed: () => _applyBatchTimingShift(cues, -500),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftMinus100Key,
                        label: '-100ms',
                        onPressed: () => _applyBatchTimingShift(cues, -100),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftPlus100Key,
                        label: '+100ms',
                        onPressed: () => _applyBatchTimingShift(cues, 100),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftPlus500Key,
                        label: '+500ms',
                        onPressed: () => _applyBatchTimingShift(cues, 500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        c51.splitMergeSectionLabel,
                        style: TextStyle(
                color: Color(palette.textSecondary),
                          fontSize: 12,
                        ),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.splitCueButtonKey,
                        label: c51.splitCurrentButton,
                        onPressed: () => _applySplitSelectedCue(cues),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.mergeNextCueButtonKey,
                        label: c51.mergeNextButton,
                        onPressed: () => _applyMergeWithNextCue(cues),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        c51.crudOverlapSectionLabel,
                        style: TextStyle(
                color: Color(palette.textSecondary),
                          fontSize: 12,
                        ),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.insertCueButtonKey,
                        label: c51.insertAtPlayheadButton,
                        onPressed: () => _applyInsertCueAtPlayhead(cues),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.deleteCueButtonKey,
                        label: c51.deleteCurrentButton,
                        onPressed: () => _applyDeleteSelectedCue(cues),
                      ),
                      _buildActionButton(
                        key:
                            CaptionBatchDiagnosticsPanel.resolveOverlapsButtonKey,
                        label: c51.fixOverlapsButton,
                        primary: overlaps.isNotEmpty,
                        onPressed: () => _applyResolveOverlaps(widget.diagnosticCuesOverride ?? cues),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          // Slice C39: Web-safe sidecar caption paste import & manual-safe merge
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Color(palette.surfaceRaised),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(
                color: Color(palette.hairline),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  c51.sidecarImportHeader,
                  style: TextStyle(
                color: Color(palette.textSecondary),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Directionality(
                  key: const Key('c51_caption_batch_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.importFormatSrtKey,
                      label: 'SRT',
                      primary: _importFormat == doc.CaptionFormat.srt,
                      selected: _importFormat == doc.CaptionFormat.srt,
                      onPressed: () {
                        setState(() {
                          _importFormat = doc.CaptionFormat.srt;
                          _copiedSummary = false;
                        });
                      },
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.importFormatVttKey,
                      label: 'VTT',
                      primary: _importFormat == doc.CaptionFormat.vtt,
                      selected: _importFormat == doc.CaptionFormat.vtt,
                      onPressed: () {
                        setState(() {
                          _importFormat = doc.CaptionFormat.vtt;
                          _copiedSummary = false;
                        });
                      },
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.importFormatAssKey,
                      label: 'ASS',
                      primary: _importFormat == doc.CaptionFormat.ass,
                      selected: _importFormat == doc.CaptionFormat.ass,
                      onPressed: () {
                        setState(() {
                          _importFormat = doc.CaptionFormat.ass;
                          _copiedSummary = false;
                        });
                      },
                    ),
                  ],
                ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel
                          .importModeReplaceUnlockedKey,
                      label: strings.importModeReplaceUnlocked,
                      primary:
                          _importMode ==
                          doc.CaptionSidecarImportMergeMode.replaceUnlocked,
                      selected:
                          _importMode ==
                          doc.CaptionSidecarImportMergeMode.replaceUnlocked,
                      onPressed: () {
                        setState(() {
                          _importMode =
                              doc.CaptionSidecarImportMergeMode.replaceUnlocked;
                          _copiedSummary = false;
                        });
                      },
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.importModeAppendKey,
                      label: strings.importModeAppend,
                      primary:
                          _importMode ==
                          doc
                              .CaptionSidecarImportMergeMode
                              .appendNonOverlapping,
                      selected:
                          _importMode ==
                          doc
                              .CaptionSidecarImportMergeMode
                              .appendNonOverlapping,
                      onPressed: () {
                        setState(() {
                          _importMode = doc
                              .CaptionSidecarImportMergeMode
                              .appendNonOverlapping;
                          _copiedSummary = false;
                        });
                      },
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.importModeStrictKey,
                      label: strings.importModeStrict,
                      primary:
                          _importMode ==
                          doc
                              .CaptionSidecarImportMergeMode
                              .strictNonOverlapping,
                      selected:
                          _importMode ==
                          doc
                              .CaptionSidecarImportMergeMode
                              .strictNonOverlapping,
                      onPressed: () {
                        setState(() {
                          _importMode = doc
                              .CaptionSidecarImportMergeMode
                              .strictNonOverlapping;
                          _copiedSummary = false;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Directionality(
                  key: CaptionBatchDiagnosticsPanel.importInputLtrKey,
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    key: CaptionBatchDiagnosticsPanel.importTextInputKey,
                    controller: _importTextController,
                    minLines: 2,
                    maxLines: 5,
                    style: TextStyle(
                      color: Color(palette.textPrimary),
                      fontSize: 12,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: strings.importInputLabel,
                      labelStyle: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 12,
                      ),
                      filled: true,
                      fillColor: Color(palette.surface),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.importApplyButtonKey,
                      label: strings.importApplyButton,
                      primary: true,
                      onPressed: _applySidecarImport,
                    ),
                  ],
                ),
                if (_importResultBuilder != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _importResultBuilder!(c51),
                      key: CaptionBatchDiagnosticsPanel.importResultKey,
                      style: TextStyle(
                        color: Color(
                          _importResultIsError
                              ? palette.statusError
                              : palette.statusOk,
                        ),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Slice C40: Caption style presets (studio.caption_style.v1) & real-time SRT/VTT/ASS subset audit
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Color(palette.surfaceRaised),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(
                color: Color(palette.hairline),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.styleSectionTitle,
                  style: TextStyle(
                color: Color(palette.textSecondary),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.stylePresetStandardKey,
                      label: strings.stylePresetStandard,
                      primary: _selectedStylePresetId == 'standard',
                      selected: _selectedStylePresetId == 'standard',
                      onPressed: () {
                        setState(() {
                          _selectedStylePresetId = 'standard';
                          _copiedSummary = false;
                        });
                      },
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel
                          .stylePresetHighContrastKey,
                      label: strings.stylePresetHighContrast,
                      primary: _selectedStylePresetId == 'high_contrast',
                      selected: _selectedStylePresetId == 'high_contrast',
                      onPressed: () {
                        setState(() {
                          _selectedStylePresetId = 'high_contrast';
                          _copiedSummary = false;
                        });
                      },
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.stylePresetTopNoteKey,
                      label: strings.stylePresetTopNote,
                      primary: _selectedStylePresetId == 'top_note',
                      selected: _selectedStylePresetId == 'top_note',
                      onPressed: () {
                        setState(() {
                          _selectedStylePresetId = 'top_note';
                          _copiedSummary = false;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel
                          .styleApplySelectedButtonKey,
                      label: strings.styleApplySelectedButton,
                      onPressed: _applyStyleToSelected,
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.styleApplyAllButtonKey,
                      label: strings.styleApplyAllButton,
                      primary: true,
                      onPressed: _applyStyleToAll,
                    ),
                    _buildActionButton(
                      key: CaptionBatchDiagnosticsPanel.styleClearAllButtonKey,
                      label: strings.styleClearAllButton,
                      onPressed: _clearAllCaptionStyles,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _buildStyleSubsetAuditSummary(cues, fps.den != 1, c51),
                  key: CaptionBatchDiagnosticsPanel.styleAuditSummaryKey,
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                ),
                if (_styleResultBuilder != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _styleResultBuilder!(c51),
                      key: CaptionBatchDiagnosticsPanel.styleResultKey,
                      style: TextStyle(
                        color: Color(
                          _styleResultIsError
                              ? palette.statusError
                              : palette.statusOk,
                        ),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
