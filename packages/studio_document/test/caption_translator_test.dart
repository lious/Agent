import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

TimedWord tw(String text, int start, int end, [int index = 0]) =>
    TimedWord(text: text, startMs: start, endMs: end, index: index);

WordTimedCaption wordsFor({
  required String id,
  required String text,
  required int startMs,
  required int endMs,
  required List<TimedWord> words,
  String language = 'en',
}) => WordTimedCaption(
  id: id,
  startMs: startMs,
  endMs: endMs,
  language: language,
  text: text,
  words: words,
);

BilingualSubtitleCue cue({
  required String id,
  required int startMs,
  required int endMs,
  required String primaryText,
  required String secondaryText,
  String primaryLanguage = 'en',
  String secondaryLanguage = 'zh',
  List<TimedWord>? primaryWordList,
  List<TimedWord>? secondaryWordList,
}) {
  final primaryWords = primaryWordList == null
      ? null
      : wordsFor(
          id: '$id-primary',
          text: primaryText,
          startMs: startMs,
          endMs: endMs,
          words: primaryWordList,
          language: primaryLanguage,
        );
  final secondaryWords = secondaryWordList == null
      ? null
      : wordsFor(
          id: '$id-secondary',
          text: secondaryText,
          startMs: startMs,
          endMs: endMs,
          words: secondaryWordList,
          language: secondaryLanguage,
        );
  return BilingualSubtitleCue(
    id: id,
    startMs: startMs,
    endMs: endMs,
    primaryText: primaryText,
    secondaryText: secondaryText,
    primaryLanguage: primaryLanguage,
    secondaryLanguage: secondaryLanguage,
    primaryWords: primaryWords,
    secondaryWords: secondaryWords,
  );
}

/// Fixture matching tools/local_translate/translate_captions.py output.
Map<String, Object?> runnerSuccessJson() => {
  'ok': true,
  'performsModelInference': true,
  'engine': 'argostranslate',
  'modelId': 'translate-en_zh-1.9',
  'sourceLang': 'en',
  'targetLang': 'zh',
  'elapsedMs': 842,
  'segments': [
    {
      'id': 'c1',
      'startMs': 0,
      'endMs': 1200,
      'sourceText': 'Hello, welcome to the show.',
      'translatedText': '你好，欢迎来到节目。',
      'manuallyEdited': false,
      'protected': false,
      'editedByUser': false,
      'handEdited': false,
      'locked': false,
      'manualFields': <String>[],
      'words': [
        {'text': 'Hello', 'startMs': 0, 'endMs': 400, 'confidence': 0.9},
        {'text': 'welcome', 'startMs': 400, 'endMs': 800, 'confidence': 0.8},
      ],
    },
    {
      'id': 'c2',
      'startMs': 1300,
      'endMs': 2600,
      'sourceText': 'Thank you for watching.',
      'translatedText': '谢谢观看。',
      'manuallyEdited': true,
      'protected': false,
      'manualFields': <String>['text'],
    },
  ],
  'errorCode': '',
  'message': '',
  'schemaVersion': localCaptionTranslateSchemaVersion,
};

void main() {
  group('CaptionTranslationRequest / Segment / Result JSON contract', () {
    test('request and segment round-trip, including words passthrough', () {
      final request = CaptionTranslationRequest(
        sourceLang: 'en',
        targetLang: 'zh',
        modelId: 'translate-en_zh-1.9',
        options: const {'beamSize': 4},
        segments: [
          CaptionTranslationSegment(
            id: 'c1',
            startMs: 0,
            endMs: 1200,
            sourceText: 'Hello, welcome to the show.',
            words: const [
              {'text': 'Hello', 'startMs': 0, 'endMs': 400},
            ],
          ),
          CaptionTranslationSegment(
            id: 'c2',
            startMs: 1300,
            endMs: 2600,
            sourceText: 'Thank you for watching.',
            manuallyEdited: true,
            manualFields: const {'text'},
          ),
        ],
      );

      final encoded = request.toJson();
      expect(encoded['sourceLang'], 'en');
      expect(encoded['targetLang'], 'zh');
      expect(encoded['modelId'], 'translate-en_zh-1.9');
      expect((encoded['options'] as Map)['beamSize'], 4);
      final copy = CaptionTranslationRequest.fromJson(encoded);
      expect(copy.sourceLang, request.sourceLang);
      expect(copy.targetLang, request.targetLang);
      expect(copy.modelId, request.modelId);
      expect(copy.segments, hasLength(2));
      expect(copy.segments[0].sourceText, 'Hello, welcome to the show.');
      expect(copy.segments[0].startMs, 0);
      expect(copy.segments[0].endMs, 1200);
      expect(copy.segments[0].words, [
        {'text': 'Hello', 'startMs': 0, 'endMs': 400},
      ]);
      expect(copy.segments[1].isProtected, isTrue);
      expect(copy.segments[1].protectionReason, 'manualFields contains text');
      expect(copy.options['beamSize'], 4);
    });

    test('parses translate_captions.py success JSON verbatim', () {
      final result = CaptionTranslationResult.fromJson(runnerSuccessJson());
      expect(result.ok, isTrue);
      expect(result.performsModelInference, isTrue);
      expect(result.engine, 'argostranslate');
      expect(result.modelId, 'translate-en_zh-1.9');
      expect(result.sourceLang, 'en');
      expect(result.targetLang, 'zh');
      expect(result.elapsedMs, 842);
      expect(result.segments, hasLength(2));
      expect(result.segments[0].translatedText, '你好，欢迎来到节目。');
      expect(result.segments[0].startMs, 0);
      expect(result.segments[0].endMs, 1200);
      expect(result.segments[0].words, [
        {'text': 'Hello', 'startMs': 0, 'endMs': 400, 'confidence': 0.9},
        {'text': 'welcome', 'startMs': 400, 'endMs': 800, 'confidence': 0.8},
      ]);
      expect(result.segments[1].isProtected, isTrue);
      expect(result.errorCode, isEmpty);

      final encoded = result.toJson();
      expect(encoded['performsModelInference'], isTrue);
      expect(encoded['engine'], 'argostranslate');
      expect(encoded['modelId'], 'translate-en_zh-1.9');
      final again = CaptionTranslationResult.fromJson(encoded);
      expect(
        again.segments[0].translatedText,
        result.segments[0].translatedText,
      );
      expect(again.elapsedMs, 842);
    });

    test('parses a structured runner error and rejects forged inference', () {
      final result = CaptionTranslationResult.fromJson({
        'ok': false,
        'performsModelInference': false,
        'engine': 'argostranslate',
        'modelId': '',
        'sourceLang': 'en',
        'targetLang': 'ja',
        'elapsedMs': 12,
        'segments': <Map<String, Object?>>[],
        'errorCode': CaptionTranslateCodes.unsupportedLanguagePair,
        'message': 'No installed Argos package for en→ja',
      });
      expect(result.ok, isFalse);
      expect(result.performsModelInference, isFalse);
      expect(result.errorCode, CaptionTranslateCodes.unsupportedLanguagePair);
      expect(result.segments, isEmpty);

      expect(
        () => CaptionTranslationResult(
          ok: true,
          performsModelInference: true,
          engine: 'argostranslate',
          modelId: '',
          sourceLang: 'en',
          targetLang: 'zh',
          segments: const [],
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => CaptionTranslationResult(
          ok: false,
          performsModelInference: true,
          engine: 'argostranslate',
          modelId: 'translate-en_zh-1.9',
          sourceLang: 'en',
          targetLang: 'zh',
          errorCode: CaptionTranslateCodes.unavailable,
          segments: const [],
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => CaptionTranslationResult(
          ok: false,
          performsModelInference: false,
          engine: 'unavailable',
          modelId: '',
          sourceLang: 'en',
          targetLang: 'zh',
          errorCode: CaptionTranslateCodes.unavailable,
          segments: [
            CaptionTranslationSegment(
              id: 'c1',
              startMs: 0,
              endMs: 100,
              sourceText: 'Hello',
              translatedText: '伪造译文',
            ),
          ],
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects invalid request language and time ranges', () {
      expect(
        () => CaptionTranslationRequest(
          sourceLang: 'not a lang',
          targetLang: 'zh',
          segments: const [],
        ),
        throwsCode(CaptionTranslateCodes.invalidRequest),
      );
      expect(
        () => CaptionTranslationSegment(
          id: 'c1',
          startMs: 50,
          endMs: 10,
          sourceText: 'x',
        ),
        throwsCode(CaptionTranslateCodes.invalidRequest),
      );
      expect(
        () => CaptionTranslationRequest(
          sourceLang: 'en',
          targetLang: 'zh',
          segments: [
            CaptionTranslationSegment(
              id: 'dup',
              startMs: 0,
              endMs: 10,
              sourceText: 'a',
            ),
            CaptionTranslationSegment(
              id: 'dup',
              startMs: 20,
              endMs: 30,
              sourceText: 'b',
            ),
          ],
        ),
        throwsCode(CaptionTranslateCodes.invalidRequest),
      );
    });
  });

  group('UnavailableLocalCaptionTranslator', () {
    test('honest degradation does not invent translations', () async {
      const translator = UnavailableLocalCaptionTranslator();
      expect(translator.isAvailable, isFalse);
      expect(translator.performsModelInference, isFalse);
      expect(translator.engine, captionTranslateUnavailableEngine);

      final request = CaptionTranslationRequest(
        sourceLang: 'en',
        targetLang: 'zh',
        segments: [
          CaptionTranslationSegment(
            id: 'c1',
            startMs: 0,
            endMs: 1000,
            sourceText: 'Hello, welcome to the show.',
            translatedText: 'should-be-cleared',
          ),
        ],
      );
      final result = await translator.translate(request);
      expect(result.ok, isFalse);
      expect(result.performsModelInference, isFalse);
      expect(result.modelId, isEmpty);
      expect(result.errorCode, CaptionTranslateCodes.unavailable);
      expect(result.message, contains('不会伪造译文'));
      expect(result.sourceLang, 'en');
      expect(result.targetLang, 'zh');
      expect(result.segments, hasLength(1));
      expect(result.segments.single.translatedText, isEmpty);
      expect(result.segments.single.sourceText, 'Hello, welcome to the show.');
      expect(result.segments.single.startMs, 0);
      expect(result.segments.single.endMs, 1000);

      final encoded = result.toJson();
      expect(encoded['performsModelInference'], isFalse);
      expect(encoded['ok'], isFalse);
      final parsed = CaptionTranslationResult.fromJson(encoded);
      expect(parsed.segments.single.translatedText, isEmpty);
    });
  });

  group('CaptionTranslationMerger', () {
    final primaryWords = [tw('Hello', 0, 400, 0), tw('welcome', 400, 1200, 1)];
    final secondaryWords = [tw('占位', 0, 1200, 0)];
    final laterPrimary = [tw('Thank', 1300, 1800, 0), tw('you', 1800, 2600, 1)];

    BilingualSubtitleTrack sampleTrack() => BilingualSubtitleTrack(
      primaryLanguage: 'en',
      secondaryLanguage: 'zh',
      cues: [
        cue(
          id: 'c1',
          startMs: 0,
          endMs: 1200,
          primaryText: 'Hello, welcome to the show.',
          secondaryText: '',
          primaryWordList: primaryWords,
          secondaryWordList: secondaryWords,
        ),
        cue(
          id: 'c2',
          startMs: 1300,
          endMs: 2600,
          primaryText: 'Thank you for watching.',
          secondaryText: '人工已改的译文',
          primaryWordList: laterPrimary,
        ),
        cue(
          id: 'c3',
          startMs: 2700,
          endMs: 4000,
          primaryText: 'See you next time.',
          secondaryText: '',
        ),
      ],
    );

    test('merges translations, keeps timeline and word timestamps', () {
      final translation = CaptionTranslationResult.fromJson(
        runnerSuccessJson(),
      );
      // Add a usable translation for c3 via a constructed result.
      final withThird = CaptionTranslationResult(
        ok: true,
        performsModelInference: true,
        engine: 'argostranslate',
        modelId: 'translate-en_zh-1.9',
        sourceLang: 'en',
        targetLang: 'zh',
        elapsedMs: 10,
        segments: [
          ...translation.segments.where((s) => s.id != 'c2'),
          CaptionTranslationSegment(
            id: 'c3',
            startMs: 2700,
            endMs: 4000,
            sourceText: 'See you next time.',
            translatedText: '下次见。',
          ),
          CaptionTranslationSegment(
            id: 'orphan',
            startMs: 5000,
            endMs: 6000,
            sourceText: 'Unmatched',
            translatedText: '未匹配',
          ),
        ],
      );

      const merger = CaptionTranslationMerger();
      final merged = merger.merge(track: sampleTrack(), translation: withThird);

      expect(merged.updatedCount, 2);
      expect(merged.skippedProtectedCount, 0);
      expect(merged.unmatchedCount, 1);
      expect(merged.unmatchedIds, ['orphan']);
      expect(merged.unchangedCount, 1); // c2 had no unprotected match? wait
      // c2 was excluded from withThird, so it stays unchanged.
      expect(merged.track.cues, hasLength(3));

      final first = merged.track.cues[0];
      expect(first.secondaryText, '你好，欢迎来到节目。');
      expect(first.startMs, 0);
      expect(first.endMs, 1200);
      expect(first.primaryText, 'Hello, welcome to the show.');
      expect(first.primaryWords!.words.map((w) => w.text).toList(), [
        'Hello',
        'welcome',
      ]);
      expect(first.primaryWords!.words.first.startMs, 0);
      expect(first.primaryWords!.words.first.endMs, 400);
      expect(first.secondaryWords!.words.single.text, '占位');
      expect(first.secondaryWords!.startMs, 0);
      expect(first.secondaryWords!.endMs, 1200);

      expect(merged.track.cues[1].secondaryText, '人工已改的译文');
      expect(merged.track.cues[1].startMs, 1300);
      expect(merged.track.cues[1].endMs, 2600);
      expect(merged.track.cues[2].secondaryText, '下次见。');
    });

    test('skips empty or missing translations without inventing text', () {
      final translation = CaptionTranslationResult(
        ok: true,
        performsModelInference: true,
        engine: 'argostranslate',
        modelId: 'translate-en_zh-1.9',
        sourceLang: 'en',
        targetLang: 'zh',
        segments: [
          CaptionTranslationSegment(
            id: 'c1',
            startMs: 0,
            endMs: 1200,
            sourceText: 'Hello, welcome to the show.',
            translatedText: '   ',
          ),
        ],
      );
      final merged = const CaptionTranslationMerger().merge(
        track: sampleTrack(),
        translation: translation,
      );
      expect(merged.updatedCount, 0);
      expect(merged.skippedEmptyCount, 1);
      expect(merged.skippedEmptyIds, ['c1']);
      expect(merged.unchangedCount, 2);
      expect(merged.track.cues[0].secondaryText, isEmpty);
      expect(merged.track.cues[0].startMs, 0);
      expect(merged.track.cues[0].endMs, 1200);
    });

    test('does not apply a failed translation result to any cue', () {
      final failed = CaptionTranslationResult.unavailable(
        sourceLang: 'en',
        targetLang: 'zh',
        segments: [
          CaptionTranslationSegment(
            id: 'c1',
            startMs: 0,
            endMs: 1200,
            sourceText: 'Hello, welcome to the show.',
          ),
        ],
      );
      final original = sampleTrack();
      final merged = const CaptionTranslationMerger().merge(
        track: original,
        translation: failed,
      );
      expect(merged.updatedCount, 0);
      expect(merged.track.cues[0].secondaryText, isEmpty);
      expect(merged.track.cues[1].secondaryText, '人工已改的译文');
    });

    test('protects hand-edited cues: text, timeline, and report', () {
      final translation = CaptionTranslationResult(
        ok: true,
        performsModelInference: true,
        engine: 'argostranslate',
        modelId: 'translate-en_zh-1.9',
        sourceLang: 'en',
        targetLang: 'zh',
        elapsedMs: 20,
        segments: [
          CaptionTranslationSegment(
            id: 'c1',
            startMs: 0,
            endMs: 1200,
            sourceText: 'Hello, welcome to the show.',
            translatedText: '你好，欢迎来到节目。',
          ),
          CaptionTranslationSegment(
            id: 'c2',
            startMs: 9999,
            endMs: 10000,
            sourceText: 'Thank you for watching.',
            translatedText: '机器想覆盖的译文',
            manuallyEdited: true,
            manualFields: const {'text'},
          ),
          CaptionTranslationSegment(
            id: 'c3',
            startMs: 1,
            endMs: 2,
            sourceText: 'See you next time.',
            translatedText: '机器生成的下次见',
            locked: true,
          ),
        ],
      );

      final original = sampleTrack();
      final merged = const CaptionTranslationMerger().merge(
        track: original,
        translation: translation,
        protectedIds: const {'c3'},
      );

      expect(merged.updatedCount, 1);
      expect(merged.skippedProtectedCount, 2);
      expect(merged.protectedSkipped.map((s) => s.id).toList(), ['c2', 'c3']);
      expect(merged.protectedSkipped.map((s) => s.reason).toList(), [
        'manualFields contains text',
        'locked',
      ]);

      final first = merged.track.cues[0];
      expect(first.secondaryText, '你好，欢迎来到节目。');
      expect(first.startMs, 0);
      expect(first.endMs, 1200);

      final protected = merged.track.cues[1];
      expect(protected.secondaryText, '人工已改的译文');
      expect(protected.startMs, 1300);
      expect(protected.endMs, 2600);
      expect(protected.primaryText, 'Thank you for watching.');
      expect(
        protected.primaryWords!.words.map((w) => [w.text, w.startMs, w.endMs]),
        [
          ['Thank', 1300, 1800],
          ['you', 1800, 2600],
        ],
      );

      final locked = merged.track.cues[2];
      expect(locked.secondaryText, isEmpty);
      expect(locked.startMs, 2700);
      expect(locked.endMs, 4000);

      expect(merged.protectedSkipped[0].startMs, 1300);
      expect(merged.protectedSkipped[0].endMs, 2600);
      expect(merged.protectedSkipped[0].text, '人工已改的译文');
      expect(merged.protectedSkipped[1].text, isEmpty);
    });

    test('protectedIds and manualFields overlay also freeze a cue', () {
      final translation = CaptionTranslationResult(
        ok: true,
        performsModelInference: true,
        engine: 'argostranslate',
        modelId: 'translate-en_zh-1.9',
        sourceLang: 'en',
        targetLang: 'zh',
        segments: [
          CaptionTranslationSegment(
            id: 'c1',
            startMs: 0,
            endMs: 1200,
            sourceText: 'Hello, welcome to the show.',
            translatedText: '会被跳过的译文',
          ),
          CaptionTranslationSegment(
            id: 'c3',
            startMs: 2700,
            endMs: 4000,
            sourceText: 'See you next time.',
            translatedText: '下次见。',
          ),
        ],
      );
      final original = sampleTrack();
      final merged = const CaptionTranslationMerger().merge(
        track: original,
        translation: translation,
        protectedIds: const {'c1'},
        manualFieldsById: const {
          'c3': {'secondaryText'},
        },
      );
      expect(merged.updatedCount, 0);
      expect(merged.skippedProtectedCount, 2);
      expect(merged.track.cues[0].secondaryText, isEmpty);
      expect(merged.track.cues[0].startMs, 0);
      expect(merged.track.cues[0].endMs, 1200);
      expect(merged.track.cues[2].secondaryText, isEmpty);
      expect(merged.protectedSkipped.map((s) => s.reason).toList(), [
        'protectedIds',
        'manualFields overlay',
      ]);
    });
  });
}
