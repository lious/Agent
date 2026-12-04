/// Input DTOs, cut / keep intervals, suppression records, error codes,
/// and the FFmpeg command plan for Increment 22.02. Web-safe: no dart:io.
///
/// Public type names deliberately avoid colliding with
/// `studio_document`'s [RippleDeleteInterval] / [TextBasedEditEngine]
/// and with `silence_jump_cut`'s [FillerWordRegion].
library;

import 'filler_cut_json.dart';

/// Stable degrade / error codes returned by [FillerCutPlanner]. The
/// planner never invents, guesses, or runs ASR to fill in missing
/// word-level timestamps.
abstract final class FillerCutCodes {
  /// [FillerCutPlanner.plan] was called with a null or empty word list.
  static const missingWordTimestamps = 'FILLER_CUT_MISSING_WORD_TIMESTAMPS';

  /// A word interval is reversed, negative, non-monotonic, or extends
  /// past the source duration.
  static const invalidWordTimestamps = 'FILLER_CUT_INVALID_WORD_TIMESTAMPS';

  /// A word has empty text after normalization (and is not a legal
  /// timing gap — empty tokens are never treated as legal gaps).
  static const invalidWordText = 'FILLER_CUT_INVALID_WORD_TEXT';

  /// A word index is negative or duplicated.
  static const invalidWordIndex = 'FILLER_CUT_INVALID_WORD_INDEX';

  /// [sourceDurationMs] is not a positive safe integer.
  static const invalidSourceDuration = 'FILLER_CUT_INVALID_SOURCE_DURATION';
}

/// Reasons recorded on committed cuts or suppressed candidates.
abstract final class FillerCutReasons {
  static const fillerLexicon = 'filler_lexicon';
  static const userEdited = 'user_edited';
  static const locked = 'locked';
  static const sentenceStartProtect = 'sentence_start_protect';
  static const minFillerDuration = 'min_filler_duration';
  static const lexicalLike = 'lexical_like';
  static const frameAlignEmpty = 'frame_align_empty';
}

/// One caller-supplied word-level timestamp.
///
/// This is intentionally a local DTO of the same shape as a
/// `WordLevelCaptionBinding` word, so Increment 22.02 does not have to
/// modify `packages/studio_document/lib/text_based_edit.dart`.
final class FillerCutWordTimestamp {
  FillerCutWordTimestamp({
    required int wordIndex,
    required this.text,
    required int startMs,
    required int endMs,
    this.userEdited = false,
    this.locked = false,
  }) : wordIndex = _index(wordIndex),
       startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs') {
    if (this.endMs <= this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be > startMs (${this.startMs})',
      );
    }
  }

  static const jsonKeys = <String>[
    'endMs',
    'locked',
    'startMs',
    'text',
    'userEdited',
    'wordIndex',
  ];

  final int wordIndex;
  final String text;
  final int startMs;
  final int endMs;
  final bool userEdited;
  final bool locked;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {
    'endMs': endMs,
    'locked': locked,
    'startMs': startMs,
    'text': text,
    'userEdited': userEdited,
    'wordIndex': wordIndex,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerCutWordTimestamp.fromJson(Map<String, Object?> json) =>
      FillerCutWordTimestamp(
        wordIndex: requireJsonInt(json, 'wordIndex'),
        text: requireJsonString(json, 'text'),
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
        userEdited: requireJsonBool(json, 'userEdited'),
        locked: requireJsonBool(json, 'locked'),
      );

  @override
  bool operator ==(Object other) =>
      other is FillerCutWordTimestamp &&
      other.wordIndex == wordIndex &&
      other.text == text &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.userEdited == userEdited &&
      other.locked == locked;

  @override
  int get hashCode =>
      Object.hash(wordIndex, text, startMs, endMs, userEdited, locked);

  @override
  String toString() =>
      'FillerCutWordTimestamp(#$wordIndex "$text" $startMs-$endMs '
      'edited=$userEdited locked=$locked)';

  static int _index(int value) {
    requireNonNegativeInt(value, 'wordIndex');
    requireSafeInt(value, 'wordIndex');
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// A half-open `[startMs, endMs)` interval that may be ripple-deleted.
///
/// Named [FillerRippleCutInterval] to avoid colliding with
/// `studio_document`'s `RippleDeleteInterval`.
final class FillerRippleCutInterval {
  FillerRippleCutInterval({
    required int startMs,
    required int endMs,
    required String matchedLexeme,
    required String reason,
    required List<int> wordIndexes,
  }) : startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs'),
       matchedLexeme = requireNonEmptyString(matchedLexeme, 'matchedLexeme'),
       reason = requireNonEmptyString(reason, 'reason'),
       wordIndexes = unmodifiableList(wordIndexes) {
    if (this.endMs <= this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be > startMs (${this.startMs})',
      );
    }
    for (var i = 0; i < this.wordIndexes.length; i++) {
      requireNonNegativeInt(this.wordIndexes[i], 'wordIndexes[$i]');
    }
  }

  static const jsonKeys = <String>[
    'durationMs',
    'endMs',
    'matchedLexeme',
    'reason',
    'startMs',
    'wordIndexes',
  ];

  final int startMs;
  final int endMs;
  final String matchedLexeme;
  final String reason;
  final List<int> wordIndexes;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {
    'durationMs': durationMs,
    'endMs': endMs,
    'matchedLexeme': matchedLexeme,
    'reason': reason,
    'startMs': startMs,
    'wordIndexes': List<int>.from(wordIndexes),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerRippleCutInterval.fromJson(Map<String, Object?> json) =>
      FillerRippleCutInterval(
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
        matchedLexeme: requireJsonString(json, 'matchedLexeme'),
        reason: requireJsonString(json, 'reason'),
        wordIndexes: requireJsonIntList(json, 'wordIndexes'),
      );

  @override
  bool operator ==(Object other) =>
      other is FillerRippleCutInterval &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.matchedLexeme == matchedLexeme &&
      other.reason == reason &&
      listEquals(other.wordIndexes, wordIndexes);

  @override
  int get hashCode => Object.hash(
    startMs,
    endMs,
    matchedLexeme,
    reason,
    Object.hashAll(wordIndexes),
  );

  @override
  String toString() =>
      'FillerRippleCutInterval($startMs-$endMs $matchedLexeme $reason)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// A filler-lexicon hit that was not turned into a cut.
final class FillerCutSuppressedHit {
  FillerCutSuppressedHit({
    required int startMs,
    required int endMs,
    required String matchedLexeme,
    required String reason,
    required List<int> wordIndexes,
  }) : startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs'),
       matchedLexeme = requireNonEmptyString(matchedLexeme, 'matchedLexeme'),
       reason = requireNonEmptyString(reason, 'reason'),
       wordIndexes = unmodifiableList(wordIndexes) {
    if (this.endMs < this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be >= startMs (${this.startMs})',
      );
    }
    for (var i = 0; i < this.wordIndexes.length; i++) {
      requireNonNegativeInt(this.wordIndexes[i], 'wordIndexes[$i]');
    }
  }

  static const jsonKeys = <String>[
    'durationMs',
    'endMs',
    'matchedLexeme',
    'reason',
    'startMs',
    'wordIndexes',
  ];

  final int startMs;
  final int endMs;
  final String matchedLexeme;
  final String reason;
  final List<int> wordIndexes;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {
    'durationMs': durationMs,
    'endMs': endMs,
    'matchedLexeme': matchedLexeme,
    'reason': reason,
    'startMs': startMs,
    'wordIndexes': List<int>.from(wordIndexes),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerCutSuppressedHit.fromJson(Map<String, Object?> json) =>
      FillerCutSuppressedHit(
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
        matchedLexeme: requireJsonString(json, 'matchedLexeme'),
        reason: requireJsonString(json, 'reason'),
        wordIndexes: requireJsonIntList(json, 'wordIndexes'),
      );

  @override
  bool operator ==(Object other) =>
      other is FillerCutSuppressedHit &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.matchedLexeme == matchedLexeme &&
      other.reason == reason &&
      listEquals(other.wordIndexes, wordIndexes);

  @override
  int get hashCode => Object.hash(
    startMs,
    endMs,
    matchedLexeme,
    reason,
    Object.hashAll(wordIndexes),
  );

  @override
  String toString() =>
      'FillerCutSuppressedHit($matchedLexeme $reason $startMs-$endMs)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// One retained (non-cut) half-open segment of the source, in source
/// time, already frame-aligned and in chronological order.
final class FillerKeptSegment {
  FillerKeptSegment({required int startMs, required int endMs})
    : startMs = _nonNegative(startMs, 'startMs'),
      endMs = _nonNegative(endMs, 'endMs') {
    if (this.endMs <= this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be > startMs (${this.startMs})',
      );
    }
  }

  static const jsonKeys = <String>['durationMs', 'endMs', 'startMs'];

  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {
    'durationMs': durationMs,
    'endMs': endMs,
    'startMs': startMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerKeptSegment.fromJson(Map<String, Object?> json) =>
      FillerKeptSegment(
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is FillerKeptSegment &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);

  @override
  String toString() => 'FillerKeptSegment($startMs-$endMs)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// Deterministic FFmpeg argument list that trims kept segments and
/// concatenates them with audio and video in lockstep.
final class FillerCutFfmpegCommand {
  FillerCutFfmpegCommand({
    required List<String> args,
    required this.filterComplex,
    required String outputFilename,
  }) : args = unmodifiableList(args),
       outputFilename = requireNonEmptyString(outputFilename, 'outputFilename') {
    if (this.args.isEmpty) {
      throw ArgumentError.value(this.args, 'args', 'must not be empty');
    }
    if (this.args.last != this.outputFilename &&
        this.args.last != outputPlaceholder) {
      throw ArgumentError.value(
        this.args.last,
        'args',
        'must end with outputFilename or $outputPlaceholder',
      );
    }
  }

  /// Placeholder substituted by the caller for the source media path.
  static const inputPlaceholder = 'INPUT';

  /// Placeholder substituted by the caller for the composed output path.
  static const outputPlaceholder = 'OUTPUT';

  static const defaultOutputFilename = 'filler_cut_output.mp4';

  static const jsonKeys = <String>[
    'args',
    'filterComplex',
    'outputFilename',
  ];

  /// Full FFmpeg argument list (not including the `ffmpeg` binary).
  final List<String> args;

  /// `-filter_complex` graph, or an empty string for a stream-copy
  /// no-op (no cuts).
  final String filterComplex;

  final String outputFilename;

  Map<String, Object?> toJson() => {
    'args': List<String>.from(args),
    'filterComplex': filterComplex,
    'outputFilename': outputFilename,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerCutFfmpegCommand.fromJson(Map<String, Object?> json) =>
      FillerCutFfmpegCommand(
        args: requireJsonStringList(json, 'args'),
        filterComplex: requireJsonString(json, 'filterComplex'),
        outputFilename: requireJsonString(json, 'outputFilename'),
      );

  @override
  bool operator ==(Object other) =>
      other is FillerCutFfmpegCommand &&
      listEquals(other.args, args) &&
      other.filterComplex == filterComplex &&
      other.outputFilename == outputFilename;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(args), filterComplex, outputFilename);

  @override
  String toString() =>
      'FillerCutFfmpegCommand(${args.length} args -> $outputFilename)';
}
