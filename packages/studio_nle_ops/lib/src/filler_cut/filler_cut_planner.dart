/// Deterministic filler-word / disfluency cut planner and FFmpeg
/// trim/concat compiler. Web-safe: no dart:io. Never invents ASR.
library;

import 'filler_cut_config.dart';
import 'filler_cut_json.dart';
import 'filler_cut_models.dart';
import 'filler_cut_plan.dart';

/// Default English and Chinese filler phrases required by the Phase 22
/// plan, plus helpers that merge a caller-supplied appendix.
///
/// Phrase matching is case- and punctuation-insensitive. Chinese
/// multi-character phrases also match when they arrive already split
/// into consecutive characters or common sub-chunks.
abstract final class FillerCutLexicon {
  static const List<String> defaultPhrases = <String>[
    'um',
    'uh',
    'er',
    'ah',
    'like',
    'you know',
    'sort of',
    'kind of',
    'i mean',
    '嗯',
    '啊',
    '那个',
    '就是说',
  ];

  /// Merge [extra] onto the default list, normalize, de-duplicate, and
  /// sort deterministically (longer phrases first, then lexicographic).
  static List<List<String>> compile([Iterable<String> extra = const []]) {
    final sequences = <String, List<String>>{};
    void addPhrase(String raw) {
      final tokens = tokenizePhrase(raw);
      if (tokens.isEmpty) return;
      sequences[tokens.join('\u{1f}')] = tokens;
      _addChineseSplits(sequences, tokens);
    }

    for (final phrase in defaultPhrases) {
      addPhrase(phrase);
    }
    for (final phrase in extra) {
      addPhrase(phrase);
    }

    final compiled = sequences.values.toList()
      ..sort((a, b) {
        final byLength = b.length.compareTo(a.length);
        if (byLength != 0) return byLength;
        return a.join(' ').compareTo(b.join(' '));
      });
    return compiled;
  }

  /// Normalize a single word or a whole phrase into match tokens.
  static List<String> tokenizePhrase(String raw) {
    final pieces = raw.trim().split(RegExp(r'\s+'));
    final tokens = <String>[];
    for (final piece in pieces) {
      final token = normalizeToken(piece);
      if (token.isNotEmpty) tokens.add(token);
    }
    return tokens;
  }

  /// Lower-case, trim, and strip leading/trailing punctuation. Internal
  /// letters and CJK characters are preserved.
  static String normalizeToken(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final lower = trimmed.toLowerCase();
    var start = 0;
    var end = lower.length;
    while (start < end && _isStrippable(lower.codeUnitAt(start))) {
      start++;
    }
    while (end > start && _isStrippable(lower.codeUnitAt(end - 1))) {
      end--;
    }
    return start == 0 && end == lower.length ? lower : lower.substring(start, end);
  }

  static bool _isStrippable(int unit) {
    if (unit <= 0x20) return true;
    if (unit >= 0x21 && unit <= 0x2f) return true;
    if (unit >= 0x3a && unit <= 0x40) return true;
    if (unit >= 0x5b && unit <= 0x60) return true;
    if (unit >= 0x7b && unit <= 0x7e) return true;
    switch (unit) {
      case 0x00a0:
      case 0x2018:
      case 0x2019:
      case 0x201c:
      case 0x201d:
      case 0x2026:
      case 0x3001:
      case 0x3002:
      case 0x300c:
      case 0x300d:
      case 0x300e:
      case 0x300f:
      case 0x3010:
      case 0x3011:
      case 0xff01:
      case 0xff08:
      case 0xff09:
      case 0xff0c:
      case 0xff0e:
      case 0xff1a:
      case 0xff1b:
      case 0xff1f:
        return true;
      default:
        return false;
    }
  }

  static void _addChineseSplits(
    Map<String, List<String>> sequences,
    List<String> tokens,
  ) {
    if (tokens.length != 1) return;
    final phrase = tokens.single;
    if (!_isAllCjk(phrase) || phrase.length < 2) return;
    if (phrase.length == 2) {
      sequences['${phrase[0]}\u{1f}${phrase[1]}'] = [phrase[0], phrase[1]];
      return;
    }
    // 就是说 → 就是+说 and 就+是+说; same idea for longer phrases.
    final chars = [for (var i = 0; i < phrase.length; i++) phrase[i]];
    sequences[chars.join('\u{1f}')] = chars;
    if (phrase.length == 3) {
      sequences['${phrase.substring(0, 2)}\u{1f}${phrase[2]}'] = [
        phrase.substring(0, 2),
        phrase[2],
      ];
      sequences['${phrase[0]}\u{1f}${phrase.substring(1)}'] = [
        phrase[0],
        phrase.substring(1),
      ];
    }
  }

  static bool _isAllCjk(String text) {
    for (final unit in text.runes) {
      final isCjk =
          (unit >= 0x4e00 && unit <= 0x9fff) ||
          (unit >= 0x3400 && unit <= 0x4dbf) ||
          (unit >= 0x3000 && unit <= 0x303f);
      if (!isCjk) return false;
    }
    return text.isNotEmpty;
  }
}

/// Compiles a validated [FillerCutConfig] plus caller-supplied
/// word-level timestamps into a deterministic [FillerCutPlan]. The
/// planner never mutates its inputs, never imports dart:io, and never
/// invents word timings.
final class FillerCutPlanner {
  const FillerCutPlanner();

  /// Plan ripple-delete cuts for fillers in [words].
  ///
  /// [words] must be provided and non-empty. A null or empty list
  /// returns [FillerCutCodes.missingWordTimestamps] — the planner will
  /// not invent or guess an ASR transcript.
  FillerCutOutcome plan({
    required FillerCutConfig config,
    required int sourceDurationMs,
    List<FillerCutWordTimestamp>? words,
    List<String> extraLexicon = const [],
  }) {
    if (sourceDurationMs <= 0 || sourceDurationMs > maxSafeInt) {
      return FillerCutOutcome.error(
        FillerCutCodes.invalidSourceDuration,
        'sourceDurationMs must be a positive integer <= 2^53 - 1',
      );
    }
    if (words == null || words.isEmpty) {
      return FillerCutOutcome.error(
        FillerCutCodes.missingWordTimestamps,
        'Word-level timestamps are required; filler cuts will not be '
        'invented from audio and ASR will not be guessed.',
      );
    }

    final validated = _validateWords(words, sourceDurationMs);
    if (validated.error != null) return validated.error!;
    final ordered = validated.words;

    final lexicon = FillerCutLexicon.compile(extraLexicon);
    final normalized = [
      for (final word in ordered) FillerCutLexicon.normalizeToken(word.text),
    ];

    final suppressed = <FillerCutSuppressedHit>[];
    final rawCuts = <_RawCut>[];
    var cursor = 0;
    while (cursor < ordered.length) {
      final match = _longestMatch(normalized, cursor, lexicon);
      if (match == null) {
        cursor++;
        continue;
      }
      final first = ordered[match.start];
      final last = ordered[match.endExclusive - 1];
      final indexes = [
        for (var i = match.start; i < match.endExclusive; i++)
          ordered[i].wordIndex,
      ];

      String? suppressReason;
      if (match.lexeme == 'like' &&
          !_isFillerLike(ordered, normalized, match, lexicon)) {
        suppressReason = FillerCutReasons.lexicalLike;
      } else if (_anyLocked(ordered, match)) {
        suppressReason = FillerCutReasons.locked;
      } else if (_anyUserEdited(ordered, match)) {
        suppressReason = FillerCutReasons.userEdited;
      } else if (config.sentenceStartProtect &&
          _isSentenceStart(ordered, match.start)) {
        suppressReason = FillerCutReasons.sentenceStartProtect;
      } else if (last.endMs - first.startMs < config.minFillerDurationMs) {
        suppressReason = FillerCutReasons.minFillerDuration;
      }

      if (suppressReason != null) {
        suppressed.add(
          FillerCutSuppressedHit(
            startMs: first.startMs,
            endMs: last.endMs,
            matchedLexeme: match.lexeme,
            reason: suppressReason,
            wordIndexes: indexes,
          ),
        );
      } else {
        rawCuts.add(
          _RawCut(
            startIndex: match.start,
            endIndexExclusive: match.endExclusive,
            startMs: first.startMs,
            endMs: last.endMs,
            matchedLexeme: match.lexeme,
            wordIndexes: indexes,
          ),
        );
      }
      cursor = match.endExclusive;
    }

    suppressed.sort((a, b) {
      final byStart = a.startMs.compareTo(b.startMs);
      if (byStart != 0) return byStart;
      final byLexeme = a.matchedLexeme.compareTo(b.matchedLexeme);
      if (byLexeme != 0) return byLexeme;
      return a.reason.compareTo(b.reason);
    });

    final builtCuts = <FillerRippleCutInterval>[];
    for (final raw in rawCuts) {
      final padded = _padClampAlign(
        raw: raw,
        words: ordered,
        sourceDurationMs: sourceDurationMs,
        config: config,
      );
      if (padded == null) {
        suppressed.add(
          FillerCutSuppressedHit(
            startMs: raw.startMs,
            endMs: raw.endMs,
            matchedLexeme: raw.matchedLexeme,
            reason: FillerCutReasons.frameAlignEmpty,
            wordIndexes: raw.wordIndexes,
          ),
        );
        continue;
      }
      builtCuts.add(padded);
    }

    var cuts = _mergeCuts(builtCuts);
    cuts = _absorbShortKeeps(cuts, sourceDurationMs, config.minKeepDurationMs);
    final keptSegments = _complement(cuts, sourceDurationMs);
    final keptWords = [
      for (final word in ordered)
        if (!_fullyCovered(word, cuts)) word.wordIndex,
    ];
    final commands = [
      _compileFfmpegCommand(keptSegments, sourceDurationMs, config.fps),
    ];

    return FillerCutOutcome.ok(
      FillerCutPlan(
        config: config,
        sourceDurationMs: sourceDurationMs,
        cuts: cuts,
        keptSegments: keptSegments,
        keptWords: keptWords,
        suppressed: suppressed,
        ffmpegCutCommands: commands,
        totalWordCount: ordered.length,
      ),
    );
  }
}

class _ValidatedWords {
  const _ValidatedWords(this.words, this.error);
  final List<FillerCutWordTimestamp> words;
  final FillerCutOutcome? error;
}

_ValidatedWords _validateWords(
  List<FillerCutWordTimestamp> words,
  int sourceDurationMs,
) {
  final seenIndexes = <int>{};
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (!seenIndexes.add(word.wordIndex)) {
      return _ValidatedWords(
        const [],
        FillerCutOutcome.error(
          FillerCutCodes.invalidWordIndex,
          'words[$i].wordIndex ${word.wordIndex} is not unique',
        ),
      );
    }
    final normalized = FillerCutLexicon.normalizeToken(word.text);
    if (normalized.isEmpty) {
      return _ValidatedWords(
        const [],
        FillerCutOutcome.error(
          FillerCutCodes.invalidWordText,
          'words[$i].text is empty after normalization; empty tokens are '
          'not treated as legal timing gaps',
        ),
      );
    }
    if (word.endMs > sourceDurationMs) {
      return _ValidatedWords(
        const [],
        FillerCutOutcome.error(
          FillerCutCodes.invalidWordTimestamps,
          'words[$i].endMs ${word.endMs} exceeds sourceDurationMs '
          '($sourceDurationMs)',
        ),
      );
    }
  }

  final ordered = List<FillerCutWordTimestamp>.from(words)
    ..sort((a, b) {
      final byStart = a.startMs.compareTo(b.startMs);
      if (byStart != 0) return byStart;
      final byIndex = a.wordIndex.compareTo(b.wordIndex);
      if (byIndex != 0) return byIndex;
      return a.endMs.compareTo(b.endMs);
    });

  for (var i = 0; i < ordered.length; i++) {
    if (i == 0) continue;
    if (ordered[i].startMs < ordered[i - 1].startMs) {
      return _ValidatedWords(
        const [],
        FillerCutOutcome.error(
          FillerCutCodes.invalidWordTimestamps,
          'word timestamps must be monotonic in startMs',
        ),
      );
    }
    if (ordered[i].startMs <= ordered[i - 1].startMs) {
      return _ValidatedWords(
        const [],
        FillerCutOutcome.error(
          FillerCutCodes.invalidWordTimestamps,
          'word startMs values must be strictly increasing',
        ),
      );
    }
    if (ordered[i].startMs < ordered[i - 1].endMs) {
      return _ValidatedWords(
        const [],
        FillerCutOutcome.error(
          FillerCutCodes.invalidWordTimestamps,
          'word intervals must not overlap (words are monotonic and '
          'half-open)',
        ),
      );
    }
  }

  return _ValidatedWords(ordered, null);
}

class _PhraseMatch {
  const _PhraseMatch({
    required this.start,
    required this.endExclusive,
    required this.lexeme,
  });

  final int start;
  final int endExclusive;
  final String lexeme;
}

class _RawCut {
  const _RawCut({
    required this.startIndex,
    required this.endIndexExclusive,
    required this.startMs,
    required this.endMs,
    required this.matchedLexeme,
    required this.wordIndexes,
  });

  final int startIndex;
  final int endIndexExclusive;
  final int startMs;
  final int endMs;
  final String matchedLexeme;
  final List<int> wordIndexes;
}

_PhraseMatch? _longestMatch(
  List<String> normalized,
  int start,
  List<List<String>> lexicon,
) {
  for (final tokens in lexicon) {
    if (start + tokens.length > normalized.length) continue;
    var ok = true;
    for (var i = 0; i < tokens.length; i++) {
      if (normalized[start + i] != tokens[i]) {
        ok = false;
        break;
      }
    }
    if (ok) {
      return _PhraseMatch(
        start: start,
        endExclusive: start + tokens.length,
        lexeme: tokens.join(' '),
      );
    }
  }
  return null;
}

bool _anyLocked(List<FillerCutWordTimestamp> words, _PhraseMatch match) {
  for (var i = match.start; i < match.endExclusive; i++) {
    if (words[i].locked) return true;
  }
  return false;
}

bool _anyUserEdited(List<FillerCutWordTimestamp> words, _PhraseMatch match) {
  for (var i = match.start; i < match.endExclusive; i++) {
    if (words[i].userEdited) return true;
  }
  return false;
}

bool _isSentenceStart(List<FillerCutWordTimestamp> words, int index) {
  if (index <= 0) return true;
  final previous = words[index - 1];
  if (_endsWithSentencePunct(previous.text)) return true;
  return words[index].startMs - previous.endMs >= FillerCutConfig.sentenceGapMs;
}

bool _endsWithSentencePunct(String text) {
  final trimmed = text.trimRight();
  if (trimmed.isEmpty) return false;
  switch (trimmed.codeUnitAt(trimmed.length - 1)) {
    case 0x2e: // .
    case 0x3f: // ?
    case 0x21: // !
    case 0x3002: // 。
    case 0xff1f: // ？
    case 0xff01: // ！
    case 0x2026: // …
      return true;
    default:
      return false;
  }
}

/// Conservative, deterministic disambiguation for English "like".
///
/// The Phase 22 plan does not spell out a detailed rule. This planner
/// prefers to KEEP a real-word "like" and only cuts when the token
/// looks like a hesitation:
///
/// * KEEP when the next token is a determiner / article
///   (`a`/`an`/`the`/`this`/`that`/`these`/`those`/`my`/`your`/…).
/// * KEEP when the next token is `to` (infinitive: "like to go").
/// * KEEP when the previous token is a subject pronoun / auxiliary
///   that licenses a verb (`i`/`we`/`you`/`they`/`he`/`she`/`it`/
///   `really`/`don't`/…) and the following gap is short, with a
///   non-filler next token — "I like pizza".
/// * KEEP when the next token looks like a content word (not a
///   filler, length >= 2) and the following gap is short.
/// * CUT when the token is isolated (pauses on both sides at or
///   above [_likePauseMs]), sits next to another filler, or opens
///   a sentence without a determiner / noun phrase after it.
/// * Ambiguous cases default to KEEP.
bool _isFillerLike(
  List<FillerCutWordTimestamp> words,
  List<String> normalized,
  _PhraseMatch match,
  List<List<String>> lexicon,
) {
  const pauseMs = 180;
  const determiners = <String>{
    'a',
    'an',
    'the',
    'this',
    'that',
    'these',
    'those',
    'my',
    'your',
    'his',
    'her',
    'our',
    'their',
    'some',
    'any',
    'no',
  };
  const subjects = <String>{
    'i',
    'we',
    'you',
    'they',
    'he',
    'she',
    'it',
    'id',
    "i'd",
    "we'd",
    "they'd",
    "he'd",
    "she'd",
    'really',
    'just',
    'not',
    'dont',
    "don't",
    'doesnt',
    "doesn't",
    'didnt',
    "didn't",
    'would',
    'will',
    'do',
    'does',
    'did',
  };

  final index = match.start;
  final word = words[index];
  final prevGap = index == 0
      ? pauseMs
      : word.startMs - words[index - 1].endMs;
  final nextGap = index + 1 >= words.length
      ? pauseMs
      : words[index + 1].startMs - word.endMs;
  final prevToken = index == 0 ? '' : normalized[index - 1];
  final nextToken = index + 1 >= normalized.length ? '' : normalized[index + 1];

  bool isLexiconFiller(String token) {
    if (token.isEmpty) return false;
    if (token == 'like') return true;
    for (final phrase in lexicon) {
      if (phrase.length == 1 && phrase.single == token) return true;
    }
    return false;
  }

  if (nextToken.isNotEmpty && determiners.contains(nextToken)) {
    return false;
  }
  if (nextToken == 'to') {
    return false;
  }

  final nextIsContent =
      nextToken.length >= 2 && !isLexiconFiller(nextToken);
  if (subjects.contains(prevToken) && nextIsContent && nextGap < pauseMs) {
    return false;
  }
  if (nextIsContent && nextGap < pauseMs && prevGap < pauseMs) {
    return false;
  }

  final isolated = prevGap >= pauseMs && nextGap >= pauseMs;
  final nextToFiller =
      isLexiconFiller(prevToken) || isLexiconFiller(nextToken);
  if (isolated || nextToFiller) {
    return true;
  }
  if (_isSentenceStart(words, index) && !nextIsContent) {
    return true;
  }
  return false;
}

FillerRippleCutInterval? _padClampAlign({
  required _RawCut raw,
  required List<FillerCutWordTimestamp> words,
  required int sourceDurationMs,
  required FillerCutConfig config,
}) {
  final previous = raw.startIndex > 0 ? words[raw.startIndex - 1] : null;
  final next = raw.endIndexExclusive < words.length
      ? words[raw.endIndexExclusive]
      : null;

  var start = raw.startMs - config.padBeforeMs;
  if (start < 0) start = 0;
  final leftBound = _leftPadBound(previous, raw.startMs);
  if (start < leftBound) start = leftBound;

  var end = raw.endMs + config.padAfterMs;
  if (end > sourceDurationMs) end = sourceDurationMs;
  final rightBound = _rightPadBound(next, raw.endMs, sourceDurationMs);
  if (end > rightBound) end = rightBound;

  if (end <= start) return null;

  var alignedStart = alignTimestampMsToFps(start, config.fps);
  var alignedEnd = alignTimestampMsToFps(end, config.fps);
  if (alignedStart < leftBound) {
    alignedStart = alignTimestampMsAtOrAfter(leftBound, leftBound, config.fps);
  }
  if (alignedStart < 0) alignedStart = 0;
  if (alignedEnd > rightBound) {
    alignedEnd = alignTimestampMsAtOrBefore(rightBound, rightBound, config.fps);
  }
  if (alignedEnd > sourceDurationMs) alignedEnd = sourceDurationMs;
  if (alignedEnd <= alignedStart) {
    alignedEnd = alignTimestampMsAtOrAfter(
      alignedStart + 1,
      alignedStart + 1,
      config.fps,
    );
    if (alignedEnd > rightBound || alignedEnd > sourceDurationMs) {
      return null;
    }
  }
  return FillerRippleCutInterval(
    startMs: alignedStart,
    endMs: alignedEnd,
    matchedLexeme: raw.matchedLexeme,
    reason: FillerCutReasons.fillerLexicon,
    wordIndexes: raw.wordIndexes,
  );
}

int _leftPadBound(FillerCutWordTimestamp? previous, int rawStart) {
  if (previous == null) return 0;
  if (rawStart >= previous.endMs) {
    return previous.endMs;
  }
  final mid = previous.startMs + (previous.endMs - previous.startMs) ~/ 2;
  return mid < rawStart ? mid : rawStart;
}

int _rightPadBound(
  FillerCutWordTimestamp? next,
  int rawEnd,
  int sourceDurationMs,
) {
  if (next == null) return sourceDurationMs;
  if (rawEnd <= next.startMs) {
    return next.startMs;
  }
  final mid = next.startMs + (next.endMs - next.startMs) ~/ 2;
  return mid > rawEnd ? mid : rawEnd;
}

List<FillerRippleCutInterval> _mergeCuts(
  List<FillerRippleCutInterval> cuts,
) {
  if (cuts.isEmpty) return const [];
  final ordered = List<FillerRippleCutInterval>.from(cuts)
    ..sort((a, b) {
      final byStart = a.startMs.compareTo(b.startMs);
      if (byStart != 0) return byStart;
      return a.endMs.compareTo(b.endMs);
    });
  final merged = <FillerRippleCutInterval>[ordered.first];
  for (var i = 1; i < ordered.length; i++) {
    final current = ordered[i];
    final last = merged.last;
    if (current.startMs <= last.endMs) {
      final lexemes = last.matchedLexeme == current.matchedLexeme
          ? last.matchedLexeme
          : '${last.matchedLexeme}+${current.matchedLexeme}';
      final indexes = <int>[...last.wordIndexes];
      for (final index in current.wordIndexes) {
        if (!indexes.contains(index)) indexes.add(index);
      }
      merged[merged.length - 1] = FillerRippleCutInterval(
        startMs: last.startMs,
        endMs: current.endMs > last.endMs ? current.endMs : last.endMs,
        matchedLexeme: lexemes,
        reason: FillerCutReasons.fillerLexicon,
        wordIndexes: indexes,
      );
    } else {
      merged.add(current);
    }
  }
  return merged;
}

List<FillerRippleCutInterval> _absorbShortKeeps(
  List<FillerRippleCutInterval> cuts,
  int sourceDurationMs,
  int minKeepDurationMs,
) {
  if (cuts.isEmpty || minKeepDurationMs <= 0) return cuts;
  var current = cuts;
  // Bound the loop by the number of keep fragments plus one.
  for (var step = 0; step < 64; step++) {
    final kept = _complement(current, sourceDurationMs);
    FillerKeptSegment? short;
    for (final segment in kept) {
      if (segment.durationMs < minKeepDurationMs) {
        short = segment;
        break;
      }
    }
    if (short == null) return current;
    if (short.startMs == 0 && short.endMs == sourceDurationMs) {
      return current;
    }
    if (short.startMs == 0) {
      current = _extendFirstCutLeft(current, short.endMs);
      continue;
    }
    if (short.endMs == sourceDurationMs) {
      current = _extendLastCutRight(current, short.startMs, sourceDurationMs);
      continue;
    }
    current = _mergeAcross(current, short.startMs, short.endMs);
  }
  return current;
}

List<FillerRippleCutInterval> _extendFirstCutLeft(
  List<FillerRippleCutInterval> cuts,
  int newStart,
) {
  if (cuts.isEmpty) return cuts;
  final first = cuts.first;
  final extended = FillerRippleCutInterval(
    startMs: newStart < first.startMs ? newStart : first.startMs,
    endMs: first.endMs,
    matchedLexeme: first.matchedLexeme,
    reason: first.reason,
    wordIndexes: first.wordIndexes,
  );
  return _mergeCuts([extended, ...cuts.skip(1)]);
}

List<FillerRippleCutInterval> _extendLastCutRight(
  List<FillerRippleCutInterval> cuts,
  int newEnd,
  int sourceDurationMs,
) {
  if (cuts.isEmpty) return cuts;
  final last = cuts.last;
  final end = newEnd > last.endMs
      ? (newEnd > sourceDurationMs ? sourceDurationMs : newEnd)
      : last.endMs;
  final extended = FillerRippleCutInterval(
    startMs: last.startMs,
    endMs: end,
    matchedLexeme: last.matchedLexeme,
    reason: last.reason,
    wordIndexes: last.wordIndexes,
  );
  return _mergeCuts([...cuts.take(cuts.length - 1), extended]);
}

List<FillerRippleCutInterval> _mergeAcross(
  List<FillerRippleCutInterval> cuts,
  int keepStart,
  int keepEnd,
) {
  FillerRippleCutInterval? left;
  FillerRippleCutInterval? right;
  final others = <FillerRippleCutInterval>[];
  for (final cut in cuts) {
    if (cut.endMs == keepStart) {
      left = cut;
    } else if (cut.startMs == keepEnd) {
      right = cut;
    } else {
      others.add(cut);
    }
  }
  if (left == null && right == null) return cuts;
  final start = left?.startMs ?? keepStart;
  final end = right?.endMs ?? keepEnd;
  final lexeme = [
    if (left != null) left.matchedLexeme,
    if (right != null) right.matchedLexeme,
  ].join('+');
  final indexes = <int>[
    ...?left?.wordIndexes,
    ...?right?.wordIndexes,
  ];
  return _mergeCuts([
    ...others,
    FillerRippleCutInterval(
      startMs: start,
      endMs: end,
      matchedLexeme: lexeme.isEmpty ? FillerCutReasons.fillerLexicon : lexeme,
      reason: FillerCutReasons.fillerLexicon,
      wordIndexes: indexes,
    ),
  ]);
}

List<FillerKeptSegment> _complement(
  List<FillerRippleCutInterval> cuts,
  int sourceDurationMs,
) {
  if (cuts.isEmpty) {
    return [FillerKeptSegment(startMs: 0, endMs: sourceDurationMs)];
  }
  final kept = <FillerKeptSegment>[];
  var cursor = 0;
  for (final cut in cuts) {
    if (cut.startMs > cursor) {
      kept.add(FillerKeptSegment(startMs: cursor, endMs: cut.startMs));
    }
    if (cut.endMs > cursor) cursor = cut.endMs;
  }
  if (cursor < sourceDurationMs) {
    kept.add(FillerKeptSegment(startMs: cursor, endMs: sourceDurationMs));
  }
  return kept;
}

bool _fullyCovered(
  FillerCutWordTimestamp word,
  List<FillerRippleCutInterval> cuts,
) {
  for (final cut in cuts) {
    if (word.startMs >= cut.startMs && word.endMs <= cut.endMs) {
      return true;
    }
  }
  return false;
}

FillerCutFfmpegCommand _compileFfmpegCommand(
  List<FillerKeptSegment> keptSegments,
  int sourceDurationMs,
  double fps,
) {
  const output = FillerCutFfmpegCommand.outputPlaceholder;
  if (keptSegments.length == 1 &&
      keptSegments.first.startMs == 0 &&
      keptSegments.first.endMs == sourceDurationMs) {
    return FillerCutFfmpegCommand(
      filterComplex: '',
      outputFilename: output,
      args: [
        '-hide_banner',
        '-loglevel',
        'error',
        '-y',
        '-i',
        FillerCutFfmpegCommand.inputPlaceholder,
        '-c',
        'copy',
        output,
      ],
    );
  }

  if (keptSegments.isEmpty) {
    // Degenerate all-cut plan: emit a 1-frame black / silent clip at
    // the configured frame rate so FFmpeg still has a well-formed
    // command. Duration is a single frame, not room-tone fill.
    final frameSec = formatSecondsFromMs(
      timestampMsAtFrame(1, fps) == 0 ? 33 : timestampMsAtFrame(1, fps),
    );
    return FillerCutFfmpegCommand(
      filterComplex:
          '[0:v]format=yuv420p[vout];[1:a]anull[aout]',
      outputFilename: output,
      args: [
        '-hide_banner',
        '-loglevel',
        'error',
        '-y',
        '-f',
        'lavfi',
        '-i',
        'color=c=black:s=320x240:r=30:d=$frameSec',
        '-f',
        'lavfi',
        '-i',
        'anullsrc=r=48000:cl=stereo:d=$frameSec',
        '-filter_complex',
        '[0:v]format=yuv420p[vout];[1:a]anull[aout]',
        '-map',
        '[vout]',
        '-map',
        '[aout]',
        '-c:v',
        'libx264',
        '-preset',
        'ultrafast',
        '-pix_fmt',
        'yuv420p',
        '-c:a',
        'aac',
        '-ar',
        '48000',
        '-ac',
        '2',
        '-shortest',
        output,
      ],
    );
  }

  final parts = <String>[];
  final concatPads = <String>[];
  for (var i = 0; i < keptSegments.length; i++) {
    final segment = keptSegments[i];
    final start = formatSecondsFromMs(segment.startMs);
    final end = formatSecondsFromMs(segment.endMs);
    parts.add(
      '[0:v]trim=start=$start:end=$end,setpts=PTS-STARTPTS[v$i]',
    );
    parts.add(
      '[0:a]atrim=start=$start:end=$end,asetpts=PTS-STARTPTS[a$i]',
    );
    concatPads.add('[v$i][a$i]');
  }
  parts.add(
    '${concatPads.join()}concat=n=${keptSegments.length}:v=1:a=1[vout][aout]',
  );
  final filterComplex = parts.join(';');
  return FillerCutFfmpegCommand(
    filterComplex: filterComplex,
    outputFilename: output,
    args: [
      '-hide_banner',
      '-loglevel',
      'error',
      '-y',
      '-i',
      FillerCutFfmpegCommand.inputPlaceholder,
      '-filter_complex',
      filterComplex,
      '-map',
      '[vout]',
      '-map',
      '[aout]',
      '-c:v',
      'libx264',
      '-preset',
      'ultrafast',
      '-pix_fmt',
      'yuv420p',
      '-c:a',
      'aac',
      '-ar',
      '48000',
      '-ac',
      '2',
      output,
    ],
  );
}
