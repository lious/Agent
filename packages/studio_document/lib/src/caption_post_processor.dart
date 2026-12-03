import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import '../bilingual_subtitles.dart';
import '../dynamic_captions.dart';

/// Stable codes for caption AI post-processing (8.04). Never invents timestamps.
abstract final class CaptionPostProcessCodes {
  static const policyInvalid = 'CAPTION_LINE_BREAK_POLICY_INVALID';
  static const glossaryInvalid = 'GLOSSARY_RULE_INVALID';
  static const whisperFailed = 'WHISPER_INGEST_FAILED';
  static const whisperEmpty = 'WHISPER_INGEST_EMPTY';
  static const whisperInvalid = 'WHISPER_INGEST_INVALID';
  static const cpsExceeded = 'CAPTION_CPS_EXCEEDED';
  static const lineWidthExceeded = 'CAPTION_LINE_WIDTH_EXCEEDED';
  static const emptyInput = 'CAPTION_POST_PROCESS_EMPTY';
  static const protectedSkip = 'CAPTION_PROTECTED_SKIP';
}

/// Immutable line-break, reading-speed, and pause policy.
final class CaptionLineBreakPolicy {
  const CaptionLineBreakPolicy({
    this.maxCps = 17,
    this.maxLineWidth = 32,
    this.maxLines = 2,
    this.pauseThresholdMs = 400,
    this.cjkWidth = 2,
    this.latinWidth = 1,
    this.spaceWidth = 1,
  });

  /// Maximum reading speed in equivalent-width units per second.
  final double maxCps;

  /// Maximum equivalent width of a single laid-out line.
  final double maxLineWidth;

  /// Maximum number of lines packed into one output cue (dual-line = 2).
  final int maxLines;

  /// Gap between successive words that forces a sentence cut.
  final int pauseThresholdMs;

  /// Equivalent width of a CJK / fullwidth typographic cell.
  final double cjkWidth;

  /// Equivalent width of a Latin / ASCII / halfwidth cell.
  final double latinWidth;

  /// Equivalent width of U+0020. Ideographic space uses [cjkWidth].
  final double spaceWidth;

  static const strongPunctuation = '。！？.!?';
  static const weakPunctuation = '，、；：,;:';

  void validate() {
    if (!_positive(maxCps) ||
        !_positive(maxLineWidth) ||
        maxLines < 1 ||
        pauseThresholdMs < 0 ||
        !_positive(cjkWidth) ||
        !_positive(latinWidth) ||
        !_positive(spaceWidth)) {
      throw const StudioException(CaptionPostProcessCodes.policyInvalid);
    }
  }

  static bool _positive(double value) => value.isFinite && value > 0;
}

/// A glossary replacement rule. [from] may be a word or a multi-word phrase.
final class GlossaryRule {
  GlossaryRule({
    required this.from,
    required this.to,
    this.caseSensitive = false,
    this.wholeWord = true,
  }) {
    if (from.isEmpty || from.contains('\u0000') || to.contains('\u0000')) {
      throw const StudioException(CaptionPostProcessCodes.glossaryInvalid);
    }
  }

  final String from, to;
  final bool caseSensitive, wholeWord;
}

/// One recorded glossary substitution, with original timing preserved.
final class GlossaryReplacement {
  const GlossaryReplacement({
    required this.rule,
    required this.startWordIndex,
    required this.endWordIndex,
    required this.originalText,
    required this.replacementText,
    required this.startMs,
    required this.endMs,
  });

  final GlossaryRule rule;
  final int startWordIndex, endWordIndex, startMs, endMs;
  final String originalText, replacementText;
}

final class GlossaryApplyResult {
  GlossaryApplyResult({
    required List<TimedWord> words,
    required List<GlossaryReplacement> replacements,
  }) : words = List.unmodifiable(words),
       replacements = List.unmodifiable(replacements);

  final List<TimedWord> words;
  final List<GlossaryReplacement> replacements;
}

enum WhisperIngestStatus { ok, empty, failed }

/// A 7.01 / Whisper segment retained after ingest (informational).
final class WhisperSegment {
  const WhisperSegment({
    required this.index,
    required this.startMs,
    required this.endMs,
    required this.text,
    required this.words,
  });

  final int index, startMs, endMs;
  final String text;
  final List<TimedWord> words;
}

/// Normalized 7.01 Whisper ingest: word-level tokens plus optional segments.
final class WhisperIngestResult {
  WhisperIngestResult({
    required this.status,
    required List<TimedWord> words,
    List<WhisperSegment> segments = const [],
    this.language = 'und',
    this.model,
    this.backend,
    this.durationMs = 0,
    this.elapsedMs = 0,
    this.errorCode,
    this.errorMessage,
    this.caption,
  }) : words = List.unmodifiable(words),
       segments = List.unmodifiable(segments);

  final WhisperIngestStatus status;
  final List<TimedWord> words;
  final List<WhisperSegment> segments;
  final String language;
  final String? model, backend, errorCode, errorMessage;
  final int durationMs, elapsedMs;
  final WordTimedCaption? caption;

  bool get isOk => status == WhisperIngestStatus.ok && words.isNotEmpty;
}

enum CaptionPostProcessWarningCode {
  cpsExceeded,
  lineWidthExceeded,
  emptyInput,
}

final class CaptionPostProcessWarning {
  const CaptionPostProcessWarning({
    required this.code,
    required this.message,
    this.cueId,
    this.cueIndex,
    this.startMs,
    this.endMs,
    this.cps,
    this.maxCps,
    this.width,
    this.maxWidth,
  });

  final CaptionPostProcessWarningCode code;
  final String message;
  final String? cueId;
  final int? cueIndex, startMs, endMs;
  final double? cps, maxCps, width, maxWidth;

  String get stableCode => switch (code) {
    CaptionPostProcessWarningCode.cpsExceeded =>
      CaptionPostProcessCodes.cpsExceeded,
    CaptionPostProcessWarningCode.lineWidthExceeded =>
      CaptionPostProcessCodes.lineWidthExceeded,
    CaptionPostProcessWarningCode.emptyInput =>
      CaptionPostProcessCodes.emptyInput,
  };
}

/// One typographic line produced by dual-line balanced wrapping.
final class CaptionLayoutLine {
  CaptionLayoutLine({
    required this.text,
    required this.width,
    required List<TimedWord> words,
    required this.startMs,
    required this.endMs,
  }) : words = List.unmodifiable(words);

  final String text;
  final double width;
  final List<TimedWord> words;
  final int startMs, endMs;
}

/// One output cue (at most [CaptionLineBreakPolicy.maxLines] lines).
final class LaidOutCaption {
  LaidOutCaption({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.text,
    required this.language,
    required List<CaptionLayoutLine> lines,
    required List<TimedWord> words,
    required this.cps,
    required this.cpsExceeded,
    required this.caption,
  }) : lines = List.unmodifiable(lines),
       words = List.unmodifiable(words);

  final String id, text, language;
  final int startMs, endMs;
  final List<CaptionLayoutLine> lines;
  final List<TimedWord> words;
  final double cps;
  final bool cpsExceeded;
  final WordTimedCaption caption;
}

/// A hand-edited / locked cue that was skipped rather than rewritten.
final class ProtectedCaptionSkip {
  const ProtectedCaptionSkip({
    required this.id,
    required this.index,
    required this.reason,
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  final String id, reason, text;
  final int index, startMs, endMs;
}

enum BilingualAlignmentIssueKind {
  overlapMismatch,
  startOffset,
  endOffset,
  unpairedPrimary,
  unpairedSecondary,
  intraTrackOverlap,
  coverageGap,
}

final class BilingualAlignmentIssue {
  const BilingualAlignmentIssue({
    required this.kind,
    required this.message,
    this.primaryId,
    this.secondaryId,
    this.primaryIndex,
    this.secondaryIndex,
    this.startOffsetMs,
    this.endOffsetMs,
    this.overlapMs,
  });

  final BilingualAlignmentIssueKind kind;
  final String message;
  final String? primaryId, secondaryId;
  final int? primaryIndex,
      secondaryIndex,
      startOffsetMs,
      endOffsetMs,
      overlapMs;
}

enum BilingualAlignmentSuggestionKind {
  snapSecondaryToPrimary,
  snapPrimaryToSecondary,
  mergeSecondariesToPrimaryWindow,
  splitPrimaryToMatchSecondaries,
  attachNearest,
}

final class BilingualAlignmentSuggestion {
  const BilingualAlignmentSuggestion({
    required this.kind,
    required this.message,
    this.primaryId,
    this.secondaryIds = const [],
    this.suggestedStartMs,
    this.suggestedEndMs,
    this.applied = false,
  });

  final BilingualAlignmentSuggestionKind kind;
  final String message;
  final String? primaryId;
  final List<String> secondaryIds;
  final int? suggestedStartMs, suggestedEndMs;

  /// Suggestions are never auto-applied to protected cues; always false then.
  final bool applied;
}

enum BilingualPairingKind { oneToOne, oneToMany, manyToOne, unpaired }

final class BilingualCuePairing {
  BilingualCuePairing({
    required this.kind,
    this.primary,
    List<CaptionAlignmentCue> secondaries = const [],
    this.overlapMs = 0,
    this.startOffsetMs = 0,
    this.endOffsetMs = 0,
  }) : secondaries = List.unmodifiable(secondaries);

  final BilingualPairingKind kind;
  final CaptionAlignmentCue? primary;
  final List<CaptionAlignmentCue> secondaries;
  final int overlapMs, startOffsetMs, endOffsetMs;
}

/// Immutable bilingual overlap / offset diagnosis plus deterministic suggestions.
final class BilingualAlignmentResult {
  BilingualAlignmentResult({
    required List<BilingualCuePairing> pairings,
    required List<BilingualAlignmentIssue> issues,
    required List<BilingualAlignmentSuggestion> suggestions,
    required List<ProtectedCaptionSkip> protectedSkipped,
  }) : pairings = List.unmodifiable(pairings),
       issues = List.unmodifiable(issues),
       suggestions = List.unmodifiable(suggestions),
       protectedSkipped = List.unmodifiable(protectedSkipped);

  final List<BilingualCuePairing> pairings;
  final List<BilingualAlignmentIssue> issues;
  final List<BilingualAlignmentSuggestion> suggestions;
  final List<ProtectedCaptionSkip> protectedSkipped;

  bool get hasIssues => issues.isNotEmpty;
}

/// A bilingual (or monolingual) cue accepted by alignment / protection checks.
final class CaptionAlignmentCue {
  CaptionAlignmentCue({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.index = 0,
    this.language = 'und',
    this.protected = false,
    this.manuallyEdited = false,
    this.editedByUser = false,
    this.handEdited = false,
    this.locked = false,
    Set<String> manualFields = const {},
    this.words,
  }) : manualFields = Set.unmodifiable(manualFields);

  factory CaptionAlignmentCue.fromCaption(
    WordTimedCaption caption, {
    int index = 0,
    bool protected = false,
    bool manuallyEdited = false,
    bool editedByUser = false,
    bool handEdited = false,
    bool locked = false,
    Set<String> manualFields = const {},
  }) => CaptionAlignmentCue(
    id: caption.id,
    startMs: caption.startMs,
    endMs: caption.endMs,
    text: caption.text,
    index: index,
    language: caption.language,
    protected: protected,
    manuallyEdited: manuallyEdited,
    editedByUser: editedByUser,
    handEdited: handEdited,
    locked: locked,
    manualFields: manualFields,
    words: caption.words,
  );

  /// Reads I-010 caption maps (`manualFields`, boolean flags) without rewrite.
  factory CaptionAlignmentCue.fromDocumentMap(
    Map<Object?, Object?> raw, {
    int index = 0,
  }) {
    final map = <String, Object?>{
      for (final e in raw.entries) e.key.toString(): e.value,
    };
    final id = (map['id'] as String?) ?? 'cue-$index';
    final text = (map['text'] as String?) ?? '';
    final language = (map['language'] as String?) ?? 'und';
    final range = map['timelineRange'];
    var startMs = 0;
    var endMs = 0;
    if (range is Map) {
      startMs = CaptionPostProcessor.rangeStartMs(range);
      endMs = startMs + CaptionPostProcessor.rangeDurationMs(range);
    } else {
      startMs = CaptionPostProcessor.asInt(map['startMs']) ?? 0;
      endMs = CaptionPostProcessor.asInt(map['endMs']) ?? startMs;
    }
    final fields = <String>{};
    final rawFields = map['manualFields'];
    if (rawFields is Iterable) {
      for (final item in rawFields) {
        fields.add(item.toString());
      }
    }
    return CaptionAlignmentCue(
      id: id,
      startMs: startMs,
      endMs: endMs <= startMs ? startMs + 1 : endMs,
      text: text,
      index: index,
      language: language,
      protected: map['protected'] == true,
      manuallyEdited: map['manuallyEdited'] == true,
      editedByUser: map['editedByUser'] == true,
      handEdited: map['handEdited'] == true,
      locked: map['locked'] == true,
      manualFields: fields,
    );
  }

  final String id, text, language;
  final int startMs, endMs, index;
  final bool protected, manuallyEdited, editedByUser, handEdited, locked;
  final Set<String> manualFields;
  final List<TimedWord>? words;

  /// Official I-010 / I-046 semantics: hand-edited text or timing is frozen.
  bool get isProtected {
    if (protected || manuallyEdited || editedByUser || handEdited || locked) {
      return true;
    }
    return manualFields.contains('text') || manualFields.contains('timing');
  }

  String get protectionReason {
    if (manualFields.contains('text')) return 'manualFields contains text';
    if (manualFields.contains('timing')) return 'manualFields contains timing';
    if (manuallyEdited) return 'manuallyEdited';
    if (editedByUser) return 'editedByUser';
    if (handEdited) return 'handEdited';
    if (locked) return 'locked';
    if (protected) return 'protected';
    return '';
  }
}

/// Input cue for [CaptionPostProcessor.processCues].
final class CaptionPostProcessInput {
  CaptionPostProcessInput({
    required this.caption,
    this.protected = false,
    this.manuallyEdited = false,
    this.editedByUser = false,
    this.handEdited = false,
    this.locked = false,
    Set<String> manualFields = const {},
  }) : manualFields = Set.unmodifiable(manualFields);

  final WordTimedCaption caption;
  final bool protected, manuallyEdited, editedByUser, handEdited, locked;
  final Set<String> manualFields;

  CaptionAlignmentCue get asAlignment => CaptionAlignmentCue.fromCaption(
    caption,
    protected: protected,
    manuallyEdited: manuallyEdited,
    editedByUser: editedByUser,
    handEdited: handEdited,
    locked: locked,
    manualFields: manualFields,
  );
}

final class CaptionPostProcessResult {
  CaptionPostProcessResult({
    required List<LaidOutCaption> cues,
    required List<WordTimedCaption> captions,
    required List<TimedWord> words,
    required List<GlossaryReplacement> glossaryReplacements,
    required List<CaptionPostProcessWarning> warnings,
    required List<ProtectedCaptionSkip> protectedSkipped,
    this.ingest,
  }) : cues = List.unmodifiable(cues),
       captions = List.unmodifiable(captions),
       words = List.unmodifiable(words),
       glossaryReplacements = List.unmodifiable(glossaryReplacements),
       warnings = List.unmodifiable(warnings),
       protectedSkipped = List.unmodifiable(protectedSkipped);

  final List<LaidOutCaption> cues;
  final List<WordTimedCaption> captions;
  final List<TimedWord> words;
  final List<GlossaryReplacement> glossaryReplacements;
  final List<CaptionPostProcessWarning> warnings;
  final List<ProtectedCaptionSkip> protectedSkipped;
  final WhisperIngestResult? ingest;

  CaptionPostProcessResult withIngest(WhisperIngestResult? ingest) {
    if (ingest == null) return this;
    return CaptionPostProcessResult(
      cues: cues,
      captions: captions,
      words: words,
      glossaryReplacements: glossaryReplacements,
      warnings: warnings,
      protectedSkipped: protectedSkipped,
      ingest: ingest,
    );
  }
}

/// Word-level caption post-processor: ingest, glossary, line-break, bilingual
/// alignment. Pure Dart, zero `dart:io`, does not rewrite protected cues.
final class CaptionPostProcessor {
  const CaptionPostProcessor({
    this.policy = const CaptionLineBreakPolicy(),
    this.glossary = const [],
    this.offsetToleranceMs = 200,
  });

  final CaptionLineBreakPolicy policy;
  final List<GlossaryRule> glossary;

  /// Maximum start/end offset still considered a near-miss bilingual pair.
  final int offsetToleranceMs;

  /// Equivalent typographic width. CJK / fullwidth cells use [policy.cjkWidth],
  /// Latin / ASCII / halfwidth cells use [policy.latinWidth], U+0020 uses
  /// [policy.spaceWidth], and ideographic space uses [policy.cjkWidth].
  static double equivalentWidth(
    String text, [
    CaptionLineBreakPolicy policy = const CaptionLineBreakPolicy(),
  ]) {
    policy.validate();
    var width = 0.0;
    for (final rune in text.runes) {
      width += _runeWidth(rune, policy);
    }
    return width;
  }

  /// Consume 7.01 Whisper JSON (`words:[{text,startMs,endMs,confidence}]`),
  /// faster-whisper / whisper.cpp `segments[].words` (seconds), a word list,
  /// or existing [TimedWord] / [WordTimedCaption] values. Never fabricates
  /// tokens when the payload is empty or `ok != true`.
  WhisperIngestResult ingestWhisper(
    Object source, {
    String captionId = 'asr-primary',
    String languageFallback = 'und',
  }) {
    policy.validate();
    if (source is WordTimedCaption) {
      return _ingestFromCaption(source);
    }
    if (source is TimedWord) {
      return _ingestFromWords(
        [source],
        language: languageFallback,
        captionId: captionId,
      );
    }
    if (source is List<TimedWord>) {
      return _ingestFromWords(
        source,
        language: languageFallback,
        captionId: captionId,
      );
    }
    if (source is List<WordTimedCaption>) {
      final words = [for (final c in source) ...c.words];
      final language = source.isEmpty
          ? languageFallback
          : source.first.language;
      return _ingestFromWords(words, language: language, captionId: captionId);
    }
    Object decoded = source;
    if (source is String) {
      final trimmed = source.trim();
      if (trimmed.isEmpty) {
        return WhisperIngestResult(
          status: WhisperIngestStatus.empty,
          words: const [],
          errorCode: CaptionPostProcessCodes.whisperEmpty,
          errorMessage: 'Whisper payload is empty',
        );
      }
      try {
        decoded = jsonDecode(trimmed) as Object;
      } on FormatException catch (e) {
        return WhisperIngestResult(
          status: WhisperIngestStatus.failed,
          words: const [],
          errorCode: CaptionPostProcessCodes.whisperInvalid,
          errorMessage: 'invalid Whisper JSON: $e',
        );
      }
    }
    if (decoded is List) {
      return _ingestWordList(
        decoded,
        language: languageFallback,
        captionId: captionId,
      );
    }
    if (decoded is! Map) {
      return WhisperIngestResult(
        status: WhisperIngestStatus.failed,
        words: const [],
        errorCode: CaptionPostProcessCodes.whisperInvalid,
        errorMessage: 'Whisper payload is not an object or list',
      );
    }
    final json = _stringKeyMap(decoded);
    if (json.containsKey('ok') && json['ok'] != true) {
      final err = json['error'];
      final errMap = err is Map
          ? _stringKeyMap(err)
          : const <String, Object?>{};
      return WhisperIngestResult(
        status: WhisperIngestStatus.failed,
        words: const [],
        language: (json['language'] as String?) ?? languageFallback,
        model: json['model'] as String?,
        backend: json['backend'] as String?,
        errorCode:
            (errMap['code'] as String?) ??
            CaptionPostProcessCodes.whisperFailed,
        errorMessage:
            (errMap['message'] as String?) ?? 'Whisper result is not ok',
      );
    }
    final language = (json['language'] as String?)?.trim();
    final model = json['model'] as String?;
    final backend = json['backend'] as String?;
    final durationMs = asInt(json['durationMs']) ?? 0;
    final elapsedMs = asInt(json['elapsedMs']) ?? 0;
    final segments = <WhisperSegment>[];
    final words = <TimedWord>[];
    final rawSegments = json['segments'];
    if (rawSegments is List) {
      for (var i = 0; i < rawSegments.length; i++) {
        final item = rawSegments[i];
        if (item is! Map) continue;
        final seg = _ingestSegment(_stringKeyMap(item), i);
        if (seg == null) continue;
        segments.add(seg);
        words.addAll(seg.words);
      }
    }
    final rawWords = json['words'];
    if (words.isEmpty && rawWords is List) {
      words.addAll(_parseWordList(rawWords, assumeSeconds: false));
    }
    if (words.isEmpty) {
      return WhisperIngestResult(
        status: WhisperIngestStatus.empty,
        words: const [],
        segments: segments,
        language: (language == null || language.isEmpty)
            ? languageFallback
            : language,
        model: model,
        backend: backend,
        durationMs: durationMs,
        elapsedMs: elapsedMs,
        errorCode: CaptionPostProcessCodes.whisperEmpty,
        errorMessage: 'Whisper returned no word tokens',
      );
    }
    return _ingestFromWords(
      words,
      language: (language == null || language.isEmpty)
          ? languageFallback
          : language,
      captionId: captionId,
      model: model,
      backend: backend,
      durationMs: durationMs,
      elapsedMs: elapsedMs,
      segments: segments,
    );
  }

  CaptionPostProcessResult processWhisper(
    Object source, {
    String captionId = 'asr-primary',
    String languageFallback = 'und',
  }) {
    final ingest = ingestWhisper(
      source,
      captionId: captionId,
      languageFallback: languageFallback,
    );
    if (!ingest.isOk) {
      return CaptionPostProcessResult(
        cues: const [],
        captions: const [],
        words: const [],
        glossaryReplacements: const [],
        warnings: [
          CaptionPostProcessWarning(
            code: CaptionPostProcessWarningCode.emptyInput,
            message: ingest.errorMessage ?? 'Whisper ingest produced no words',
          ),
        ],
        protectedSkipped: const [],
        ingest: ingest,
      );
    }
    return processWords(
      ingest.words,
      captionId: captionId,
      language: ingest.language,
      ingest: ingest,
    );
  }

  CaptionPostProcessResult processCaption(
    WordTimedCaption caption, {
    bool protected = false,
    bool manuallyEdited = false,
    bool editedByUser = false,
    bool handEdited = false,
    bool locked = false,
    Set<String> manualFields = const {},
  }) => processCues([
    CaptionPostProcessInput(
      caption: caption,
      protected: protected,
      manuallyEdited: manuallyEdited,
      editedByUser: editedByUser,
      handEdited: handEdited,
      locked: locked,
      manualFields: manualFields,
    ),
  ]);

  CaptionPostProcessResult processWords(
    List<TimedWord> words, {
    String captionId = 'asr-primary',
    String language = 'und',
    bool protected = false,
    bool manuallyEdited = false,
    bool editedByUser = false,
    bool handEdited = false,
    bool locked = false,
    Set<String> manualFields = const {},
    WhisperIngestResult? ingest,
  }) {
    if (words.isEmpty) {
      return CaptionPostProcessResult(
        cues: const [],
        captions: const [],
        words: const [],
        glossaryReplacements: const [],
        warnings: const [
          CaptionPostProcessWarning(
            code: CaptionPostProcessWarningCode.emptyInput,
            message: 'No word-level tokens to post-process',
          ),
        ],
        protectedSkipped: const [],
        ingest: ingest,
      );
    }
    final start = words.first.startMs;
    var end = words.last.endMs;
    if (end <= start) end = start + 1;
    return processCaption(
      WordTimedCaption(
        id: captionId,
        startMs: start,
        endMs: end,
        language: language,
        words: words,
      ),
      protected: protected,
      manuallyEdited: manuallyEdited,
      editedByUser: editedByUser,
      handEdited: handEdited,
      locked: locked,
      manualFields: manualFields,
    ).withIngest(ingest);
  }

  CaptionPostProcessResult processCues(List<CaptionPostProcessInput> cues) {
    policy.validate();
    if (cues.isEmpty) {
      return CaptionPostProcessResult(
        cues: const [],
        captions: const [],
        words: const [],
        glossaryReplacements: const [],
        warnings: const [
          CaptionPostProcessWarning(
            code: CaptionPostProcessWarningCode.emptyInput,
            message: 'No cues to post-process',
          ),
        ],
        protectedSkipped: const [],
      );
    }
    final laid = <LaidOutCaption>[];
    final captions = <WordTimedCaption>[];
    final wordsOut = <TimedWord>[];
    final replacements = <GlossaryReplacement>[];
    final warnings = <CaptionPostProcessWarning>[];
    final skipped = <ProtectedCaptionSkip>[];
    for (var i = 0; i < cues.length; i++) {
      final input = cues[i];
      final gate = input.asAlignment;
      if (gate.isProtected) {
        skipped.add(
          ProtectedCaptionSkip(
            id: input.caption.id,
            index: i,
            reason: gate.protectionReason,
            startMs: input.caption.startMs,
            endMs: input.caption.endMs,
            text: input.caption.text,
          ),
        );
        laid.add(_passthrough(input.caption));
        captions.add(input.caption);
        wordsOut.addAll(input.caption.words);
        continue;
      }
      final glossaryResult = applyGlossary(input.caption.words);
      replacements.addAll(glossaryResult.replacements);
      final built = _layoutCaption(
        idPrefix: input.caption.id,
        language: input.caption.language,
        words: glossaryResult.words,
        cueIndexOffset: laid.length,
      );
      laid.addAll(built.cues);
      captions.addAll(built.captions);
      wordsOut.addAll(glossaryResult.words);
      warnings.addAll(built.warnings);
    }
    return CaptionPostProcessResult(
      cues: laid,
      captions: captions,
      words: wordsOut,
      glossaryReplacements: replacements,
      warnings: warnings,
      protectedSkipped: skipped,
    );
  }

  /// Apply glossary rules in order. Replacements keep original start/end
  /// (a multi-word match uses the first start and the last end).
  GlossaryApplyResult applyGlossary(List<TimedWord> words) {
    policy.validate();
    if (words.isEmpty || glossary.isEmpty) {
      return GlossaryApplyResult(words: words, replacements: const []);
    }
    final out = <TimedWord>[];
    final hits = <GlossaryReplacement>[];
    var i = 0;
    while (i < words.length) {
      final match = _matchGlossary(words, i);
      if (match == null) {
        out.add(
          TimedWord(
            text: words[i].text,
            startMs: words[i].startMs,
            endMs: words[i].endMs,
            index: out.length,
          ),
        );
        i += 1;
        continue;
      }
      hits.add(match.replacement);
      out.add(
        TimedWord(
          text: match.emittedText,
          startMs: match.replacement.startMs,
          endMs: match.replacement.endMs,
          index: out.length,
        ),
      );
      i = match.replacement.endWordIndex + 1;
    }
    return GlossaryApplyResult(words: out, replacements: hits);
  }

  BilingualAlignmentResult alignBilingual({
    required List<CaptionAlignmentCue> primary,
    required List<CaptionAlignmentCue> secondary,
    int? offsetToleranceMs,
  }) {
    policy.validate();
    final tol = offsetToleranceMs ?? this.offsetToleranceMs;
    if (tol < 0) {
      throw const StudioException(CaptionPostProcessCodes.policyInvalid);
    }
    final prim = _sortedCues(primary);
    final sec = _sortedCues(secondary);
    final issues = <BilingualAlignmentIssue>[];
    final suggestions = <BilingualAlignmentSuggestion>[];
    final skipped = <ProtectedCaptionSkip>[];
    final pairings = <BilingualCuePairing>[];
    final usedSecondary = <int>{};
    final usedPrimary = <int>{};

    _reportIntraOverlaps(prim, issues, isPrimary: true);
    _reportIntraOverlaps(sec, issues, isPrimary: false);

    for (var i = 0; i < prim.length; i++) {
      if (usedPrimary.contains(i)) continue;
      final pCue = prim[i];
      final overlapping = <int>[];
      for (var j = 0; j < sec.length; j++) {
        if (usedSecondary.contains(j)) continue;
        if (_overlapMs(pCue.startMs, pCue.endMs, sec[j].startMs, sec[j].endMs) >
            0) {
          overlapping.add(j);
        }
      }
      if (overlapping.isEmpty) {
        final nearest = _nearestSecondary(pCue, sec, usedSecondary, tol);
        if (nearest != null) {
          usedPrimary.add(i);
          usedSecondary.add(nearest);
          final s = sec[nearest];
          final startOff = s.startMs - pCue.startMs;
          final endOff = s.endMs - pCue.endMs;
          pairings.add(
            BilingualCuePairing(
              kind: BilingualPairingKind.oneToOne,
              primary: pCue,
              secondaries: [s],
              startOffsetMs: startOff,
              endOffsetMs: endOff,
            ),
          );
          issues.add(
            BilingualAlignmentIssue(
              kind: BilingualAlignmentIssueKind.coverageGap,
              message:
                  'Primary ${pCue.id} and secondary ${s.id} do not overlap; '
                  'nearest start offset is $startOff ms',
              primaryId: pCue.id,
              secondaryId: s.id,
              primaryIndex: pCue.index,
              secondaryIndex: s.index,
              startOffsetMs: startOff,
              endOffsetMs: endOff,
            ),
          );
          _addSnapSuggestion(suggestions, skipped, pCue, [s]);
          continue;
        }
        usedPrimary.add(i);
        pairings.add(
          BilingualCuePairing(
            kind: BilingualPairingKind.unpaired,
            primary: pCue,
          ),
        );
        issues.add(
          BilingualAlignmentIssue(
            kind: BilingualAlignmentIssueKind.unpairedPrimary,
            message:
                'Primary cue ${pCue.id} has no overlapping or near secondary',
            primaryId: pCue.id,
            primaryIndex: pCue.index,
          ),
        );
        continue;
      }

      final sharedPrimaries = <int>{i};
      for (final j in overlapping) {
        for (var k = 0; k < prim.length; k++) {
          if (k == i || usedPrimary.contains(k)) continue;
          if (_overlapMs(
                prim[k].startMs,
                prim[k].endMs,
                sec[j].startMs,
                sec[j].endMs,
              ) >
              0) {
            sharedPrimaries.add(k);
          }
        }
      }
      final secs = [for (final j in overlapping) sec[j]];
      if (sharedPrimaries.length > 1 && overlapping.length == 1) {
        final primaries = [
          for (final k in sharedPrimaries.toList()..sort()) prim[k],
        ];
        for (final k in sharedPrimaries) {
          usedPrimary.add(k);
        }
        usedSecondary.add(overlapping.first);
        for (final item in primaries) {
          pairings.add(
            BilingualCuePairing(
              kind: BilingualPairingKind.manyToOne,
              primary: item,
              secondaries: secs,
              overlapMs: _overlapMs(
                item.startMs,
                item.endMs,
                secs.first.startMs,
                secs.first.endMs,
              ),
            ),
          );
        }
        issues.add(
          BilingualAlignmentIssue(
            kind: BilingualAlignmentIssueKind.overlapMismatch,
            message:
                'N:1 pairing: ${primaries.map((c) => c.id).join(', ')} '
                'overlap secondary ${secs.first.id}',
            primaryId: pCue.id,
            secondaryId: secs.first.id,
            overlapMs: _overlapMs(
              pCue.startMs,
              pCue.endMs,
              secs.first.startMs,
              secs.first.endMs,
            ),
          ),
        );
        _addSplitOrSnap(suggestions, skipped, primaries, secs);
        continue;
      }

      usedPrimary.add(i);
      usedSecondary.addAll(overlapping);
      if (overlapping.length == 1) {
        final s = secs.first;
        final startOff = s.startMs - pCue.startMs;
        final endOff = s.endMs - pCue.endMs;
        final overlap = _overlapMs(
          pCue.startMs,
          pCue.endMs,
          s.startMs,
          s.endMs,
        );
        pairings.add(
          BilingualCuePairing(
            kind: BilingualPairingKind.oneToOne,
            primary: pCue,
            secondaries: secs,
            overlapMs: overlap,
            startOffsetMs: startOff,
            endOffsetMs: endOff,
          ),
        );
        if (startOff != 0) {
          issues.add(
            BilingualAlignmentIssue(
              kind: BilingualAlignmentIssueKind.startOffset,
              message:
                  'Primary ${pCue.id} and secondary ${s.id} start offset is '
                  '$startOff ms',
              primaryId: pCue.id,
              secondaryId: s.id,
              primaryIndex: pCue.index,
              secondaryIndex: s.index,
              startOffsetMs: startOff,
              overlapMs: overlap,
            ),
          );
        }
        if (endOff != 0) {
          issues.add(
            BilingualAlignmentIssue(
              kind: BilingualAlignmentIssueKind.endOffset,
              message:
                  'Primary ${pCue.id} and secondary ${s.id} end offset is '
                  '$endOff ms',
              primaryId: pCue.id,
              secondaryId: s.id,
              primaryIndex: pCue.index,
              secondaryIndex: s.index,
              endOffsetMs: endOff,
              overlapMs: overlap,
            ),
          );
        }
        if (startOff != 0 || endOff != 0) {
          _addSnapSuggestion(suggestions, skipped, pCue, secs);
        }
      } else {
        pairings.add(
          BilingualCuePairing(
            kind: BilingualPairingKind.oneToMany,
            primary: pCue,
            secondaries: secs,
            overlapMs: [
              for (final s in secs)
                _overlapMs(pCue.startMs, pCue.endMs, s.startMs, s.endMs),
            ].fold(0, math.max),
          ),
        );
        issues.add(
          BilingualAlignmentIssue(
            kind: BilingualAlignmentIssueKind.overlapMismatch,
            message:
                '1:N pairing: primary ${pCue.id} overlaps '
                '${secs.map((c) => c.id).join(', ')}',
            primaryId: pCue.id,
            primaryIndex: pCue.index,
            secondaryId: secs.first.id,
          ),
        );
        _addMergeSuggestion(suggestions, skipped, pCue, secs);
      }
    }

    for (var j = 0; j < sec.length; j++) {
      if (usedSecondary.contains(j)) continue;
      final s = sec[j];
      pairings.add(
        BilingualCuePairing(
          kind: BilingualPairingKind.unpaired,
          secondaries: [s],
        ),
      );
      issues.add(
        BilingualAlignmentIssue(
          kind: BilingualAlignmentIssueKind.unpairedSecondary,
          message: 'Secondary cue ${s.id} has no overlapping or near primary',
          secondaryId: s.id,
          secondaryIndex: s.index,
        ),
      );
    }

    for (final cue in [...prim, ...sec]) {
      if (cue.isProtected) {
        skipped.add(
          ProtectedCaptionSkip(
            id: cue.id,
            index: cue.index,
            reason: cue.protectionReason,
            startMs: cue.startMs,
            endMs: cue.endMs,
            text: cue.text,
          ),
        );
      }
    }

    return BilingualAlignmentResult(
      pairings: pairings,
      issues: issues,
      suggestions: suggestions,
      protectedSkipped: _uniqueSkips(skipped),
    );
  }

  BilingualAlignmentResult alignTracks({
    required List<WordTimedCaption> primary,
    required List<WordTimedCaption> secondary,
    Set<String> protectedIds = const {},
    Map<String, Set<String>> manualFieldsById = const {},
    int? offsetToleranceMs,
  }) {
    CaptionAlignmentCue toCue(WordTimedCaption c, int i) =>
        CaptionAlignmentCue.fromCaption(
          c,
          index: i,
          protected: protectedIds.contains(c.id),
          manualFields: manualFieldsById[c.id] ?? const {},
        );
    return alignBilingual(
      primary: [for (var i = 0; i < primary.length; i++) toCue(primary[i], i)],
      secondary: [
        for (var i = 0; i < secondary.length; i++) toCue(secondary[i], i),
      ],
      offsetToleranceMs: offsetToleranceMs,
    );
  }

  BilingualAlignmentResult alignBilingualTrack(
    BilingualSubtitleTrack track, {
    Set<String> protectedIds = const {},
    Map<String, Set<String>> manualFieldsById = const {},
    int? offsetToleranceMs,
  }) {
    final primary = <CaptionAlignmentCue>[];
    final secondary = <CaptionAlignmentCue>[];
    for (var i = 0; i < track.cues.length; i++) {
      final cue = track.cues[i];
      final fields = manualFieldsById[cue.id] ?? const <String>{};
      final isProt = protectedIds.contains(cue.id);
      primary.add(
        CaptionAlignmentCue(
          id: '${cue.id}-primary',
          startMs: cue.startMs,
          endMs: cue.endMs,
          text: cue.primaryText,
          index: i,
          language: cue.primaryLanguage,
          protected: isProt,
          manualFields: fields,
          words: cue.primaryWords?.words,
        ),
      );
      secondary.add(
        CaptionAlignmentCue(
          id: '${cue.id}-secondary',
          startMs: cue.startMs,
          endMs: cue.endMs,
          text: cue.secondaryText,
          index: i,
          language: cue.secondaryLanguage,
          protected: isProt,
          manualFields: fields,
          words: cue.secondaryWords?.words,
        ),
      );
    }
    return alignBilingual(
      primary: primary,
      secondary: secondary,
      offsetToleranceMs: offsetToleranceMs,
    );
  }

  WhisperIngestResult _ingestFromCaption(WordTimedCaption caption) =>
      WhisperIngestResult(
        status: caption.words.isEmpty
            ? WhisperIngestStatus.empty
            : WhisperIngestStatus.ok,
        words: caption.words,
        language: caption.language,
        caption: caption,
        errorCode: caption.words.isEmpty
            ? CaptionPostProcessCodes.whisperEmpty
            : null,
        errorMessage: caption.words.isEmpty
            ? 'Caption has no word-level tokens'
            : null,
      );

  WhisperIngestResult _ingestFromWords(
    List<TimedWord> words, {
    required String language,
    required String captionId,
    String? model,
    String? backend,
    int durationMs = 0,
    int elapsedMs = 0,
    List<WhisperSegment> segments = const [],
  }) {
    if (words.isEmpty) {
      return WhisperIngestResult(
        status: WhisperIngestStatus.empty,
        words: const [],
        segments: segments,
        language: language,
        model: model,
        backend: backend,
        durationMs: durationMs,
        elapsedMs: elapsedMs,
        errorCode: CaptionPostProcessCodes.whisperEmpty,
        errorMessage: 'Whisper returned no word tokens',
      );
    }
    final indexed = <TimedWord>[
      for (var i = 0; i < words.length; i++)
        TimedWord(
          text: words[i].text,
          startMs: words[i].startMs,
          endMs: words[i].endMs,
          index: i,
        ),
    ];
    final startMs = indexed.first.startMs;
    var endMs = indexed.last.endMs;
    if (endMs <= startMs) endMs = startMs + 1;
    final caption = WordTimedCaption(
      id: captionId,
      startMs: startMs,
      endMs: endMs,
      language: _safeLanguage(language),
      words: indexed,
    );
    return WhisperIngestResult(
      status: WhisperIngestStatus.ok,
      words: caption.words,
      segments: segments,
      language: caption.language,
      model: model,
      backend: backend,
      durationMs: durationMs,
      elapsedMs: elapsedMs,
      caption: caption,
    );
  }

  WhisperIngestResult _ingestWordList(
    List<Object?> raw, {
    required String language,
    required String captionId,
  }) {
    if (raw.isEmpty) {
      return WhisperIngestResult(
        status: WhisperIngestStatus.empty,
        words: const [],
        language: language,
        errorCode: CaptionPostProcessCodes.whisperEmpty,
        errorMessage: 'Whisper word list is empty',
      );
    }
    if (raw.first is Map &&
        _stringKeyMap(raw.first as Map).containsKey('words')) {
      final segments = <WhisperSegment>[];
      final words = <TimedWord>[];
      for (var i = 0; i < raw.length; i++) {
        final item = raw[i];
        if (item is! Map) continue;
        final seg = _ingestSegment(_stringKeyMap(item), i);
        if (seg == null) continue;
        segments.add(seg);
        words.addAll(seg.words);
      }
      return _ingestFromWords(
        words,
        language: language,
        captionId: captionId,
        segments: segments,
      );
    }
    return _ingestFromWords(
      _parseWordList(raw, assumeSeconds: false),
      language: language,
      captionId: captionId,
    );
  }

  WhisperSegment? _ingestSegment(Map<String, Object?> json, int index) {
    final rawWords = json['words'];
    final fromWords = rawWords is List
        ? _parseWordList(rawWords, assumeSeconds: true)
        : const <TimedWord>[];
    final text =
        (json['text'] as String?) ?? fromWords.map((w) => w.text).join();
    if (fromWords.isEmpty && text.trim().isEmpty) return null;
    final startMs = fromWords.isNotEmpty
        ? fromWords.first.startMs
        : _secondsOrMs(json['start'] ?? json['startMs']);
    final endMs = fromWords.isNotEmpty
        ? fromWords.last.endMs
        : _secondsOrMs(json['end'] ?? json['endMs']);
    return WhisperSegment(
      index: asInt(json['id']) ?? index,
      startMs: startMs,
      endMs: endMs < startMs ? startMs : endMs,
      text: text,
      words: fromWords,
    );
  }

  List<TimedWord> _parseWordList(
    List<Object?> raw, {
    required bool assumeSeconds,
  }) {
    final words = <TimedWord>[];
    for (final item in raw) {
      if (item is TimedWord) {
        words.add(item);
        continue;
      }
      if (item is! Map) continue;
      final parsed = _parseWord(
        _stringKeyMap(item),
        assumeSeconds: assumeSeconds,
      );
      if (parsed != null) words.add(parsed);
    }
    return words;
  }

  TimedWord? _parseWord(
    Map<String, Object?> json, {
    required bool assumeSeconds,
  }) {
    final text = (json['text'] ?? json['word'] ?? '').toString();
    if (text.trim().isEmpty || text.contains('\u0000') || text.length > 4096) {
      return null;
    }
    final hasMs =
        json.containsKey('startMs') ||
        json.containsKey('endMs') ||
        json.containsKey('start_ms') ||
        json.containsKey('end_ms');
    final startRaw = json['startMs'] ?? json['start_ms'] ?? json['start'];
    final endRaw = json['endMs'] ?? json['end_ms'] ?? json['end'];
    late final int startMs;
    late final int endMs;
    if (hasMs) {
      startMs = asInt(startRaw) ?? 0;
      endMs = asInt(endRaw) ?? startMs;
    } else if (assumeSeconds ||
        json.containsKey('word') ||
        json.containsKey('probability') ||
        _looksLikeSeconds(startRaw, endRaw)) {
      startMs = _secondsToMs(startRaw);
      endMs = _secondsToMs(endRaw, fallback: startMs);
    } else {
      startMs = asInt(startRaw) ?? 0;
      endMs = asInt(endRaw) ?? startMs;
    }
    return TimedWord(
      text: text,
      startMs: startMs,
      endMs: endMs < startMs ? startMs : endMs,
    );
  }

  _GlossaryHit? _matchGlossary(List<TimedWord> words, int start) {
    for (final rule in glossary) {
      final hit = _matchRule(words, start, rule);
      if (hit != null) return hit;
    }
    return null;
  }

  _GlossaryHit? _matchRule(
    List<TimedWord> words,
    int start,
    GlossaryRule rule,
  ) {
    final units = _ruleUnits(rule.from);
    if (units.isEmpty) return null;

    // Whole-word (and multi-unit) token-sequence match. A single-unit
    // non-whole-word rule must use intra-token substring replacement so
    // "cat" in "category" does not consume the entire token.
    final allowSequence = rule.wholeWord || units.length > 1;
    if (allowSequence && start + units.length <= words.length) {
      var ok = true;
      for (var u = 0; u < units.length; u++) {
        if (!_tokenMatchesUnit(words[start + u].text, units[u], rule)) {
          ok = false;
          break;
        }
      }
      if (ok) {
        final slice = words.sublist(start, start + units.length);
        return _hitFromSlice(slice, start, start + units.length - 1, rule);
      }
    }

    if (_isMostlyCjk(rule.from)) {
      final target = rule.caseSensitive ? rule.from : rule.from.toLowerCase();
      final buffer = StringBuffer();
      var end = start - 1;
      for (var i = start; i < words.length; i++) {
        buffer.write(words[i].text);
        end = i;
        final hay = rule.caseSensitive
            ? buffer.toString()
            : buffer.toString().toLowerCase();
        final idx = hay.indexOf(target);
        // Only fire at this start index when the target begins at the
        // first character of the accumulated window (character boundary).
        if (idx == 0) {
          final slice = words.sublist(start, end + 1);
          final leading =
              words[start].text.startsWith(' ') && !rule.to.startsWith(' ')
              ? ' '
              : '';
          return _GlossaryHit(
            replacement: GlossaryReplacement(
              rule: rule,
              startWordIndex: start,
              endWordIndex: end,
              originalText: slice.map((w) => w.text).join(),
              replacementText: rule.to,
              startMs: slice.first.startMs,
              endMs: slice.last.endMs,
            ),
            emittedText: '$leading${rule.to}',
          );
        }
        if (idx > 0) break;
        if (buffer.length > rule.from.length + 16) break;
      }
    }

    if (!rule.wholeWord) {
      final text = words[start].text;
      final hay = rule.caseSensitive ? text : text.toLowerCase();
      final needle = rule.caseSensitive ? rule.from : rule.from.toLowerCase();
      final idx = hay.indexOf(needle);
      if (idx >= 0) {
        final replaced =
            text.substring(0, idx) +
            rule.to +
            text.substring(idx + needle.length);
        return _GlossaryHit(
          replacement: GlossaryReplacement(
            rule: rule,
            startWordIndex: start,
            endWordIndex: start,
            originalText: text,
            replacementText: replaced,
            startMs: words[start].startMs,
            endMs: words[start].endMs,
          ),
          emittedText: replaced,
        );
      }
    }
    return null;
  }

  _GlossaryHit _hitFromSlice(
    List<TimedWord> slice,
    int start,
    int end,
    GlossaryRule rule,
  ) {
    final original = slice.map((w) => w.text).join();
    final leading =
        slice.first.text.startsWith(RegExp(r'\s')) &&
            !rule.to.startsWith(RegExp(r'\s'))
        ? _leadingWhitespace(slice.first.text)
        : '';
    final trailing = _trailingPunct(slice.last.text);
    final emitted = '$leading${rule.to}$trailing';
    return _GlossaryHit(
      replacement: GlossaryReplacement(
        rule: rule,
        startWordIndex: start,
        endWordIndex: end,
        originalText: original,
        replacementText: rule.to,
        startMs: slice.first.startMs,
        endMs: slice.last.endMs,
      ),
      emittedText: emitted,
    );
  }

  bool _tokenMatchesUnit(String token, String unit, GlossaryRule rule) {
    if (rule.wholeWord) {
      if (_isMostlyCjk(unit)) {
        final hay = rule.caseSensitive
            ? token.trim()
            : token.trim().toLowerCase();
        final needle = rule.caseSensitive ? unit : unit.toLowerCase();
        return hay == needle || hay.replaceAll(RegExp(r'\s+'), '') == needle;
      }
      final core = _latinCore(token);
      final unitCore = _latinCore(unit);
      final a = rule.caseSensitive ? core : core.toLowerCase();
      final b = rule.caseSensitive ? unitCore : unitCore.toLowerCase();
      return a == b && a.isNotEmpty;
    }
    final hay = rule.caseSensitive ? token : token.toLowerCase();
    final needle = rule.caseSensitive ? unit : unit.toLowerCase();
    return hay.contains(needle);
  }

  static List<String> _ruleUnits(String from) {
    final trimmed = from.trim();
    if (trimmed.isEmpty) return const [];
    if (RegExp(r'\s').hasMatch(trimmed)) {
      return trimmed.split(RegExp(r'\s+'));
    }
    return [trimmed];
  }

  static String _latinCore(String token) {
    final match = RegExp(r'[A-Za-z0-9\u00C0-\u024F\u1E00-\u1EFF]+')
        .firstMatch(token);
    return match?.group(0) ?? token.trim();
  }

  static String _leadingWhitespace(String text) {
    final match = RegExp(r'^\s+').firstMatch(text);
    return match?.group(0) ?? '';
  }

  static String _trailingPunct(String text) {
    final core = _latinCore(text);
    if (core.isEmpty) return '';
    final idx = text.lastIndexOf(core);
    if (idx < 0) return '';
    final after = text.substring(idx + core.length);
    return RegExp(r'^\s*$').hasMatch(after) ? '' : after;
  }

  static bool _isMostlyCjk(String text) {
    var cjk = 0, other = 0;
    for (final r in text.runes) {
      if (r == 0x20) continue;
      if (_isWideRune(r)) {
        cjk += 1;
      } else if (RegExp(r'[A-Za-z0-9]').hasMatch(String.fromCharCode(r))) {
        other += 1;
      }
    }
    return cjk > 0 && cjk >= other;
  }

  ({
    List<LaidOutCaption> cues,
    List<WordTimedCaption> captions,
    List<CaptionPostProcessWarning> warnings,
  })
  _layoutCaption({
    required String idPrefix,
    required String language,
    required List<TimedWord> words,
    required int cueIndexOffset,
  }) {
    if (words.isEmpty) {
      return (cues: const [], captions: const [], warnings: const []);
    }
    final sentences = _splitSentences(words);
    final packed = <List<List<TimedWord>>>[];
    final warnings = <CaptionPostProcessWarning>[];
    for (final sentence in sentences) {
      packed.addAll(_wrapAndPack(sentence));
    }
    final cues = <LaidOutCaption>[];
    final captions = <WordTimedCaption>[];
    for (var i = 0; i < packed.length; i++) {
      final linesWords = packed[i];
      final allWords = [for (final line in linesWords) ...line];
      final lines = [for (final line in linesWords) _lineFrom(line)];
      final startMs = allWords.first.startMs;
      var endMs = allWords.last.endMs;
      if (endMs <= startMs) endMs = startMs + 1;
      final text = allWords.map((w) => w.text).join();
      final width = lines.fold<double>(0, (s, l) => s + l.width);
      final durationMs = endMs - startMs;
      final cps = durationMs <= 0
          ? (width > 0 ? double.infinity : 0.0)
          : width / (durationMs / 1000.0);
      final exceeded = cps > policy.maxCps + 1e-12;
      final id = _cueId(idPrefix, cueIndexOffset + i);
      if (exceeded) {
        warnings.add(
          CaptionPostProcessWarning(
            code: CaptionPostProcessWarningCode.cpsExceeded,
            message:
                'Cue $idPrefix reading speed ${cps.toStringAsFixed(2)} '
                'exceeds maxCps ${policy.maxCps}',
            cueId: id,
            cueIndex: cueIndexOffset + i,
            startMs: startMs,
            endMs: endMs,
            cps: cps.isFinite ? cps : policy.maxCps + 1,
            maxCps: policy.maxCps,
            width: width,
          ),
        );
      }
      for (final line in lines) {
        if (line.width > policy.maxLineWidth + 1e-12) {
          warnings.add(
            CaptionPostProcessWarning(
              code: CaptionPostProcessWarningCode.lineWidthExceeded,
              message:
                  'Line width ${line.width.toStringAsFixed(2)} exceeds '
                  'maxLineWidth ${policy.maxLineWidth}',
              cueId: id,
              cueIndex: cueIndexOffset + i,
              startMs: line.startMs,
              endMs: line.endMs,
              width: line.width,
              maxWidth: policy.maxLineWidth,
            ),
          );
        }
      }
      final caption = WordTimedCaption(
        id: id,
        startMs: startMs,
        endMs: endMs,
        language: _safeLanguage(language),
        text: text,
        words: [
          for (var w = 0; w < allWords.length; w++)
            TimedWord(
              text: allWords[w].text,
              startMs: allWords[w].startMs,
              endMs: allWords[w].endMs,
              index: w,
            ),
        ],
      );
      cues.add(
        LaidOutCaption(
          id: id,
          startMs: startMs,
          endMs: endMs,
          text: text,
          language: caption.language,
          lines: lines,
          words: caption.words,
          cps: cps.isFinite ? cps : 0,
          cpsExceeded: exceeded,
          caption: caption,
        ),
      );
      captions.add(caption);
    }
    return (cues: cues, captions: captions, warnings: warnings);
  }

  List<List<TimedWord>> _splitSentences(List<TimedWord> words) {
    final sentences = <List<TimedWord>>[];
    var current = <TimedWord>[];
    for (var i = 0; i < words.length; i++) {
      current.add(words[i]);
      final hard = _endsWithPunct(
        words[i].text,
        CaptionLineBreakPolicy.strongPunctuation,
      );
      final pause =
          i + 1 < words.length &&
          words[i + 1].startMs - words[i].endMs >= policy.pauseThresholdMs;
      if (hard || pause) {
        sentences.add(current);
        current = <TimedWord>[];
      }
    }
    if (current.isNotEmpty) sentences.add(current);
    return sentences;
  }

  List<List<List<TimedWord>>> _wrapAndPack(List<TimedWord> sentence) {
    final atoms = [for (final w in sentence) ..._atomize(w)];
    final clauses = _splitOnWeakIfNeeded(atoms);
    final packed = <List<List<TimedWord>>>[];
    for (final clause in clauses) {
      final lines = _wrapLines(clause);
      for (var i = 0; i < lines.length; i += policy.maxLines) {
        final end = math.min(i + policy.maxLines, lines.length);
        packed.add(lines.sublist(i, end));
      }
    }
    return packed;
  }

  List<List<TimedWord>> _splitOnWeakIfNeeded(List<TimedWord> atoms) {
    final width = equivalentWidth(atoms.map((w) => w.text).join(), policy);
    final start = atoms.first.startMs;
    var end = atoms.last.endMs;
    if (end <= start) end = start + 1;
    final cps = width / ((end - start) / 1000.0);
    final twoLineMax = policy.maxLineWidth * policy.maxLines;
    if (width <= twoLineMax + 1e-12 && cps <= policy.maxCps + 1e-12) {
      return [atoms];
    }
    final parts = <List<TimedWord>>[];
    var current = <TimedWord>[];
    for (var i = 0; i < atoms.length; i++) {
      current.add(atoms[i]);
      final weak = _endsWithPunct(
        atoms[i].text,
        CaptionLineBreakPolicy.weakPunctuation,
      );
      if (weak && i != atoms.length - 1) {
        parts.add(current);
        current = <TimedWord>[];
      }
    }
    if (current.isNotEmpty) parts.add(current);
    return parts.isEmpty ? [atoms] : parts;
  }

  List<List<TimedWord>> _wrapLines(List<TimedWord> atoms) {
    if (atoms.isEmpty) return const [];
    final total = equivalentWidth(atoms.map((w) => w.text).join(), policy);
    if (total <= policy.maxLineWidth + 1e-12) {
      return [atoms];
    }
    if (policy.maxLines >= 2) {
      final balanced = _bestBalancedSplit(atoms);
      if (balanced != null) return balanced;
    }
    final lines = <List<TimedWord>>[];
    var current = <TimedWord>[];
    var currentWidth = 0.0;
    for (final atom in atoms) {
      final w = equivalentWidth(atom.text, policy);
      if (current.isNotEmpty &&
          currentWidth + w > policy.maxLineWidth + 1e-12) {
        lines.add(current);
        current = <TimedWord>[atom];
        currentWidth = w;
      } else {
        current.add(atom);
        currentWidth += w;
      }
    }
    if (current.isNotEmpty) lines.add(current);
    return lines;
  }

  List<List<TimedWord>>? _bestBalancedSplit(List<TimedWord> atoms) {
    var bestDiff = double.infinity;
    var bestScore = -1.0;
    int? bestK;
    for (var k = 0; k < atoms.length - 1; k++) {
      final left = atoms.sublist(0, k + 1);
      final right = atoms.sublist(k + 1);
      final lw = equivalentWidth(left.map((w) => w.text).join(), policy);
      final rw = equivalentWidth(right.map((w) => w.text).join(), policy);
      if (lw > policy.maxLineWidth + 1e-12 ||
          rw > policy.maxLineWidth + 1e-12) {
        continue;
      }
      final diff = (lw - rw).abs();
      var score = 0.0;
      if (_endsWithPunct(
        atoms[k].text,
        CaptionLineBreakPolicy.strongPunctuation,
      )) {
        score += 3;
      } else if (_endsWithPunct(
        atoms[k].text,
        CaptionLineBreakPolicy.weakPunctuation,
      )) {
        score += 2;
      } else if (atoms[k].text.trim().isNotEmpty) {
        score += 1;
      }
      if (diff < bestDiff - 1e-9 ||
          ((diff - bestDiff).abs() <= 1e-9 && score > bestScore)) {
        bestDiff = diff;
        bestScore = score;
        bestK = k;
      }
    }
    if (bestK == null) return null;
    return [atoms.sublist(0, bestK + 1), atoms.sublist(bestK + 1)];
  }

  /// Split a token at CJK or whitespace boundaries, apportioning the original
  /// interval by equivalent width. Latin letter-runs stay intact.
  List<TimedWord> _atomize(TimedWord word) {
    final units = _splitUnits(word.text);
    if (units.length <= 1) return [word];
    final widths = [for (final u in units) equivalentWidth(u, policy)];
    final total = widths.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return [word];
    final duration = word.endMs - word.startMs;
    final atoms = <TimedWord>[];
    var acc = 0.0;
    for (var i = 0; i < units.length; i++) {
      final next = acc + widths[i];
      final start = word.startMs + (duration * acc / total).round();
      final end = word.startMs + (duration * next / total).round();
      atoms.add(
        TimedWord(
          text: units[i],
          startMs: start,
          endMs: end < start ? start : end,
          index: i,
        ),
      );
      acc = next;
    }
    if (atoms.isNotEmpty) {
      atoms[0] = TimedWord(
        text: atoms.first.text,
        startMs: word.startMs,
        endMs: atoms.first.endMs,
      );
      atoms[atoms.length - 1] = TimedWord(
        text: atoms.last.text,
        startMs: atoms.last.startMs,
        endMs: word.endMs < atoms.last.startMs
            ? atoms.last.startMs
            : word.endMs,
      );
    }
    return atoms;
  }

  static List<String> _splitUnits(String text) {
    if (text.isEmpty) return const [];
    final units = <String>[];
    final buf = StringBuffer();
    var kind = -1;
    void flush() {
      if (buf.isNotEmpty) {
        units.add(buf.toString());
        buf.clear();
      }
    }

    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      final k = rune == 0x20 || rune == 0x09
          ? 0
          : _isLatinRunRune(rune)
          ? 1
          : 2;
      if (kind == 1 && k == 1) {
        buf.write(ch);
        continue;
      }
      if (kind == 0 && k == 0) {
        buf.write(ch);
        continue;
      }
      flush();
      buf.write(ch);
      kind = k;
      if (k == 2) flush();
    }
    flush();
    return units;
  }

  CaptionLayoutLine _lineFrom(List<TimedWord> words) {
    final text = words.map((w) => w.text).join();
    final start = words.first.startMs;
    var end = words.last.endMs;
    if (end < start) end = start;
    return CaptionLayoutLine(
      text: text,
      width: equivalentWidth(text, policy),
      words: words,
      startMs: start,
      endMs: end,
    );
  }

  LaidOutCaption _passthrough(WordTimedCaption caption) {
    final line = CaptionLayoutLine(
      text: caption.text,
      width: equivalentWidth(caption.text, policy),
      words: caption.words,
      startMs: caption.startMs,
      endMs: caption.endMs,
    );
    final width = line.width;
    final durationMs = caption.durationMs;
    final cps = durationMs <= 0 ? 0.0 : width / (durationMs / 1000.0);
    return LaidOutCaption(
      id: caption.id,
      startMs: caption.startMs,
      endMs: caption.endMs,
      text: caption.text,
      language: caption.language,
      lines: [line],
      words: caption.words,
      cps: cps,
      cpsExceeded: false,
      caption: caption,
    );
  }

  static List<CaptionAlignmentCue> _sortedCues(List<CaptionAlignmentCue> cues) {
    final copy = [...cues];
    copy.sort((a, b) {
      final byStart = a.startMs.compareTo(b.startMs);
      if (byStart != 0) return byStart;
      final byId = a.id.compareTo(b.id);
      return byId != 0 ? byId : a.index.compareTo(b.index);
    });
    return copy;
  }

  static int _overlapMs(int a0, int a1, int b0, int b1) {
    final start = math.max(a0, b0);
    final end = math.min(a1, b1);
    final value = end - start;
    return value > 0 ? value : 0;
  }

  static void _reportIntraOverlaps(
    List<CaptionAlignmentCue> cues,
    List<BilingualAlignmentIssue> issues, {
    required bool isPrimary,
  }) {
    for (var i = 1; i < cues.length; i++) {
      if (cues[i].startMs < cues[i - 1].endMs) {
        issues.add(
          BilingualAlignmentIssue(
            kind: BilingualAlignmentIssueKind.intraTrackOverlap,
            message:
                '${isPrimary ? 'Primary' : 'Secondary'} cues '
                '${cues[i - 1].id} and ${cues[i].id} overlap',
            primaryId: isPrimary ? cues[i - 1].id : null,
            secondaryId: isPrimary ? null : cues[i - 1].id,
            overlapMs: _overlapMs(
              cues[i - 1].startMs,
              cues[i - 1].endMs,
              cues[i].startMs,
              cues[i].endMs,
            ),
          ),
        );
      }
    }
  }

  int? _nearestSecondary(
    CaptionAlignmentCue primary,
    List<CaptionAlignmentCue> secondaries,
    Set<int> used,
    int tol,
  ) {
    int? best;
    var bestAbs = 1 << 30;
    for (var j = 0; j < secondaries.length; j++) {
      if (used.contains(j)) continue;
      final s = secondaries[j];
      final startOff = (s.startMs - primary.startMs).abs();
      final int gap;
      if (s.startMs >= primary.endMs) {
        gap = s.startMs - primary.endMs;
      } else if (primary.startMs >= s.endMs) {
        gap = primary.startMs - s.endMs;
      } else {
        gap = 0;
      }
      final distance = startOff < gap ? startOff : gap;
      if (distance <= tol && distance < bestAbs) {
        bestAbs = distance;
        best = j;
      }
    }
    return best;
  }

  void _addSnapSuggestion(
    List<BilingualAlignmentSuggestion> suggestions,
    List<ProtectedCaptionSkip> skipped,
    CaptionAlignmentCue primary,
    List<CaptionAlignmentCue> secondaries,
  ) {
    final s = secondaries.first;
    if (s.isProtected) {
      skipped.add(
        ProtectedCaptionSkip(
          id: s.id,
          index: s.index,
          reason: s.protectionReason,
          startMs: s.startMs,
          endMs: s.endMs,
          text: s.text,
        ),
      );
      suggestions.add(
        BilingualAlignmentSuggestion(
          kind: BilingualAlignmentSuggestionKind.snapSecondaryToPrimary,
          message:
              'Secondary ${s.id} is protected (${s.protectionReason}); '
              'timeline and text were not changed',
          primaryId: primary.id,
          secondaryIds: [s.id],
          suggestedStartMs: primary.startMs,
          suggestedEndMs: primary.endMs,
        ),
      );
      return;
    }
    suggestions.add(
      BilingualAlignmentSuggestion(
        kind: BilingualAlignmentSuggestionKind.snapSecondaryToPrimary,
        message:
            'Snap secondary ${s.id} to primary ${primary.id} '
            '[${primary.startMs}, ${primary.endMs})',
        primaryId: primary.id,
        secondaryIds: [s.id],
        suggestedStartMs: primary.startMs,
        suggestedEndMs: primary.endMs,
      ),
    );
  }

  void _addMergeSuggestion(
    List<BilingualAlignmentSuggestion> suggestions,
    List<ProtectedCaptionSkip> skipped,
    CaptionAlignmentCue primary,
    List<CaptionAlignmentCue> secondaries,
  ) {
    final protected = secondaries.where((s) => s.isProtected).toList();
    for (final s in protected) {
      skipped.add(
        ProtectedCaptionSkip(
          id: s.id,
          index: s.index,
          reason: s.protectionReason,
          startMs: s.startMs,
          endMs: s.endMs,
          text: s.text,
        ),
      );
    }
    suggestions.add(
      BilingualAlignmentSuggestion(
        kind: BilingualAlignmentSuggestionKind.mergeSecondariesToPrimaryWindow,
        message: protected.isEmpty
            ? 'Merge secondaries ${secondaries.map((s) => s.id).join(', ')} '
                  'into primary ${primary.id} window '
                  '[${primary.startMs}, ${primary.endMs})'
            : 'Secondary ${protected.map((s) => s.id).join(', ')} is '
                  'protected; merge was not applied',
        primaryId: primary.id,
        secondaryIds: [for (final s in secondaries) s.id],
        suggestedStartMs: primary.startMs,
        suggestedEndMs: primary.endMs,
      ),
    );
  }

  void _addSplitOrSnap(
    List<BilingualAlignmentSuggestion> suggestions,
    List<ProtectedCaptionSkip> skipped,
    List<CaptionAlignmentCue> primaries,
    List<CaptionAlignmentCue> secondaries,
  ) {
    final protectedPrimaries = primaries.where((p) => p.isProtected).toList();
    for (final item in protectedPrimaries) {
      skipped.add(
        ProtectedCaptionSkip(
          id: item.id,
          index: item.index,
          reason: item.protectionReason,
          startMs: item.startMs,
          endMs: item.endMs,
          text: item.text,
        ),
      );
    }
    suggestions.add(
      BilingualAlignmentSuggestion(
        kind: BilingualAlignmentSuggestionKind.splitPrimaryToMatchSecondaries,
        message: protectedPrimaries.isEmpty
            ? 'Split or re-pair primaries '
                  '${primaries.map((item) => item.id).join(', ')} '
                  'to match secondary ${secondaries.first.id}'
            : 'Primary ${protectedPrimaries.map((item) => item.id).join(', ')} '
                  'is protected; split was not applied',
        primaryId: primaries.first.id,
        secondaryIds: [for (final s in secondaries) s.id],
      ),
    );
  }

  static List<ProtectedCaptionSkip> _uniqueSkips(
    List<ProtectedCaptionSkip> raw,
  ) {
    final seen = <String>{};
    final out = <ProtectedCaptionSkip>[];
    for (final item in raw) {
      final key = '${item.id}@${item.index}@${item.reason}';
      if (seen.add(key)) out.add(item);
    }
    return out;
  }

  static double _runeWidth(int rune, CaptionLineBreakPolicy policy) {
    if (rune == 0x20 || rune == 0x09) return policy.spaceWidth;
    if (rune == 0x3000) return policy.cjkWidth;
    if (_isWideRune(rune)) return policy.cjkWidth;
    return policy.latinWidth;
  }

  static bool _isWideRune(int rune) {
    if (rune >= 0x1100 && rune <= 0x11FF) return true;
    if (rune >= 0x2E80 && rune <= 0xA4CF) return true;
    if (rune >= 0xAC00 && rune <= 0xD7A3) return true;
    if (rune >= 0xF900 && rune <= 0xFAFF) return true;
    if (rune >= 0xFE10 && rune <= 0xFE19) return true;
    if (rune >= 0xFE30 && rune <= 0xFE6F) return true;
    if (rune >= 0xFF00 && rune <= 0xFF60) return true;
    if (rune >= 0xFFE0 && rune <= 0xFFE6) return true;
    if (rune >= 0x1F300 && rune <= 0x1FAFF) return true;
    if (rune >= 0x20000 && rune <= 0x3FFFF) return true;
    return false;
  }

  static bool _isLatinRunRune(int rune) =>
      (rune >= 0x30 && rune <= 0x39) ||
      (rune >= 0x41 && rune <= 0x5A) ||
      (rune >= 0x61 && rune <= 0x7A) ||
      (rune >= 0xC0 && rune <= 0x24F) ||
      (rune >= 0x1E00 && rune <= 0x1EFF);

  static bool _endsWithPunct(String text, String set) {
    final trimmed = text.trimRight();
    if (trimmed.isEmpty) return false;
    return set.contains(String.fromCharCode(trimmed.runes.last));
  }

  static String _cueId(String prefix, int index) {
    final raw = '$prefix-s${index + 1}';
    if (RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$').hasMatch(raw)) {
      return raw;
    }
    return 'cue-s${index + 1}';
  }

  static String _safeLanguage(String language) {
    final trimmed = language.trim();
    if (RegExp(r'^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$').hasMatch(trimmed)) {
      return trimmed;
    }
    return 'und';
  }

  static Map<String, Object?> _stringKeyMap(Map<Object?, Object?> raw) => {
    for (final e in raw.entries) e.key.toString(): e.value,
  };

  static int? asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static int _secondsToMs(Object? value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is num) return (value * 1000).round();
    if (value is String) {
      final n = num.tryParse(value.trim());
      if (n != null) return (n * 1000).round();
    }
    return fallback;
  }

  static int _secondsOrMs(Object? value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) {
      if (value != value.roundToDouble() || value.abs() < 1000) {
        return (value * 1000).round();
      }
      return value.round();
    }
    return asInt(value) ?? 0;
  }

  static bool _looksLikeSeconds(Object? start, Object? end) {
    bool frac(Object? v) => v is num && v != v.roundToDouble();
    return frac(start) || frac(end);
  }

  static int rangeStartMs(Map<Object?, Object?> range) {
    final start = range['start'];
    if (start is Map) {
      final nume = asInt(start['num']) ?? 0;
      final den = asInt(start['den']) ?? 1;
      if (den == 0) return 0;
      return ((nume * 1000) / den).round();
    }
    return asInt(start) ?? 0;
  }

  static int rangeDurationMs(Map<Object?, Object?> range) {
    final duration = range['duration'];
    if (duration is Map) {
      final nume = asInt(duration['num']) ?? 0;
      final den = asInt(duration['den']) ?? 1;
      if (den == 0) return 0;
      return ((nume * 1000) / den).round();
    }
    return asInt(duration) ?? 0;
  }
}

final class _GlossaryHit {
  const _GlossaryHit({required this.replacement, required this.emittedText});
  final GlossaryReplacement replacement;
  final String emittedText;
}
