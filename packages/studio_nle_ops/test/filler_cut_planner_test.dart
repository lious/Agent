import 'dart:convert';

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  final map = jsonDecode(encoded) as Map;
  expect(map.keys.toList(), keys, reason: 'top-level key order of $encoded');
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectCanonicalRoundTrip<T>(
  T value,
  String encoded,
  List<String> keys,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) toCanonical,
) {
  expectKeyOrder(encoded, keys);
  final restored = fromJson(decodeMap(encoded));
  expect(restored, value);
  expect(toCanonical(restored), encoded);
  expect(toCanonical(value), encoded);
}

FillerCutWordTimestamp w({
  required int i,
  required String text,
  required int start,
  required int end,
  bool userEdited = false,
  bool locked = false,
}) {
  return FillerCutWordTimestamp(
    wordIndex: i,
    text: text,
    startMs: start,
    endMs: end,
    userEdited: userEdited,
    locked: locked,
  );
}

FillerCutConfig tightZeroPad() => FillerCutConfig.podcastTight().copyWith(
  padBeforeMs: 0,
  padAfterMs: 0,
  minKeepDurationMs: 0,
  minFillerDurationMs: 0,
  sentenceStartProtect: false,
  clearPreset: true,
);

FillerCutOutcome planWords(
  List<FillerCutWordTimestamp> words, {
  FillerCutConfig? config,
  int sourceDurationMs = 8000,
  List<String> extraLexicon = const [],
}) {
  const planner = FillerCutPlanner();
  return planner.plan(
    config: config ?? tightZeroPad(),
    sourceDurationMs: sourceDurationMs,
    words: words,
    extraLexicon: extraLexicon,
  );
}

FillerCutPlan mustPlan(
  List<FillerCutWordTimestamp> words, {
  FillerCutConfig? config,
  int sourceDurationMs = 8000,
  List<String> extraLexicon = const [],
}) {
  final outcome = planWords(
    words,
    config: config,
    sourceDurationMs: sourceDurationMs,
    extraLexicon: extraLexicon,
  );
  expect(outcome.isOk, isTrue, reason: '${outcome.errorCode}: ${outcome.errorMessage}');
  return outcome.plan!;
}

void main() {
  group('FillerCutConfig presets', () {
    test('exposes three bilingual grades with distinguishable values', () {
      expect(FillerCutPreset.catalog, hasLength(3));
      expect(FillerCutPreset.podcastTight.id, 'podcast_tight');
      expect(FillerCutPreset.podcastTight.nameEn, 'Podcast Tight');
      expect(FillerCutPreset.podcastTight.nameZh, '播客紧凑切除');
      expect(FillerCutPreset.interviewSafe.id, 'interview_safe');
      expect(FillerCutPreset.interviewSafe.nameEn, 'Interview Safe');
      expect(FillerCutPreset.interviewSafe.nameZh, '访谈稳妥切除');
      expect(FillerCutPreset.presentationClear.id, 'presentation_clear');
      expect(FillerCutPreset.presentationClear.nameEn, 'Presentation Clear');
      expect(FillerCutPreset.presentationClear.nameZh, '演讲清晰切除');

      final presets = FillerCutConfig.builtInPresets;
      expect(presets, hasLength(3));
      final tight = FillerCutConfig.podcastTight();
      final interview = FillerCutConfig.interviewSafe();
      final presentation = FillerCutConfig.presentationClear();
      expect(tight, FillerCutConfig.forPreset(FillerCutPreset.podcastTight));
      expect(interview, FillerCutConfig.byId('interview_safe'));
      expect(presentation.id, 'presentation_clear');

      expect(tight.padBeforeMs, lessThan(interview.padBeforeMs));
      expect(tight.padAfterMs, lessThan(interview.padAfterMs));
      expect(tight.minKeepDurationMs, lessThan(interview.minKeepDurationMs));
      expect(tight.sentenceStartProtect, isFalse);
      expect(interview.sentenceStartProtect, isTrue);
      expect(presentation.sentenceStartProtect, isTrue);
      expect(presentation.padBeforeMs, lessThan(interview.padBeforeMs));
      expect(presentation.minKeepDurationMs, lessThan(interview.minKeepDurationMs));
      expect(tight.minFillerDurationMs, lessThan(presentation.minFillerDurationMs));
      expect(
        presentation.minFillerDurationMs,
        lessThan(interview.minFillerDurationMs),
      );
    });

    test('rejects illegal parameters and supports copyWith / JSON round-trip', () {
      expect(() => FillerCutConfig.podcastTight().copyWith(padBeforeMs: -1), throwsArgumentError);
      expect(() => FillerCutConfig.podcastTight().copyWith(padAfterMs: -8), throwsArgumentError);
      expect(
        () => FillerCutConfig.podcastTight().copyWith(minKeepDurationMs: -2),
        throwsArgumentError,
      );
      expect(
        () => FillerCutConfig.podcastTight().copyWith(minFillerDurationMs: -3),
        throwsArgumentError,
      );
      expect(() => FillerCutConfig.podcastTight().copyWith(fps: 12), throwsArgumentError);
      expect(() => FillerCutConfig.podcastTight().copyWith(id: ''), throwsArgumentError);
      expect(() => FillerCutPreset.fromId('not_a_preset'), throwsArgumentError);

      final ntsc = FillerCutConfig.presentationClear().copyWith(fps: 24000 / 1001);
      expect(ntsc.fps, 23.976);

      final original = FillerCutConfig.interviewSafe();
      expectCanonicalRoundTrip(
        original,
        original.toCanonicalJson(),
        FillerCutConfig.jsonKeys,
        FillerCutConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final custom = original.copyWith(
        padBeforeMs: 12,
        clearPreset: true,
        fps: 24,
      );
      expect(custom.preset, isNull);
      expectCanonicalRoundTrip(
        custom,
        custom.toCanonicalJson(),
        FillerCutConfig.jsonKeys,
        FillerCutConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });
  });

  group('word-timestamp validation', () {
    test('null or empty word lists return FILLER_CUT_MISSING_WORD_TIMESTAMPS', () {
      const planner = FillerCutPlanner();
      final config = tightZeroPad();
      final missing = planner.plan(config: config, sourceDurationMs: 8000);
      expect(missing.isOk, isFalse);
      expect(missing.errorCode, FillerCutCodes.missingWordTimestamps);
      expect(missing.plan, isNull);
      expect(missing.errorMessage, contains('not be invented'));

      final empty = planner.plan(
        config: config,
        sourceDurationMs: 8000,
        words: const [],
      );
      expect(empty.errorCode, FillerCutCodes.missingWordTimestamps);
      expectCanonicalRoundTrip(
        empty,
        empty.toCanonicalJson(),
        FillerCutOutcome.jsonKeys,
        FillerCutOutcome.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });

    test('rejects reversed, non-monotonic, empty, and duplicate words', () {
      expect(
        planWords([
          w(i: 0, text: 'hello', start: 0, end: 400),
          w(i: 1, text: 'um', start: 200, end: 500),
        ]).errorCode,
        FillerCutCodes.invalidWordTimestamps,
      );
      expect(
        planWords([
          w(i: 0, text: 'hello', start: 0, end: 400),
          w(i: 1, text: 'um', start: 0, end: 200),
        ]).errorCode,
        FillerCutCodes.invalidWordTimestamps,
      );
      expect(
        planWords([w(i: 0, text: '   ...  ', start: 0, end: 400)]).errorCode,
        FillerCutCodes.invalidWordText,
      );
      expect(
        planWords([
          w(i: 0, text: 'hello', start: 0, end: 400),
          w(i: 0, text: 'um', start: 400, end: 600),
        ]).errorCode,
        FillerCutCodes.invalidWordIndex,
      );
      expect(
        planWords([
          w(i: 0, text: 'hello', start: 0, end: 400),
          w(i: 1, text: 'um', start: 9000, end: 9400),
        ], sourceDurationMs: 8000).errorCode,
        FillerCutCodes.invalidWordTimestamps,
      );
      const planner = FillerCutPlanner();
      expect(
        planner
            .plan(config: tightZeroPad(), sourceDurationMs: 0, words: [
              w(i: 0, text: 'um', start: 0, end: 200),
            ])
            .errorCode,
        FillerCutCodes.invalidSourceDuration,
      );
      expect(
        () => FillerCutWordTimestamp(
          wordIndex: 0,
          text: 'um',
          startMs: 400,
          endMs: 200,
        ),
        throwsArgumentError,
      );
    });
  });

  group('lexicon matching', () {
    test('hits default English words and phrases case-insensitively', () {
      final plan = mustPlan([
        w(i: 0, text: 'Today', start: 0, end: 400),
        w(i: 1, text: 'UM,', start: 400, end: 700),
        w(i: 2, text: 'we', start: 700, end: 900),
        w(i: 3, text: 'You', start: 2000, end: 2300),
        w(i: 4, text: 'know', start: 2300, end: 2700),
        w(i: 5, text: 'tried', start: 2700, end: 3100),
        w(i: 6, text: 'sort', start: 4000, end: 4300),
        w(i: 7, text: 'of', start: 4300, end: 4500),
        w(i: 8, text: 'I', start: 5000, end: 5200),
        w(i: 9, text: 'mean', start: 5200, end: 5500),
        w(i: 10, text: 'kind', start: 6000, end: 6300),
        w(i: 11, text: 'of', start: 6300, end: 6500),
        w(i: 12, text: 'er', start: 7000, end: 7200),
        w(i: 13, text: 'ah', start: 7400, end: 7600),
        w(i: 14, text: 'ok', start: 7700, end: 8000),
      ]);
      expect(
        plan.cuts.map((c) => c.matchedLexeme).toList(),
        ['um', 'you know', 'sort of', 'i mean', 'kind of', 'er', 'ah'],
      );
      expect(plan.cuts[1].startMs, 2000);
      expect(plan.cuts[1].endMs, 2700);
      expect(plan.cuts[1].wordIndexes, [3, 4]);
    });

    test('hits default Chinese words and split phrases', () {
      final plan = mustPlan([
        w(i: 0, text: '今天', start: 0, end: 400),
        w(i: 1, text: '嗯', start: 400, end: 700),
        w(i: 2, text: '我们', start: 700, end: 1100),
        w(i: 3, text: '那个', start: 2000, end: 2400),
        w(i: 4, text: '方案', start: 2400, end: 2800),
        w(i: 5, text: '就', start: 4000, end: 4200),
        w(i: 6, text: '是', start: 4200, end: 4400),
        w(i: 7, text: '说', start: 4400, end: 4700),
        w(i: 8, text: '啊', start: 6000, end: 6300),
        w(i: 9, text: '可以', start: 6400, end: 7000),
      ]);
      expect(
        plan.cuts.map((c) => '${c.matchedLexeme}:${c.startMs}-${c.endMs}').toList(),
        ['嗯:400-700', '那个:2000-2400', '就 是 说:4000-4700', '啊:6000-6300'],
      );
    });

    test('appends a custom lexicon phrase and uses it deterministically', () {
      final without = mustPlan([
        w(i: 0, text: 'hello', start: 0, end: 400),
        w(i: 1, text: 'basically', start: 400, end: 900),
        w(i: 2, text: 'right', start: 900, end: 1200),
      ]);
      expect(without.cuts, isEmpty);

      final withExtra = mustPlan([
        w(i: 0, text: 'hello', start: 0, end: 400),
        w(i: 1, text: 'Basically', start: 400, end: 900),
        w(i: 2, text: 'right?', start: 900, end: 1200),
      ], extraLexicon: const ['basically']);
      expect(withExtra.cuts, hasLength(1));
      expect(withExtra.cuts.single.matchedLexeme, 'basically');
      expect(withExtra.cuts.single.startMs, 400);
      expect(withExtra.cuts.single.endMs, 900);
    });
  });

  group('protections and disambiguation', () {
    test('does not cut userEdited or locked fillers and lists them in suppressed', () {
      final plan = mustPlan([
        w(i: 0, text: 'hello', start: 0, end: 400),
        w(i: 1, text: 'um', start: 400, end: 700, userEdited: true),
        w(i: 2, text: 'there', start: 700, end: 1100),
        w(i: 3, text: 'uh', start: 2000, end: 2300, locked: true),
        w(i: 4, text: 'thanks', start: 2300, end: 2800),
        w(i: 5, text: 'um', start: 4000, end: 4300),
      ]);
      expect(plan.cuts, hasLength(1));
      expect(plan.cuts.single.matchedLexeme, 'um');
      expect(plan.cuts.single.startMs, 4000);
      expect(plan.suppressed, hasLength(2));
      expect(
        plan.suppressed.map((s) => '${s.matchedLexeme}:${s.reason}').toList(),
        ['um:user_edited', 'uh:locked'],
      );
      expect(plan.keptWords, containsAll([1, 3]));
    });

    test('sentence-start protection keeps leading fillers when enabled', () {
      final words = [
        w(i: 0, text: 'Um', start: 0, end: 300),
        w(i: 1, text: 'today', start: 300, end: 700),
        w(i: 2, text: 'we', start: 800, end: 1000),
        w(i: 3, text: 'stopped.', start: 1000, end: 1500),
        w(i: 4, text: 'uh', start: 1500, end: 1800),
        w(i: 5, text: 'midway', start: 1900, end: 2400),
        w(i: 6, text: 'and', start: 2400, end: 2600),
        w(i: 7, text: 'um', start: 2700, end: 3000),
      ];
      final protected = mustPlan(
        words,
        config: FillerCutConfig.interviewSafe().copyWith(
          padBeforeMs: 0,
          padAfterMs: 0,
          minKeepDurationMs: 0,
          minFillerDurationMs: 0,
        ),
        sourceDurationMs: 5000,
      );
      expect(
        protected.suppressed.map((s) => '${s.matchedLexeme}:${s.reason}').toList(),
        containsAll(['um:sentence_start_protect', 'uh:sentence_start_protect']),
      );
      expect(protected.cuts.map((c) => c.startMs).toList(), [2700]);

      final aggressive = mustPlan(
        words,
        config: tightZeroPad(),
        sourceDurationMs: 5000,
      );
      expect(aggressive.cuts.map((c) => c.matchedLexeme).toList(), ['um', 'uh', 'um']);
    });

    test('pads clamp to the neighbour boundary and do not swallow word cores', () {
      final plan = mustPlan(
        [
          w(i: 0, text: 'hello', start: 0, end: 400),
          w(i: 1, text: 'um', start: 500, end: 800),
          w(i: 2, text: 'world', start: 900, end: 1300),
        ],
        config: tightZeroPad().copyWith(padBeforeMs: 400, padAfterMs: 400),
        sourceDurationMs: 2000,
      );
      expect(plan.cuts, hasLength(1));
      // Gap before is 100 ms (400-500) and after is 100 ms (800-900),
      // so a 400 ms pad is clamped to the neighbour boundaries.
      expect(plan.cuts.single.startMs, 400);
      expect(plan.cuts.single.endMs, 900);
      expect(plan.keptWords, containsAll([0, 2]));
    });

    test('absorbs a leftover keep shorter than minKeepDurationMs', () {
      final plan = mustPlan(
        [
          w(i: 0, text: 'hello', start: 0, end: 400),
          w(i: 1, text: 'um', start: 400, end: 700),
          w(i: 2, text: 'I', start: 700, end: 760),
          w(i: 3, text: 'uh', start: 760, end: 1100),
          w(i: 4, text: 'thanks', start: 1100, end: 1600),
        ],
        config: tightZeroPad().copyWith(minKeepDurationMs: 200),
        sourceDurationMs: 2000,
      );
      expect(plan.cuts, hasLength(1));
      expect(plan.cuts.single.startMs, 400);
      expect(plan.cuts.single.endMs, 1100);
      expect(plan.remainingDurationMs, 2000 - 700);
      expect(plan.keptWords, isNot(contains(2)));
    });

    test('keeps lexical like and cuts hesitant like', () {
      final plan = mustPlan([
        w(i: 0, text: 'I', start: 0, end: 200),
        w(i: 1, text: 'like', start: 200, end: 400),
        w(i: 2, text: 'a', start: 400, end: 500),
        w(i: 3, text: 'plan', start: 500, end: 900),
        w(i: 4, text: 'and', start: 2000, end: 2300),
        w(i: 5, text: 'like', start: 2600, end: 2900),
        w(i: 6, text: 'we', start: 3200, end: 3400),
        w(i: 7, text: 'went', start: 3400, end: 3800),
      ]);
      expect(plan.cuts, hasLength(1));
      expect(plan.cuts.single.matchedLexeme, 'like');
      expect(plan.cuts.single.startMs, 2600);
      expect(plan.cuts.single.endMs, 2900);
      expect(
        plan.suppressed.where((s) => s.reason == FillerCutReasons.lexicalLike),
        hasLength(1),
      );
      expect(plan.suppressed.single.wordIndexes, [1]);
      expect(plan.keptWords, contains(1));
      expect(plan.keptWords, isNot(contains(5)));
    });
  });

  group('plan, ffmpeg, and JSON', () {
    test('emits frame-aligned trim/concat commands and a copy no-op', () {
      final withCuts = mustPlan([
        w(i: 0, text: 'hello', start: 0, end: 1000),
        w(i: 1, text: 'um', start: 2000, end: 2400),
        w(i: 2, text: 'world', start: 3000, end: 4000),
      ], sourceDurationMs: 5000);
      expect(withCuts.remainingDurationMs, 5000 - 400);
      expect(withCuts.keptSegments.map((s) => '${s.startMs}-${s.endMs}').toList(), [
        '0-2000',
        '2400-5000',
      ]);
      expect(withCuts.ffmpegCutCommands, hasLength(1));
      final command = withCuts.ffmpegCutCommands.single;
      expect(command.filterComplex, contains('trim=start=0.000:end=2.000'));
      expect(command.filterComplex, contains('trim=start=2.400:end=5.000'));
      expect(command.filterComplex, contains('atrim=start=0.000:end=2.000'));
      expect(command.filterComplex, contains('concat=n=2:v=1:a=1[vout][aout]'));
      expect(command.args, containsAll(['-filter_complex', command.filterComplex]));
      expect(command.args.first, '-hide_banner');
      expect(command.args.contains('INPUT'), isTrue);
      expect(command.args.last, 'OUTPUT');

      final noHit = mustPlan([
        w(i: 0, text: 'hello', start: 0, end: 1000),
        w(i: 1, text: 'world', start: 1000, end: 2000),
      ], sourceDurationMs: 2000);
      expect(noHit.cuts, isEmpty);
      expect(noHit.remainingDurationMs, 2000);
      expect(noHit.ffmpegCutCommands.single.filterComplex, isEmpty);
      expect(noHit.ffmpegCutCommands.single.args, containsAll(['-c', 'copy']));
    });

    test('all plan models round-trip with byte-identical canonical JSON', () {
      final plan = mustPlan([
        w(i: 0, text: 'Um', start: 0, end: 300),
        w(i: 1, text: 'today', start: 300, end: 800),
        w(i: 2, text: 'um', start: 2000, end: 2300, locked: true),
        w(i: 3, text: 'I', start: 2400, end: 2500),
        w(i: 4, text: 'like', start: 2500, end: 2700),
        w(i: 5, text: 'this', start: 2700, end: 3000),
        w(i: 6, text: '嗯', start: 3100, end: 3400),
      ], config: FillerCutConfig.presentationClear());

      expectCanonicalRoundTrip(
        plan.cuts.first,
        plan.cuts.first.toCanonicalJson(),
        FillerRippleCutInterval.jsonKeys,
        FillerRippleCutInterval.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.keptSegments.first,
        plan.keptSegments.first.toCanonicalJson(),
        FillerKeptSegment.jsonKeys,
        FillerKeptSegment.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.ffmpegCutCommands.first,
        plan.ffmpegCutCommands.first.toCanonicalJson(),
        FillerCutFfmpegCommand.jsonKeys,
        FillerCutFfmpegCommand.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final word = w(i: 9, text: 'hello', start: 0, end: 200, userEdited: true);
      expectCanonicalRoundTrip(
        word,
        word.toCanonicalJson(),
        FillerCutWordTimestamp.jsonKeys,
        FillerCutWordTimestamp.fromJson,
        (value) => value.toCanonicalJson(),
      );
      if (plan.suppressed.isNotEmpty) {
        expectCanonicalRoundTrip(
          plan.suppressed.first,
          plan.suppressed.first.toCanonicalJson(),
          FillerCutSuppressedHit.jsonKeys,
          FillerCutSuppressedHit.fromJson,
          (value) => value.toCanonicalJson(),
        );
      }
      expectCanonicalRoundTrip(
        plan,
        plan.toCanonicalJson(),
        FillerCutPlan.jsonKeys,
        FillerCutPlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final outcome = FillerCutOutcome.ok(plan);
      expectCanonicalRoundTrip(
        outcome,
        outcome.toCanonicalJson(),
        FillerCutOutcome.jsonKeys,
        FillerCutOutcome.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });
  });
}
