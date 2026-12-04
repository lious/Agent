import 'dart:convert';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  var previous = -1;
  for (final key in keys) {
    final token = '"$key"';
    final index = encoded.indexOf(token);
    expect(index, greaterThan(-1), reason: 'missing key $key in $encoded');
    expect(index, greaterThan(previous), reason: 'key order broke at $key');
    previous = index;
  }
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectCanonicalRoundTrip<T>(
  T value,
  String Function(T value) encode,
  T Function(Map<String, Object?> json) decode,
  List<String> keys,
) {
  final first = encode(value);
  expectKeyOrder(first, keys);
  final restored = decode(decodeMap(first));
  expect(restored, value);
  expect(encode(restored), first);
}

void expectFilterArgs(String stage, String name, List<String> keys) {
  expect(stage.startsWith('$name='), isTrue, reason: stage);
  final args = stage.substring('$name='.length).split(':');
  expect(args, hasLength(keys.length), reason: stage);
  for (var i = 0; i < keys.length; i++) {
    expect(
      args[i].startsWith('${keys[i]}='),
      isTrue,
      reason: 'expected key ${keys[i]} at position $i in $stage',
    );
  }
}

bool hasWarning(DubConformPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

void main() {
  const planner = DubConformPlanner();

  group('DubConformPreset catalog', () {
    test('exposes four stable snake_case presets with documented rates', () {
      expect(DubConformPresetId.catalog, hasLength(4));
      expect(DubConformPresetId.catalog.map((id) => id.id).toList(), [
        'interview_vo',
        'documentary_narration',
        'drama_lip_sync_safe',
        'podcast_insert',
      ]);
      expect(DubConformPreset.catalog, hasLength(4));

      final interview = DubConformPreset.interviewVo;
      expect(interview.nameZh, '访谈配音');
      expect(interview.nameEn, 'Interview VO');
      expect(interview.minRate, 0.80);
      expect(interview.maxRate, 1.25);
      expect(interview.preferLandingPoints, isTrue);
      expect(interview.durationToleranceSec, 0.050);
      expect(interview.maxChainLength, 8);

      final documentary = DubConformPreset.documentaryNarration;
      expect(documentary.nameEn, 'Documentary Narration');
      expect(documentary.minRate, 0.85);
      expect(documentary.maxRate, 1.20);
      expect(documentary.durationToleranceSec, 0.040);
      expect(documentary.preferLandingPoints, isTrue);

      final drama = DubConformPreset.dramaLipSyncSafe;
      expect(drama.nameEn, 'Drama Lip-Sync Safe');
      expect(drama.minRate, 0.92);
      expect(drama.maxRate, 1.08);
      expect(drama.durationToleranceSec, 0.020);
      expect(drama.preferLandingPoints, isTrue);

      final podcast = DubConformPreset.podcastInsert;
      expect(podcast.nameEn, 'Podcast Insert');
      expect(podcast.minRate, 0.75);
      expect(podcast.maxRate, 1.35);
      expect(podcast.durationToleranceSec, 0.080);
      expect(podcast.preferLandingPoints, isTrue);

      for (final preset in DubConformPreset.catalog) {
        expect(DubConformPreset.byId(preset.id), preset);
        expect(DubConformPreset.fromId(preset.id.id), preset);
        expect(preset.minRate, lessThan(preset.maxRate));
        expect(preset.minRate, greaterThanOrEqualTo(dubConformRateAbsMin));
        expect(preset.maxRate, lessThanOrEqualTo(dubConformRateAbsMax));
        expect(preset.maxChainLength, dubConformDefaultMaxChainLength);
      }
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => DubConformPresetId.fromId('interview-vo'),
        throwsArgumentError,
      );
      expect(
        () => DubConformPreset.fromId('not-a-preset'),
        throwsArgumentError,
      );
    });

    test('rejects out-of-range and mismatched preset fields', () {
      expect(
        () => DubConformPreset(
          id: DubConformPresetId.interviewVo,
          minRate: 1.5,
          maxRate: 1.25,
          preferLandingPoints: true,
          durationToleranceSec: 0.05,
          maxChainLength: 8,
        ),
        throwsArgumentError,
      );
      expect(
        () => DubConformPreset(
          id: DubConformPresetId.interviewVo,
          minRate: 0.80,
          maxRate: 1.25,
          preferLandingPoints: true,
          durationToleranceSec: 0.05,
          maxChainLength: 32,
        ),
        throwsArgumentError,
      );
      expect(
        () => DubConformPreset.fromJson({
          'id': 'interview_vo',
          'nameZh': 'wrong',
          'nameEn': 'Interview VO',
          'minRate': 0.80,
          'maxRate': 1.25,
          'preferLandingPoints': true,
          'durationToleranceSec': 0.050,
          'maxChainLength': 8,
        }),
        throwsArgumentError,
      );
    });
  });

  group('input guardrails and missing structure', () {
    test('rejects non-finite or non-positive durations and bad overrides', () {
      expect(
        () => DubConformInput(measuredDurationSec: -1, targetDurationSec: 4),
        throwsArgumentError,
      );
      expect(
        () => DubConformInput(
          measuredDurationSec: double.nan,
          targetDurationSec: 4,
        ),
        throwsArgumentError,
      );
      expect(
        () => DubConformInput(
          measuredDurationSec: 5,
          targetDurationSec: 4,
          minRate: 2,
          maxRate: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => DubConformInput(
          cues: [
            DubConformCue(id: 'a', sourceDurationSec: 1, targetDurationSec: 1),
            DubConformCue(id: 'a', sourceDurationSec: 1, targetDurationSec: 1),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => DubConformCue(
          id: 'bad',
          sourceStartSec: 2,
          sourceEndSec: 1,
          targetDurationSec: 1,
        ),
        throwsArgumentError,
      );
    });

    test('refuses a whole-segment plan when durations are missing', () {
      final missingMeasured = planner.plan(
        input: DubConformInput(targetDurationSec: 4.0),
        presetId: DubConformPresetId.interviewVo,
      );
      expect(missingMeasured.canConform, isFalse);
      expect(missingMeasured.filterGraph, isEmpty);
      expect(missingMeasured.segments, isEmpty);
      expect(
        hasWarning(
          missingMeasured,
          DubConformWarning.missingMeasuredDurationCode,
        ),
        isTrue,
      );

      final missingTarget = planner.plan(
        input: DubConformInput(measuredDurationSec: 5.0),
        presetId: DubConformPresetId.interviewVo,
      );
      expect(missingTarget.canConform, isFalse);
      expect(missingTarget.filterGraph, isEmpty);
      expect(
        hasWarning(missingTarget, DubConformWarning.missingTargetDurationCode),
        isTrue,
      );

      final missingBoth = planner.plan(input: DubConformInput());
      expect(missingBoth.canConform, isFalse);
      expect(
        hasWarning(missingBoth, DubConformWarning.missingMeasuredDurationCode),
        isTrue,
      );
      expect(
        hasWarning(missingBoth, DubConformWarning.missingTargetDurationCode),
        isTrue,
      );
    });

    test('refuses incomplete cues and does not invent ASR timings', () {
      final plan = planner.plan(
        input: DubConformInput(
          cues: [
            DubConformCue(id: 'open', sourceDurationSec: 2.0),
            DubConformCue(id: 'close', targetDurationSec: 1.5),
          ],
        ),
        presetId: DubConformPresetId.podcastInsert,
      );
      expect(plan.canConform, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.segments, isEmpty);
      expect(hasWarning(plan, DubConformWarning.cueIncompleteCode), isTrue);
      expect(
        hasWarning(plan, DubConformWarning.missingMeasuredDurationCode),
        isFalse,
      );
    });
  });

  group('whole-segment conform', () {
    test('squeezes a long VO into a shorter picture window', () {
      final plan = planner.plan(
        input: DubConformInput(
          measuredDurationSec: 5.0,
          targetDurationSec: 4.0,
        ),
        presetId: DubConformPresetId.interviewVo,
      );
      expect(plan.canConform, isTrue);
      expect(plan.rateClamped, isFalse);
      expect(plan.requiredRate, 1.25);
      expect(plan.appliedRate, 1.25);
      expect(plan.expectedOutputDurationSec, 4.0);
      expect(plan.remainderSec, 0.0);
      expect(plan.filter.usesFilterComplex, isFalse);
      expect(plan.filterGraph, 'atempo=1.25');
      expect(plan.filter.atempoFactors, [1.25]);
      expect(plan.segments, hasLength(1));
      expect(plan.segments.single.id, 'whole');
      expect(
        hasWarning(plan, DubConformWarning.rateExceedsLimitsCode),
        isFalse,
      );
    });

    test('stretches a short VO into a longer picture window', () {
      final plan = planner.plan(
        input: DubConformInput(
          measuredDurationSec: 4.0,
          targetDurationSec: 5.0,
        ),
        presetId: DubConformPresetId.interviewVo,
      );
      expect(plan.canConform, isTrue);
      expect(plan.requiredRate, 0.8);
      expect(plan.appliedRate, 0.8);
      expect(plan.expectedOutputDurationSec, 5.0);
      expect(plan.remainderSec, 0.0);
      expect(plan.filterGraph, 'atempo=0.8');
      expect(plan.rateClamped, isFalse);
    });

    test(
      'still emits an exact rate when already inside the tolerance window',
      () {
        final plan = planner.plan(
          input: DubConformInput(
            measuredDurationSec: 4.02,
            targetDurationSec: 4.0,
          ),
          presetId: DubConformPresetId.interviewVo,
        );
        expect(plan.canConform, isTrue);
        expect(hasWarning(plan, DubConformWarning.alreadyInWindowCode), isTrue);
        expect(plan.requiredRate, closeTo(4.02 / 4.0, 1e-8));
        expect(plan.appliedRate, plan.requiredRate);
        expect(plan.filterGraph, startsWith('atempo='));
        expect(plan.filterGraph, isNot(contains('atrim=')));
      },
    );

    test('clamps an illegal rate, records remainder, and does not crop', () {
      final plan = planner.plan(
        input: DubConformInput(
          measuredDurationSec: 5.0,
          targetDurationSec: 4.0,
        ),
        presetId: DubConformPresetId.dramaLipSyncSafe,
      );
      expect(plan.canConform, isTrue);
      expect(plan.rateClamped, isTrue);
      expect(plan.requiredRate, 1.25);
      expect(plan.appliedRate, 1.08);
      expect(plan.expectedOutputDurationSec, closeTo(5.0 / 1.08, 1e-8));
      expect(plan.remainderSec, closeTo(5.0 / 1.08 - 4.0, 1e-8));
      expect(plan.remainderSec, greaterThan(0.5));
      expect(hasWarning(plan, DubConformWarning.rateExceedsLimitsCode), isTrue);
      expect(hasWarning(plan, DubConformWarning.landingMissedCode), isTrue);
      expect(plan.filterGraph, 'atempo=1.08');
      expect(plan.filterGraph, isNot(contains('atrim=')));
      expect(plan.filterGraph, isNot(contains('apad=')));
    });

    test('unity rate compiles to anull', () {
      final plan = planner.plan(
        input: DubConformInput(
          measuredDurationSec: 4.0,
          targetDurationSec: 4.0,
        ),
        presetId: DubConformPresetId.documentaryNarration,
      );
      expect(plan.appliedRate, 1.0);
      expect(plan.filterGraph, 'anull');
      expect(plan.filter.atempoFactors, isEmpty);
      expect(hasWarning(plan, DubConformWarning.alreadyInWindowCode), isTrue);
    });
  });

  group('segmented cue landing-point preservation', () {
    test(
      'keeps later cue ends on target instead of applying a global rate',
      () {
        final input = DubConformInput(
          cues: [
            DubConformCue(
              id: 'one',
              sourceStartSec: 0,
              sourceEndSec: 2.0,
              targetStartSec: 0,
              targetEndSec: 2.0,
            ),
            DubConformCue(
              id: 'two',
              sourceStartSec: 2.0,
              sourceEndSec: 4.0,
              targetStartSec: 2.0,
              targetEndSec: 3.6,
            ),
          ],
        );
        final landing = planner.plan(
          input: input,
          presetId: DubConformPresetId.interviewVo,
        );
        expect(landing.canConform, isTrue);
        expect(landing.segments, hasLength(2));
        expect(landing.segments[0].appliedRate, 1.0);
        expect(landing.segments[0].plannedEndSec, 2.0);
        expect(landing.segments[1].appliedRate, 1.25);
        expect(landing.segments[1].plannedEndSec, 3.6);
        expect(
          hasWarning(landing, DubConformWarning.landingMissedCode),
          isFalse,
        );
        expect(landing.filter.usesFilterComplex, isTrue);
        expect(landing.filterGraph, contains('asplit=outputs=2'));
        expect(landing.filterGraph, contains('concat=n=2:v=0:a=1'));

        final drifted = planner.plan(
          input: DubConformInput(preferLandingPoints: false, cues: input.cues),
          presetId: DubConformPresetId.interviewVo,
        );
        expect(drifted.appliedRate, closeTo(4.0 / 3.6, 1e-8));
        expect(drifted.segments[0].appliedRate, closeTo(4.0 / 3.6, 1e-8));
        expect(drifted.segments[0].plannedEndSec, isNot(2.0));
        expect(
          (drifted.segments[0].plannedEndSec! - 2.0).abs(),
          greaterThan(DubConformPreset.interviewVo.durationToleranceSec),
        );
        expect(
          hasWarning(drifted, DubConformWarning.landingMissedCode),
          isTrue,
        );
      },
    );

    test(
      'a clamped early cue does not crop dialogue to save later landings',
      () {
        final plan = planner.plan(
          input: DubConformInput(
            minRate: 0.8,
            maxRate: 1.1,
            cues: [
              DubConformCue(
                id: 'early',
                sourceDurationSec: 3.0,
                targetDurationSec: 2.0,
                targetStartSec: 0,
                targetEndSec: 2.0,
              ),
              DubConformCue(
                id: 'late',
                sourceDurationSec: 2.0,
                targetDurationSec: 2.0,
                targetStartSec: 2.0,
                targetEndSec: 4.0,
              ),
            ],
          ),
          presetId: DubConformPresetId.interviewVo,
        );
        expect(plan.canConform, isTrue);
        expect(plan.segments[0].rateClamped, isTrue);
        expect(plan.segments[0].appliedRate, 1.1);
        expect(
          plan.segments[0].expectedOutputDurationSec,
          closeTo(3.0 / 1.1, 1e-8),
        );
        expect(plan.segments[0].remainderSec, greaterThan(0.5));
        expect(plan.filterGraph, isNot(contains('atrim=start=0:end=2.0')));
        // The first source window is the full 3 s of dialogue, not cropped.
        expect(plan.segments[0].sourceDurationSec, 3.0);
        expect(plan.segments[1].plannedStartSec, greaterThan(2.0));
        expect(
          hasWarning(plan, DubConformWarning.rateExceedsLimitsCode),
          isTrue,
        );
        expect(hasWarning(plan, DubConformWarning.landingMissedCode), isTrue);
      },
    );
  });

  group('atempo stage splitting', () {
    test('splits factors outside 0.5-2.0 and keeps the product', () {
      expect(DubConformAtempo.split(0.25), [0.5, 0.5]);
      expect(DubConformAtempo.product(DubConformAtempo.split(0.25)), 0.25);
      expect(DubConformAtempo.compile(0.25), 'atempo=0.5,atempo=0.5');

      expect(DubConformAtempo.split(4.0), [2.0, 2.0]);
      expect(DubConformAtempo.product(DubConformAtempo.split(4.0)), 4.0);
      expect(DubConformAtempo.compile(4.0), 'atempo=2.0,atempo=2.0');

      expect(DubConformAtempo.split(0.8), [0.8]);
      expect(DubConformAtempo.compile(0.8), 'atempo=0.8');
      expect(DubConformAtempo.split(1.0), isEmpty);
      expect(DubConformAtempo.compile(1.0), 'anull');

      expect(DubConformAtempo.split(8.0), [2.0, 2.0, 2.0]);
      expect(
        (DubConformAtempo.product(DubConformAtempo.split(0.125)) - 0.125).abs(),
        lessThan(DubConformAtempo.productTolerance),
      );
    });

    test(
      'planner honors caller overrides that require a multi-stage chain',
      () {
        final slow = planner.plan(
          input: DubConformInput(
            measuredDurationSec: 1.0,
            targetDurationSec: 4.0,
            minRate: 0.25,
            maxRate: 4.0,
          ),
          presetId: DubConformPresetId.podcastInsert,
        );
        expect(slow.canConform, isTrue);
        expect(slow.appliedRate, 0.25);
        expect(slow.filterGraph, 'atempo=0.5,atempo=0.5');
        expect(slow.expectedOutputDurationSec, 4.0);

        final fast = planner.plan(
          input: DubConformInput(
            measuredDurationSec: 8.0,
            targetDurationSec: 2.0,
            minRate: 0.25,
            maxRate: 4.0,
          ),
          presetId: DubConformPresetId.podcastInsert,
        );
        expect(fast.appliedRate, 4.0);
        expect(fast.filterGraph, 'atempo=2.0,atempo=2.0');
        expect(fast.expectedOutputDurationSec, 2.0);
      },
    );
  });

  group('FFmpeg 7.1.5 filter shape', () {
    test('emits atrim, adelay and concat arguments in a fixed order', () {
      final plan = planner.plan(
        input: DubConformInput(
          cues: [
            DubConformCue(
              id: 'one',
              sourceStartSec: 0,
              sourceEndSec: 2.0,
              targetStartSec: 0,
              targetEndSec: 2.0,
            ),
            DubConformCue(
              id: 'two',
              sourceStartSec: 2.0,
              sourceEndSec: 3.6,
              targetStartSec: 2.0,
              targetEndSec: 4.0,
            ),
          ],
        ),
        presetId: DubConformPresetId.interviewVo,
      );
      expect(plan.filter.usesFilterComplex, isTrue);
      expect(plan.filter.outputLabel, 'out');
      final graph = plan.filterGraph;
      expect(graph, contains('[0:a]asplit=outputs=2[s0][s1];'));
      expect(graph.endsWith('concat=n=2:v=0:a=1[out]'), isTrue);
      final stages = graph.split(RegExp(r'[;,]'));
      final atrimStages = stages.where((s) => s.contains('atrim=')).toList();
      expect(atrimStages, hasLength(2));
      for (final stage in atrimStages) {
        final at = stage.substring(stage.indexOf('atrim='));
        expectFilterArgs(at, 'atrim', ['start', 'end']);
      }
      final concat = stages.last;
      expect(concat.contains('concat='), isTrue);
      expectFilterArgs(concat.substring(concat.indexOf('concat=')), 'concat', [
        'n',
        'v',
        'a',
      ]);
      expect(graph, contains('asetpts=PTS-STARTPTS'));
      expect(graph, contains('atempo=0.8'));
    });
  });

  group('canonical JSON round-trip', () {
    test('preset, warning, cue, input, filter and plan keep key order', () {
      for (final preset in DubConformPreset.catalog) {
        expectCanonicalRoundTrip(
          preset,
          (value) => value.toCanonicalJson(),
          DubConformPreset.fromJson,
          DubConformPreset.jsonKeys,
        );
      }
      expectCanonicalRoundTrip(
        DubConformWarning.rateExceedsLimits(),
        (value) => value.toCanonicalJson(),
        DubConformWarning.fromJson,
        DubConformWarning.jsonKeys,
      );
      final cue = DubConformCue(
        id: 'line',
        sourceDurationSec: 2.5,
        targetDurationSec: 2.0,
        sourceStartSec: 1.0,
        sourceEndSec: 3.5,
        targetStartSec: 4.0,
        targetEndSec: 6.0,
      );
      expectCanonicalRoundTrip(
        cue,
        (value) => value.toCanonicalJson(),
        DubConformCue.fromJson,
        DubConformCue.jsonKeys,
      );
      final input = DubConformInput(
        measuredDurationSec: 5.0,
        targetDurationSec: 4.0,
        minRate: 0.25,
        maxRate: 4.0,
        preferLandingPoints: true,
        cues: [cue],
      );
      expectCanonicalRoundTrip(
        input,
        (value) => value.toCanonicalJson(),
        DubConformInput.fromJson,
        DubConformInput.jsonKeys,
      );

      final plan = planner.plan(
        input: DubConformInput(
          measuredDurationSec: 5.0,
          targetDurationSec: 4.0,
        ),
        presetId: DubConformPresetId.dramaLipSyncSafe,
      );
      expectCanonicalRoundTrip(
        plan.filter,
        (value) => value.toCanonicalJson(),
        DubConformFilterSpec.fromJson,
        DubConformFilterSpec.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.segments.single,
        (value) => value.toCanonicalJson(),
        DubConformSegmentPlan.fromJson,
        DubConformSegmentPlan.jsonKeys,
      );
      // Nested input/segment objects reuse duration key names, so
      // top-level order is asserted on the map itself rather than
      // by searching the encoded string.
      expect(plan.toJson().keys.toList(), DubConformPlan.jsonKeys);
      final encoded = plan.toCanonicalJson();
      final restored = DubConformPlan.fromJson(decodeMap(encoded));
      expect(restored, plan);
      expect(restored.toCanonicalJson(), encoded);
    });
  });
}
