import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Stable degrade / error codes for text-based editing.
abstract final class TextBasedEditCodes {
  static const noCaptions = 'TEXT_EDIT_NO_CAPTIONS';
  static const emptyCaptions = 'TEXT_EDIT_EMPTY_CAPTIONS';
  static const noWordTimestamps = 'TEXT_EDIT_NO_WORD_TIMESTAMPS';
  static const wordNotFound = 'TEXT_EDIT_WORD_NOT_FOUND';
  static const duplicateCaptionId = 'TEXT_EDIT_DUPLICATE_CAPTION_ID';
  static const toleranceInvalid = 'TEXT_EDIT_TOLERANCE_INVALID';
}

/// Outcome of a delete-words attempt.
enum TextBasedEditStatus { applied, noOp, degraded }

/// Why an edit was refused without inventing word timestamps.
enum TextBasedEditDegradeReason {
  none,
  missingCaptions,
  emptyCaptions,
  noWordTimestamps,
}

extension TextBasedEditDegradeReasonCode on TextBasedEditDegradeReason {
  String get code => switch (this) {
    TextBasedEditDegradeReason.none => '',
    TextBasedEditDegradeReason.missingCaptions => TextBasedEditCodes.noCaptions,
    TextBasedEditDegradeReason.emptyCaptions => TextBasedEditCodes.emptyCaptions,
    TextBasedEditDegradeReason.noWordTimestamps =>
      TextBasedEditCodes.noWordTimestamps,
  };

  String get message => switch (this) {
    TextBasedEditDegradeReason.none => '',
    TextBasedEditDegradeReason.missingCaptions =>
      'No word-level caption track is bound; word timestamps will not be invented.',
    TextBasedEditDegradeReason.emptyCaptions =>
      'The bound caption list is empty; word timestamps will not be invented.',
    TextBasedEditDegradeReason.noWordTimestamps =>
      'Bound cues have no word-level timestamps; word timestamps will not be invented or guessed.',
  };
}

/// Half-open timeline cut / ripple-delete interval `[startMs, endMs)`.
final class RippleDeleteInterval {
  const RippleDeleteInterval({required this.startMs, required this.endMs})
    : assert(endMs >= startMs);

  final int startMs, endMs;
  int get durationMs => endMs - startMs;

  Map<String, int> toJson() => {'startMs': startMs, 'endMs': endMs};

  @override
  bool operator ==(Object other) =>
      other is RippleDeleteInterval &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);
}

/// Optional clip- or track-level binding of word-timed caption cues.
final class WordLevelCaptionBinding {
  const WordLevelCaptionBinding({
    this.clipId,
    this.trackId,
    required this.captions,
  });

  final String? clipId, trackId;
  final List<WordTimedCaption> captions;
}

/// One word, or an inclusive word range, selected for deletion.
final class WordDeletionSpec {
  WordDeletionSpec._({
    this.captionId,
    this.startIndex,
    this.endIndex,
    this.wordId,
    this.globalIndex,
  });

  /// A single normalized word index inside [captionId].
  factory WordDeletionSpec.index({
    required String captionId,
    required int wordIndex,
  }) => WordDeletionSpec._(
    captionId: captionId,
    startIndex: wordIndex,
    endIndex: wordIndex,
  );

  /// Inclusive index range inside [captionId]. Endpoints may be reversed.
  factory WordDeletionSpec.range({
    required String captionId,
    required int startIndex,
    required int endIndex,
  }) => WordDeletionSpec._(
    captionId: captionId,
    startIndex: startIndex,
    endIndex: endIndex,
  );

  /// Default word id is `$captionId:$wordIndex` (last `:` separates the index).
  factory WordDeletionSpec.wordId(String wordId) =>
      WordDeletionSpec._(wordId: wordId);

  /// Flattened index across the bound list (caption order, then word index).
  factory WordDeletionSpec.globalIndex(int index) =>
      WordDeletionSpec._(globalIndex: index);

  final String? captionId, wordId;
  final int? startIndex, endIndex, globalIndex;

  /// Deterministic default word id for a caption-local index.
  static String idFor(String captionId, int wordIndex) =>
      '$captionId:$wordIndex';
}

/// Immutable snapshot of caption state plus any ripple-delete intervals.
final class TextBasedEditSnapshot {
  TextBasedEditSnapshot({
    required List<WordTimedCaption> captions,
    required this.canonicalJson,
    required this.canonicalHash,
    List<RippleDeleteInterval> intervals = const [],
    this.totalDeletedMs = 0,
  }) : captions = List.unmodifiable(captions),
       intervals = List.unmodifiable(intervals);

  final List<WordTimedCaption> captions;
  final String canonicalJson, canonicalHash;
  final List<RippleDeleteInterval> intervals;
  final int totalDeletedMs;
}

/// Deterministic result of a text-based delete (or a refused degrade path).
final class TextBasedEditResult {
  TextBasedEditResult({
    required this.status,
    required this.degradeReason,
    required List<WordTimedCaption> captions,
    required this.canonicalJson,
    required this.canonicalHash,
    List<RippleDeleteInterval> intervals = const [],
    this.totalDeletedMs = 0,
    List<String> deletedWordIds = const [],
    this.undoSnapshot,
    this.degradeMessage,
  }) : captions = List.unmodifiable(captions),
       intervals = List.unmodifiable(intervals),
       deletedWordIds = List.unmodifiable(deletedWordIds);

  final TextBasedEditStatus status;
  final TextBasedEditDegradeReason degradeReason;
  final String? degradeMessage;
  final List<WordTimedCaption> captions;
  final String canonicalJson, canonicalHash;
  final List<RippleDeleteInterval> intervals;
  final int totalDeletedMs;
  final List<String> deletedWordIds;
  final TextBasedEditSnapshot? undoSnapshot;

  String get degradeCode => degradeReason.code;
  bool get isDegraded => status == TextBasedEditStatus.degraded;
  bool get isNoOp => status == TextBasedEditStatus.noOp;
  bool get isApplied => status == TextBasedEditStatus.applied;

  TextBasedEditSnapshot get snapshot => TextBasedEditSnapshot(
    captions: captions,
    canonicalJson: canonicalJson,
    canonicalHash: canonicalHash,
    intervals: intervals,
    totalDeletedMs: totalDeletedMs,
  );
}

/// Canonical JCS JSON for a bound caption list. Intervals are not included;
/// those live on [TextBasedEditResult.intervals] instead.
String textEditCanonicalJson(Iterable<WordTimedCaption> captions) =>
    canonicalize(_captionsToJson(captions));

/// SHA-256 content hash (`sha256:…`) of [textEditCanonicalJson].
String textEditCanonicalHash(Iterable<WordTimedCaption> captions) =>
    contentHash(_captionsToJson(captions));

List<Map<String, Object?>> _captionsToJson(
  Iterable<WordTimedCaption> captions,
) => [
  for (final caption in captions)
    {
      'id': caption.id,
      'startMs': caption.startMs,
      'endMs': caption.endMs,
      'language': caption.language,
      'text': caption.text,
      'words': [
        for (final word in caption.words)
          {
            'index': word.index,
            'text': word.text,
            'startMs': word.startMs,
            'endMs': word.endMs,
          },
      ],
    },
];

/// Word-level "delete word, delete picture" engine. Pure Dart, no I/O, no ASR.
final class TextBasedEditEngine {
  const TextBasedEditEngine({this.adjacentMergeToleranceMs = 0});

  /// Gaps of at most this many milliseconds are absorbed into a merged cut.
  /// `0` still merges exact adjacency (`end == next.start`) and overlaps.
  final int adjacentMergeToleranceMs;

  /// Delete the selected words, merge cut intervals, and ripple-remap leftovers.
  ///
  /// When [captions] / [binding] is missing, empty, or has no word timestamps,
  /// returns a structured degraded result: empty intervals, original cues
  /// unchanged, and no invented word timings.
  TextBasedEditResult deleteWords({
    List<WordTimedCaption>? captions,
    WordLevelCaptionBinding? binding,
    required Iterable<WordDeletionSpec> selection,
    int? adjacentMergeToleranceMs,
  }) {
    final tolerance = adjacentMergeToleranceMs ?? this.adjacentMergeToleranceMs;
    if (tolerance < 0) {
      throw const StudioException(TextBasedEditCodes.toleranceInvalid);
    }

    final bound = binding?.captions ?? captions;
    final degraded = _degrade(bound);
    if (degraded != null) return degraded;

    final cues = List<WordTimedCaption>.unmodifiable(bound!);
    _requireUniqueCaptionIds(cues);
    final selected = _resolveSelection(cues, selection);
    final beforeJson = textEditCanonicalJson(cues);
    final beforeHash = textEditCanonicalHash(cues);
    if (selected.isEmpty) {
      return TextBasedEditResult(
        status: TextBasedEditStatus.noOp,
        degradeReason: TextBasedEditDegradeReason.none,
        captions: cues,
        canonicalJson: beforeJson,
        canonicalHash: beforeHash,
        undoSnapshot: TextBasedEditSnapshot(
          captions: cues,
          canonicalJson: beforeJson,
          canonicalHash: beforeHash,
        ),
      );
    }

    final deletedIds = [
      for (final key in selected) WordDeletionSpec.idFor(key.$1, key.$2),
    ]..sort();

    final rawIntervals = <RippleDeleteInterval>[
      for (final key in selected)
        _wordInterval(cues, key.$1, key.$2),
    ];
    final intervals = mergeRippleIntervals(rawIntervals, tolerance: tolerance);
    final totalDeletedMs = intervals.fold<int>(
      0,
      (sum, interval) => sum + interval.durationMs,
    );
    final remapped = _remapCaptions(cues, selected, intervals);
    final afterJson = textEditCanonicalJson(remapped);
    final afterHash = textEditCanonicalHash(remapped);
    return TextBasedEditResult(
      status: TextBasedEditStatus.applied,
      degradeReason: TextBasedEditDegradeReason.none,
      captions: remapped,
      canonicalJson: afterJson,
      canonicalHash: afterHash,
      intervals: intervals,
      totalDeletedMs: totalDeletedMs,
      deletedWordIds: deletedIds,
      undoSnapshot: TextBasedEditSnapshot(
        captions: cues,
        canonicalJson: beforeJson,
        canonicalHash: beforeHash,
      ),
    );
  }

  /// Restore the pre-edit snapshot. A second call redoes the edit (swap).
  /// Degraded results are returned unchanged. No-op results stay no-op.
  TextBasedEditResult undo(TextBasedEditResult result) {
    final snapshot = result.undoSnapshot;
    if (snapshot == null || result.isDegraded) return result;
    if (result.isNoOp) return result;
    return TextBasedEditResult(
      status: TextBasedEditStatus.applied,
      degradeReason: TextBasedEditDegradeReason.none,
      captions: snapshot.captions,
      canonicalJson: snapshot.canonicalJson,
      canonicalHash: snapshot.canonicalHash,
      intervals: snapshot.intervals,
      totalDeletedMs: snapshot.totalDeletedMs,
      undoSnapshot: result.snapshot,
    );
  }

  /// Merge overlapping or nearly-adjacent half-open intervals, in start order.
  static List<RippleDeleteInterval> mergeRippleIntervals(
    Iterable<RippleDeleteInterval> intervals, {
    int tolerance = 0,
  }) {
    if (tolerance < 0) {
      throw const StudioException(TextBasedEditCodes.toleranceInvalid);
    }
    final pending = [
      for (final interval in intervals)
        if (interval.endMs > interval.startMs) interval,
    ]..sort((a, b) {
      final byStart = a.startMs.compareTo(b.startMs);
      return byStart != 0 ? byStart : a.endMs.compareTo(b.endMs);
    });
    if (pending.isEmpty) return const [];
    final merged = <RippleDeleteInterval>[];
    var start = pending.first.startMs;
    var end = pending.first.endMs;
    for (final interval in pending.skip(1)) {
      if (interval.startMs <= end + tolerance) {
        if (interval.endMs > end) end = interval.endMs;
      } else {
        merged.add(RippleDeleteInterval(startMs: start, endMs: end));
        start = interval.startMs;
        end = interval.endMs;
      }
    }
    merged.add(RippleDeleteInterval(startMs: start, endMs: end));
    return List.unmodifiable(merged);
  }

  /// Ripple-shift a timestamp by every fully completed cut at or before [timeMs].
  /// Times strictly inside a cut clamp to that cut's start (already shifted).
  static int remapTimestamp(int timeMs, List<RippleDeleteInterval> intervals) {
    var shift = 0;
    for (final interval in intervals) {
      if (timeMs >= interval.endMs) {
        shift += interval.durationMs;
      } else if (timeMs > interval.startMs) {
        return interval.startMs - shift;
      } else {
        break;
      }
    }
    return timeMs - shift;
  }

  static TextBasedEditResult? _degrade(List<WordTimedCaption>? captions) {
    TextBasedEditDegradeReason? reason;
    if (captions == null) {
      reason = TextBasedEditDegradeReason.missingCaptions;
    } else if (captions.isEmpty) {
      reason = TextBasedEditDegradeReason.emptyCaptions;
    } else if (captions.every((caption) => caption.words.isEmpty)) {
      reason = TextBasedEditDegradeReason.noWordTimestamps;
    }
    if (reason == null) return null;
    final cues = List<WordTimedCaption>.unmodifiable(captions ?? const []);
    final json = textEditCanonicalJson(cues);
    final hash = textEditCanonicalHash(cues);
    return TextBasedEditResult(
      status: TextBasedEditStatus.degraded,
      degradeReason: reason,
      degradeMessage: reason.message,
      captions: cues,
      canonicalJson: json,
      canonicalHash: hash,
    );
  }

  static void _requireUniqueCaptionIds(List<WordTimedCaption> captions) {
    final seen = <String>{};
    for (final caption in captions) {
      if (!seen.add(caption.id)) {
        throw StudioException(
          TextBasedEditCodes.duplicateCaptionId,
          caption.id,
        );
      }
    }
  }

  static Set<(String, int)> _resolveSelection(
    List<WordTimedCaption> captions,
    Iterable<WordDeletionSpec> selection,
  ) {
    final byId = {for (final caption in captions) caption.id: caption};
    final flat = <(String, int)>[
      for (final caption in captions)
        for (final word in caption.words) (caption.id, word.index),
    ];
    final wordIds = <String, (String, int)>{
      for (final key in flat) WordDeletionSpec.idFor(key.$1, key.$2): key,
    };
    final selected = <(String, int)>{};

    void addIndex(String captionId, int index) {
      final caption = byId[captionId];
      if (caption == null || index < 0 || index >= caption.words.length) {
        throw StudioException(
          TextBasedEditCodes.wordNotFound,
          WordDeletionSpec.idFor(captionId, index),
        );
      }
      selected.add((captionId, index));
    }

    for (final spec in selection) {
      final global = spec.globalIndex;
      if (global != null) {
        if (global < 0 || global >= flat.length) {
          throw StudioException(
            TextBasedEditCodes.wordNotFound,
            'global:$global',
          );
        }
        selected.add(flat[global]);
        continue;
      }
      final wordId = spec.wordId;
      if (wordId != null) {
        final mapped = wordIds[wordId] ?? _parseWordId(wordId, byId);
        addIndex(mapped.$1, mapped.$2);
        continue;
      }
      final captionId = spec.captionId;
      final start = spec.startIndex;
      final end = spec.endIndex;
      if (captionId == null || start == null || end == null) {
        throw const StudioException(TextBasedEditCodes.wordNotFound);
      }
      final lo = start < end ? start : end;
      final hi = start < end ? end : start;
      for (var index = lo; index <= hi; index++) {
        addIndex(captionId, index);
      }
    }
    return selected;
  }

  static (String, int) _parseWordId(
    String wordId,
    Map<String, WordTimedCaption> byId,
  ) {
    final sep = wordId.lastIndexOf(':');
    if (sep <= 0 || sep == wordId.length - 1) {
      throw StudioException(TextBasedEditCodes.wordNotFound, wordId);
    }
    final index = int.tryParse(wordId.substring(sep + 1));
    final captionId = wordId.substring(0, sep);
    if (index == null || !byId.containsKey(captionId)) {
      throw StudioException(TextBasedEditCodes.wordNotFound, wordId);
    }
    return (captionId, index);
  }

  static RippleDeleteInterval _wordInterval(
    List<WordTimedCaption> captions,
    String captionId,
    int index,
  ) {
    final word = captions
        .firstWhere((caption) => caption.id == captionId)
        .words[index];
    return RippleDeleteInterval(startMs: word.startMs, endMs: word.endMs);
  }

  static List<WordTimedCaption> _remapCaptions(
    List<WordTimedCaption> captions,
    Set<(String, int)> selected,
    List<RippleDeleteInterval> intervals,
  ) {
    final remapped = <WordTimedCaption>[];
    for (final caption in captions) {
      final hadWords = caption.words.isNotEmpty;
      final keptWords = <TimedWord>[];
      for (final word in caption.words) {
        if (selected.contains((caption.id, word.index))) continue;
        for (final remnant in _subtractWord(word, intervals)) {
          keptWords.add(remnant);
        }
      }
      final start = remapTimestamp(caption.startMs, intervals);
      final end = remapTimestamp(caption.endMs, intervals);
      if (hadWords && keptWords.isEmpty) continue;
      if (!hadWords) {
        if (end <= start) continue;
        remapped.add(
          WordTimedCaption(
            id: caption.id,
            startMs: start,
            endMs: end,
            language: caption.language,
            text: caption.text,
          ),
        );
        continue;
      }
      var cueStart = start;
      var cueEnd = end;
      if (cueEnd <= cueStart) {
        cueStart = keptWords.first.startMs;
        cueEnd = keptWords.fold<int>(
          keptWords.first.endMs,
          (maxEnd, word) => word.endMs > maxEnd ? word.endMs : maxEnd,
        );
      }
      if (cueEnd <= cueStart) {
        cueEnd = cueStart + 1;
      }
      remapped.add(
        WordTimedCaption(
          id: caption.id,
          startMs: cueStart,
          endMs: cueEnd,
          language: caption.language,
          words: keptWords,
        ),
      );
    }
    return List.unmodifiable(remapped);
  }

  static List<TimedWord> _subtractWord(
    TimedWord word,
    List<RippleDeleteInterval> intervals,
  ) {
    if (word.isInstant) {
      final t = word.startMs;
      for (final interval in intervals) {
        if (t >= interval.startMs && t < interval.endMs) return const [];
      }
      final shifted = remapTimestamp(t, intervals);
      return [
        TimedWord(
          text: word.text,
          startMs: shifted,
          endMs: shifted,
          index: word.index,
        ),
      ];
    }
    var segments = [(word.startMs, word.endMs)];
    for (final interval in intervals) {
      final next = <(int, int)>[];
      for (final segment in segments) {
        if (segment.$2 <= interval.startMs || segment.$1 >= interval.endMs) {
          next.add(segment);
          continue;
        }
        if (segment.$1 < interval.startMs) {
          next.add((segment.$1, interval.startMs));
        }
        if (segment.$2 > interval.endMs) {
          next.add((interval.endMs, segment.$2));
        }
      }
      segments = next;
    }
    return [
      for (final segment in segments)
        if (segment.$2 > segment.$1)
          TimedWord(
            text: word.text,
            startMs: remapTimestamp(segment.$1, intervals),
            endMs: remapTimestamp(segment.$2, intervals),
            index: word.index,
          ),
    ];
  }
}
