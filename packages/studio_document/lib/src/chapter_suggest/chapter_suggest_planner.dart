part of 'chapter_suggest.dart';

class _CutCandidate {
  const _CutCandidate({required this.timeMs, this.title, this.rank = 0});

  final int timeMs;
  final String? title;

  /// Lower is preferred when two candidates share the same time.
  final int rank;
}

/// Deterministic chapter-suggestion planner.
final class ChapterSuggestPlanner {
  const ChapterSuggestPlanner();

  /// Suggest chapter marks for [request].
  ///
  /// Never invents ASR or chapter titles. Titles come only from provided
  /// caption / highlight clues, or from a neutral `Chapter N` placeholder.
  /// Failed plans return a stable [ChapterSuggestPlan.errorCode] and an
  /// empty marker list rather than a non-compliant suggestion.
  ChapterSuggestPlan plan(ChapterSuggestRequest request) {
    final diagnostics = <ChapterSuggestDiagnostic>[];

    final inputError = _validateRequest(request, diagnostics);
    if (inputError != null) {
      return _failed(
        request: request,
        errorCode: inputError,
        diagnostics: diagnostics,
      );
    }

    final preset = ChapterSuggestPreset.tryById(request.presetId);
    if (preset == null) {
      diagnostics.add(
        ChapterSuggestDiagnostic(
          code: ChapterSuggestCodes.unknownPreset,
          severity: ChapterSuggestSeverity.error,
          message: 'Unknown preset "${request.presetId}".',
        ),
      );
      return _failed(
        request: request,
        errorCode: ChapterSuggestCodes.unknownPreset,
        diagnostics: diagnostics,
      );
    }

    if (!_hasUsableCues(request, preset)) {
      diagnostics.add(
        ChapterSuggestDiagnostic(
          code: ChapterSuggestCodes.insufficientStructureCues,
          severity: ChapterSuggestSeverity.error,
          message:
              'No usable caption, pause, or highlight cues were provided '
              'for this preset; refusing to invent chapters or titles.',
        ),
      );
      return _failed(
        request: request,
        errorCode: ChapterSuggestCodes.insufficientStructureCues,
        diagnostics: diagnostics,
      );
    }

    _noteCuesPastEnd(request, diagnostics);

    final preferred = _selectMarkers(
      request: request,
      preset: preset,
      minDurationMs: preset.preferredMinDurationMs,
      diagnostics: diagnostics,
    );
    var markers = preferred;
    if (markers.length < chapterSuggestMinChapterCount) {
      markers = _selectMarkers(
        request: request,
        preset: preset,
        minDurationMs: chapterSuggestMinDurationMs,
        diagnostics: diagnostics,
      );
      if (markers.length >= chapterSuggestMinChapterCount &&
          preset.preferredMinDurationMs > chapterSuggestMinDurationMs) {
        diagnostics.add(
          ChapterSuggestDiagnostic(
            code: ChapterSuggestCodes.relaxedMinDuration,
            severity: ChapterSuggestSeverity.warning,
            message:
                'Preferred spacing of ${preset.preferredMinDurationMs} ms '
                'produced too few chapters; relaxed to '
                '$chapterSuggestMinDurationMs ms.',
          ),
        );
      }
    }

    if (markers.isEmpty || markers.first.startMs != 0) {
      diagnostics.add(
        ChapterSuggestDiagnostic(
          code: ChapterSuggestCodes.cannotStartAtZero,
          severity: ChapterSuggestSeverity.error,
          message: 'Suggested chapters could not start at startMs == 0.',
        ),
      );
      return _failed(
        request: request,
        errorCode: ChapterSuggestCodes.cannotStartAtZero,
        diagnostics: diagnostics,
      );
    }

    if (markers.length < chapterSuggestMinChapterCount) {
      diagnostics.add(
        ChapterSuggestDiagnostic(
          code: ChapterSuggestCodes.tooFewChapters,
          severity: ChapterSuggestSeverity.error,
          message:
              'Structure cues produced ${markers.length} chapter(s); '
              'at least $chapterSuggestMinChapterCount are required '
              'and each must last at least $chapterSuggestMinDurationMs ms.',
        ),
      );
      return _failed(
        request: request,
        errorCode: ChapterSuggestCodes.tooFewChapters,
        diagnostics: diagnostics,
      );
    }

    return ChapterSuggestPlan(
      ok: true,
      presetId: request.presetId,
      programDurationMs: request.programDurationMs,
      markers: markers,
      diagnostics: diagnostics,
      minDurationMs: chapterSuggestMinDurationMs,
    );
  }
}

ChapterSuggestPlan _failed({
  required ChapterSuggestRequest request,
  required String errorCode,
  required List<ChapterSuggestDiagnostic> diagnostics,
}) {
  return ChapterSuggestPlan(
    ok: false,
    errorCode: errorCode,
    presetId: request.presetId,
    programDurationMs: request.programDurationMs,
    markers: const [],
    diagnostics: diagnostics,
    minDurationMs: chapterSuggestMinDurationMs,
  );
}

bool _hasUsableCues(
  ChapterSuggestRequest request,
  ChapterSuggestPreset preset,
) {
  if (preset.includeHighlights && request.highlights.isNotEmpty) return true;
  if (preset.includePauses && request.pauses.isNotEmpty) return true;
  if (preset.includeCaptions && request.captions.isNotEmpty) return true;
  return false;
}

String? _validateRequest(
  ChapterSuggestRequest request,
  List<ChapterSuggestDiagnostic> diagnostics,
) {
  if (request.programDurationMs <= 0 ||
      request.programDurationMs > chapterSuggestMaxSafeInt) {
    diagnostics.add(
      ChapterSuggestDiagnostic(
        code: ChapterSuggestCodes.invalidProgramDuration,
        severity: ChapterSuggestSeverity.error,
        message:
            'programDurationMs must be a positive JS-safe integer, '
            'got ${request.programDurationMs}.',
      ),
    );
    return ChapterSuggestCodes.invalidProgramDuration;
  }

  String? rangeError;
  void checkRange(String field, int startMs, int endMs) {
    if (rangeError != null) return;
    if (startMs < 0 ||
        endMs < 0 ||
        startMs > chapterSuggestMaxSafeInt ||
        endMs > chapterSuggestMaxSafeInt ||
        endMs < startMs) {
      diagnostics.add(
        ChapterSuggestDiagnostic(
          code: ChapterSuggestCodes.invalidTimeRange,
          severity: ChapterSuggestSeverity.error,
          message:
              '$field has an invalid range ($startMs, $endMs); '
              'times must be non-negative and endMs must be >= startMs.',
        ),
      );
      rangeError = ChapterSuggestCodes.invalidTimeRange;
    }
  }

  for (final cue in request.captions) {
    checkRange('captions', cue.startMs, cue.endMs);
  }
  for (final pause in request.pauses) {
    checkRange('pauses', pause.startMs, pause.endMs);
  }
  for (final highlight in request.highlights) {
    checkRange('highlights', highlight.startMs, highlight.endMs);
  }
  if (rangeError != null) return rangeError;

  if (!_isNonDecreasing([for (final cue in request.captions) cue.startMs]) ||
      !_isNonDecreasing([for (final pause in request.pauses) pause.startMs]) ||
      !_isNonDecreasing([
        for (final highlight in request.highlights) highlight.startMs,
      ])) {
    diagnostics.add(
      ChapterSuggestDiagnostic(
        code: ChapterSuggestCodes.unorderedTimecodes,
        severity: ChapterSuggestSeverity.error,
        message:
            'Caption, pause, and highlight lists must be in '
            'non-decreasing startMs order.',
      ),
    );
    return ChapterSuggestCodes.unorderedTimecodes;
  }

  return null;
}

bool _isNonDecreasing(List<int> values) {
  for (var i = 1; i < values.length; i++) {
    if (values[i] < values[i - 1]) return false;
  }
  return true;
}

void _noteCuesPastEnd(
  ChapterSuggestRequest request,
  List<ChapterSuggestDiagnostic> diagnostics,
) {
  var past = 0;
  void count(int startMs, int endMs) {
    if (startMs > request.programDurationMs ||
        endMs > request.programDurationMs) {
      past++;
    }
  }

  for (final cue in request.captions) {
    count(cue.startMs, cue.endMs);
  }
  for (final pause in request.pauses) {
    count(pause.startMs, pause.endMs);
  }
  for (final highlight in request.highlights) {
    count(highlight.startMs, highlight.endMs);
  }
  if (past > 0) {
    diagnostics.add(
      ChapterSuggestDiagnostic(
        code: ChapterSuggestCodes.cuePastProgramEnd,
        severity: ChapterSuggestSeverity.warning,
        message:
            '$past cue(s) extend past programDurationMs '
            '(${request.programDurationMs}).',
      ),
    );
  }
}

List<TimelineChapterMarker> _selectMarkers({
  required ChapterSuggestRequest request,
  required ChapterSuggestPreset preset,
  required int minDurationMs,
  required List<ChapterSuggestDiagnostic> diagnostics,
}) {
  final durationMs = request.programDurationMs;
  final hardMin = minDurationMs < chapterSuggestMinDurationMs
      ? chapterSuggestMinDurationMs
      : minDurationMs;
  final candidates = _collectCandidates(request, preset);
  final openingTitle = _titleAt(
    timeMs: 0,
    request: request,
    candidates: candidates,
  );
  final taken = <_CutCandidate>[_CutCandidate(timeMs: 0, title: openingTitle)];

  final merged = _mergeCandidates(candidates);
  for (final candidate in merged) {
    final timeMs = candidate.timeMs;
    if (timeMs <= taken.last.timeMs) continue;
    if (timeMs - taken.last.timeMs < hardMin) continue;
    if (durationMs - timeMs < hardMin) continue;
    if (timeMs >= durationMs) continue;
    taken.add(candidate);
  }

  var truncated = false;
  final markers = <TimelineChapterMarker>[];
  for (var i = 0; i < taken.length; i++) {
    final resolved = _finalizeTitle(
      taken[i].title,
      index: i,
      truncated: () {
        truncated = true;
      },
    );
    markers.add(
      TimelineChapterMarker(
        id: 'ch-${i + 1}',
        startMs: taken[i].timeMs,
        title: resolved,
      ),
    );
  }
  if (truncated) {
    final already = diagnostics.any(
      (item) => item.code == ChapterSuggestCodes.titleTruncated,
    );
    if (!already) {
      diagnostics.add(
        ChapterSuggestDiagnostic(
          code: ChapterSuggestCodes.titleTruncated,
          severity: ChapterSuggestSeverity.info,
          message:
              'One or more clue titles were truncated to '
              '$_maxTitleChars characters.',
        ),
      );
    }
  }
  return markers;
}

List<_CutCandidate> _collectCandidates(
  ChapterSuggestRequest request,
  ChapterSuggestPreset preset,
) {
  final out = <_CutCandidate>[];

  if (preset.includeHighlights) {
    for (final highlight in request.highlights) {
      final title =
          _titleFromClue(highlight.title) ?? _titleFromClue(highlight.tag);
      out.add(_CutCandidate(timeMs: highlight.startMs, title: title, rank: 0));
    }
  }

  if (preset.includePauses) {
    for (final pause in request.pauses) {
      if (pause.durationMs < preset.minPauseDurationMs) continue;
      out.add(_CutCandidate(timeMs: pause.endMs, rank: 2));
    }
  }

  if (preset.includeCaptions) {
    out.addAll(_captionGroupCandidates(request.captions, preset));
  }

  return out;
}

List<_CutCandidate> _captionGroupCandidates(
  List<ChapterSuggestCue> captions,
  ChapterSuggestPreset preset,
) {
  if (captions.isEmpty) return const [];
  final out = <_CutCandidate>[];
  int? prevEndMs;
  for (final cue in captions) {
    final startsGroup =
        prevEndMs == null ||
        cue.isHeading ||
        cue.startMs - prevEndMs >= preset.captionGroupGapMs;
    if (startsGroup) {
      out.add(
        _CutCandidate(
          timeMs: cue.startMs,
          title: _titleFromClue(cue.text),
          rank: 1,
        ),
      );
    }
    if (prevEndMs == null || cue.endMs > prevEndMs) {
      prevEndMs = cue.endMs;
    }
  }
  return out;
}

List<_CutCandidate> _mergeCandidates(List<_CutCandidate> candidates) {
  final copy = [...candidates]
    ..sort((a, b) {
      final byTime = a.timeMs.compareTo(b.timeMs);
      if (byTime != 0) return byTime;
      final byRank = a.rank.compareTo(b.rank);
      if (byRank != 0) return byRank;
      final aTitle = a.title ?? '';
      final bTitle = b.title ?? '';
      return aTitle.compareTo(bTitle);
    });
  final merged = <_CutCandidate>[];
  for (final candidate in copy) {
    if (merged.isEmpty || merged.last.timeMs != candidate.timeMs) {
      merged.add(candidate);
      continue;
    }
    // Same timestamp: keep the earlier rank, preferring a titled candidate.
    final current = merged.last;
    if (current.title == null && candidate.title != null) {
      merged[merged.length - 1] = _CutCandidate(
        timeMs: current.timeMs,
        title: candidate.title,
        rank: current.rank < candidate.rank ? current.rank : candidate.rank,
      );
    }
  }
  return merged;
}

String? _titleAt({
  required int timeMs,
  required ChapterSuggestRequest request,
  required List<_CutCandidate> candidates,
}) {
  String? best;
  var bestRank = 1000;
  for (final candidate in candidates) {
    if (candidate.timeMs != timeMs) continue;
    if (candidate.title == null) continue;
    if (candidate.rank < bestRank) {
      best = candidate.title;
      bestRank = candidate.rank;
    }
  }
  if (best != null) return best;

  for (final highlight in request.highlights) {
    if (highlight.startMs != timeMs) continue;
    best = _titleFromClue(highlight.title) ?? _titleFromClue(highlight.tag);
    if (best != null) return best;
  }

  for (final cue in request.captions) {
    if (cue.startMs < timeMs) continue;
    if (cue.startMs > timeMs + _titleWindowMs) break;
    best = _titleFromClue(cue.text);
    if (best != null) return best;
  }
  return null;
}

String? _titleFromClue(String? raw) {
  if (raw == null) return null;
  var text = raw.trim();
  if (text.isEmpty) return null;
  text = text.replaceAll(RegExp(r'[\r\n]+'), ' ');
  text = text.replaceAll(RegExp(r' +'), ' ').trim();
  // Strip a leading markdown heading marker; this is normalization, not
  // invention.
  text = text.replaceFirst(RegExp(r'^#{1,6}\s+'), '');
  if (text.isEmpty) return null;
  return text;
}

String _finalizeTitle(
  String? clue, {
  required int index,
  required void Function() truncated,
}) {
  final placeholder = 'Chapter ${index + 1}';
  var text = clue?.trim() ?? '';
  if (text.isEmpty) return placeholder;
  if (text.length > _maxTitleChars) {
    text = text.substring(0, _maxTitleChars).trim();
    truncated();
    if (text.isEmpty) return placeholder;
  }
  return text;
}
