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

RoomToneSampleWindow window({
  required String id,
  required double start,
  required double end,
  double rmsDb = -45,
  double speech = 0,
  double music = 0,
  double wind = -60,
}) {
  return RoomToneSampleWindow(
    id: id,
    startSec: start,
    endSec: end,
    rmsDb: rmsDb,
    speechLikelihood: speech,
    musicLikelihood: music,
    windRumbleDb: wind,
  );
}

RoomToneInput sampleInput({
  List<RoomToneGap>? gaps,
  List<RoomToneSampleWindow>? windows,
  int sampleRateHz = 48000,
  double programDurationSec = 6,
  double? crossfadeSec,
}) {
  return RoomToneInput(
    sampleRateHz: sampleRateHz,
    programDurationSec: programDurationSec,
    crossfadeSec: crossfadeSec,
    gaps: gaps ?? [RoomToneGap(id: 'hole', startSec: 2.0, endSec: 2.8)],
    windows:
        windows ??
        [
          window(id: 'bed', start: 1.5, end: 2.0, rmsDb: -44),
          window(id: 'speech', start: 0.0, end: 1.5, rmsDb: -12, speech: 0.9),
          window(id: 'wind', start: 4.5, end: 5.5, rmsDb: -25, wind: -26),
        ],
  );
}

void main() {
  const planner = RoomTonePlanner();

  group('RoomTonePreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(RoomTonePresetId.catalog, hasLength(4));
      expect(RoomTonePresetId.catalog.map((id) => id.id).toList(), [
        'dialogue_edit',
        'interview_room',
        'podcast_booth',
        'outdoor_ambience',
      ]);
      expect(RoomTonePreset.catalog, hasLength(4));

      final dialogue = RoomTonePreset.dialogueEdit;
      expect(dialogue.nameZh, '对白剪辑填补');
      expect(dialogue.nameEn, 'Dialogue Edit');
      expect(dialogue.maxGapSec, 1.5);
      expect(dialogue.minSampleSec, 0.15);
      expect(dialogue.defaultCrossfadeSec, 0.02);
      expect(dialogue.loopCrossfadeSec, 0.02);
      expect(dialogue.minCrossfadeSec, 0.005);
      expect(dialogue.maxCrossfadeSec, 0.05);
      expect(dialogue.minSelectableRmsDb, -75.0);
      expect(dialogue.maxSelectableRmsDb, -35.0);
      expect(dialogue.maxSpeechLikelihood, 0.25);
      expect(dialogue.maxMusicLikelihood, 0.25);
      expect(dialogue.rejectWindLike, isFalse);
      expect(dialogue.fillLevelToleranceDb, 3.0);

      final interview = RoomTonePreset.interviewRoom;
      expect(interview.nameEn, 'Interview Room');
      expect(interview.maxGapSec, 4.0);
      expect(interview.minSampleSec, 0.3);
      expect(interview.defaultCrossfadeSec, 0.08);
      expect(interview.loopCrossfadeSec, 0.06);
      expect(interview.fillLevelToleranceDb, 3.0);

      final booth = RoomTonePreset.podcastBooth;
      expect(booth.nameEn, 'Podcast Booth');
      expect(booth.maxGapSec, 2.5);
      expect(booth.minSampleSec, 0.2);
      expect(booth.defaultCrossfadeSec, 0.03);
      expect(booth.loopCrossfadeSec, 0.025);
      expect(booth.maxSelectableRmsDb, -38.0);
      expect(booth.fillLevelToleranceDb, 2.5);

      final outdoor = RoomTonePreset.outdoorAmbience;
      expect(outdoor.nameEn, 'Outdoor Ambience');
      expect(outdoor.maxGapSec, 8.0);
      expect(outdoor.minSampleSec, 0.4);
      expect(outdoor.defaultCrossfadeSec, 0.12);
      expect(outdoor.loopCrossfadeSec, 0.1);
      expect(outdoor.rejectWindLike, isTrue);
      expect(outdoor.maxWindRumbleDb, -36.0);
      expect(outdoor.maxWindDominanceDb, 8.0);
      expect(outdoor.fillLevelToleranceDb, 3.0);

      for (final preset in RoomTonePreset.catalog) {
        expect(RoomTonePreset.byId(preset.id), preset);
        expect(RoomTonePreset.fromId(preset.id.id), preset);
        expect(preset.minSampleSec, lessThanOrEqualTo(preset.maxGapSec));
        expect(
          preset.defaultCrossfadeSec,
          inInclusiveRange(preset.minCrossfadeSec, preset.maxCrossfadeSec),
        );
        expect(
          preset.loopCrossfadeSec,
          inInclusiveRange(preset.minCrossfadeSec, preset.maxCrossfadeSec),
        );
      }
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => RoomTonePresetId.fromId('dialogue-edit'),
        throwsArgumentError,
      );
      expect(() => RoomTonePreset.fromId('not-a-preset'), throwsArgumentError);
    });

    test('rejects out-of-range and mismatched preset fields', () {
      expect(
        () => RoomTonePreset(
          id: RoomTonePresetId.dialogueEdit,
          maxGapSec: 0.01,
          minSampleSec: 0.15,
          defaultCrossfadeSec: 0.02,
          loopCrossfadeSec: 0.02,
          minCrossfadeSec: 0.005,
          maxCrossfadeSec: 0.05,
          minSelectableRmsDb: -75,
          maxSelectableRmsDb: -35,
          maxSpeechLikelihood: 0.25,
          maxMusicLikelihood: 0.25,
          maxWindRumbleDb: -20,
          maxWindDominanceDb: 3,
          rejectWindLike: false,
          proximityWeight: 3,
          energyWeight: 0.05,
          durationWeight: 0.2,
          fillLevelToleranceDb: 3,
        ),
        throwsArgumentError,
      );
      expect(
        () => RoomTonePreset.fromJson({
          'id': 'dialogue_edit',
          'nameZh': 'wrong',
          'nameEn': 'Dialogue Edit',
          'maxGapSec': 1.5,
          'minSampleSec': 0.15,
          'defaultCrossfadeSec': 0.02,
          'loopCrossfadeSec': 0.02,
          'minCrossfadeSec': 0.005,
          'maxCrossfadeSec': 0.05,
          'minSelectableRmsDb': -75.0,
          'maxSelectableRmsDb': -35.0,
          'maxSpeechLikelihood': 0.25,
          'maxMusicLikelihood': 0.25,
          'maxWindRumbleDb': -20.0,
          'maxWindDominanceDb': 3.0,
          'rejectWindLike': false,
          'proximityWeight': 3.0,
          'energyWeight': 0.05,
          'durationWeight': 0.2,
          'fillLevelToleranceDb': 3.0,
        }),
        throwsArgumentError,
      );
    });
  });

  group('input guardrails', () {
    test('rejects empty, overlapping, or inverted gaps', () {
      expect(
        () => RoomToneInput(gaps: const [], windows: const []),
        throwsArgumentError,
      );
      expect(
        () => RoomToneInput(
          gaps: [
            RoomToneGap(startSec: 1, endSec: 2),
            RoomToneGap(startSec: 1.5, endSec: 3),
          ],
          windows: const [],
        ),
        throwsArgumentError,
      );
      expect(() => RoomToneGap(startSec: 2, endSec: 2), throwsArgumentError);
    });
  });

  group('sample-window selection', () {
    test('prefers a nearby low-energy non-speech non-music window', () {
      final plan = planner.plan(
        input: sampleInput(
          windows: [
            window(
              id: 'speech',
              start: 0.0,
              end: 1.5,
              rmsDb: -12,
              speech: 0.95,
            ),
            window(id: 'nearby_bed', start: 1.5, end: 2.0, rmsDb: -44),
            window(id: 'far_quiet', start: 5.0, end: 5.8, rmsDb: -55),
            window(id: 'music', start: 3.0, end: 4.0, rmsDb: -30, music: 0.8),
          ],
        ),
        presetId: RoomTonePresetId.dialogueEdit,
      );
      expect(plan.canFill, isTrue);
      expect(plan.fills, hasLength(1));
      expect(plan.fills.single.sample?.id, 'nearby_bed');
      expect(plan.fills.single.filled, isTrue);
    });

    test('rejects wind-like windows for outdoor_ambience and warns', () {
      final input = sampleInput(
        gaps: [RoomToneGap(id: 'hole', startSec: 2.0, endSec: 3.0)],
        windows: [
          window(id: 'wind', start: 1.0, end: 1.8, rmsDb: -25, wind: -26),
          window(id: 'clean', start: 4.0, end: 5.0, rmsDb: -42, wind: -58),
        ],
      );
      final outdoor = planner.plan(
        input: input,
        presetId: RoomTonePresetId.outdoorAmbience,
      );
      expect(outdoor.canFill, isTrue);
      expect(outdoor.fills.single.sample?.id, 'clean');
      expect(
        outdoor.warnings.map((warning) => warning.code),
        contains(RoomToneWarning.windLikeEnergyRejectedCode),
      );

      final windOnly = planner.plan(
        input: sampleInput(
          gaps: [RoomToneGap(id: 'hole', startSec: 2.0, endSec: 3.0)],
          windows: [
            window(id: 'wind', start: 1.0, end: 1.8, rmsDb: -25, wind: -26),
          ],
        ),
        presetId: RoomTonePresetId.outdoorAmbience,
      );
      expect(windOnly.canFill, isFalse);
      expect(windOnly.filterGraph, isEmpty);
      expect(windOnly.warnings.map((warning) => warning.code).toList(), [
        RoomToneWarning.noSuitableWindowCode,
        RoomToneWarning.windLikeEnergyRejectedCode,
      ]);

      final indoor = planner.plan(
        input: sampleInput(
          gaps: [RoomToneGap(id: 'hole', startSec: 2.0, endSec: 2.4)],
          windows: [
            window(id: 'hvac', start: 1.4, end: 2.0, rmsDb: -40, wind: -26),
          ],
        ),
        presetId: RoomTonePresetId.dialogueEdit,
      );
      expect(indoor.canFill, isTrue);
      expect(indoor.fills.single.sample?.id, 'hvac');
      expect(
        indoor.warnings.map((warning) => warning.code),
        isNot(contains(RoomToneWarning.windLikeEnergyRejectedCode)),
      );
    });

    test('loops and crossfades when the sample is shorter than the gap', () {
      final short = planner.plan(
        input: sampleInput(
          gaps: [RoomToneGap(id: 'hole', startSec: 2.0, endSec: 2.8)],
          windows: [window(id: 'bed', start: 1.5, end: 2.0, rmsDb: -44)],
        ),
        presetId: RoomTonePresetId.dialogueEdit,
      );
      expect(short.canFill, isTrue);
      expect(short.fills.single.looped, isTrue);
      expect(short.fills.single.loopCount, greaterThan(0));
      expect(short.fills.single.cycleSamples, greaterThan(0));
      expect(short.fills.single.loopCrossfadeSec, 0.02);
      expect(short.fills.single.edgeCrossfadeSec, 0.02);
      expect(
        short.filterGraph,
        contains('acrossfade=d=0.02:o=1:c1=tri:c2=tri'),
      );
      expect(short.filterGraph, contains('aloop=loop='));
      expect(short.filterGraph, contains(':size='));
      final covered =
          short.fills.single.cycleDurationSec *
          (short.fills.single.loopCount + 1);
      expect(covered, greaterThanOrEqualTo(0.8 - 1e-6));

      final longEnough = planner.plan(
        input: sampleInput(
          gaps: [RoomToneGap(id: 'hole', startSec: 2.0, endSec: 2.3)],
          windows: [window(id: 'bed', start: 1.5, end: 2.0, rmsDb: -44)],
        ),
        presetId: RoomTonePresetId.dialogueEdit,
      );
      expect(longEnough.fills.single.looped, isFalse);
      expect(longEnough.fills.single.loopCount, 0);
      expect(longEnough.filterGraph, isNot(contains('aloop=')));
      expect(longEnough.filterGraph, isNot(contains('acrossfade=')));
    });
  });

  group('warnings and caps', () {
    test('warning codes are stable and emitted in canonical order', () {
      expect(RoomToneWarning.canonicalCodeOrder, [
        'no_suitable_window',
        'sample_too_short',
        'wind_like_energy_rejected',
        'gap_exceeds_cap',
        'crossfade_clamped',
      ]);
      final plan = planner.plan(
        input: sampleInput(
          gaps: [
            RoomToneGap(id: 'short_opts', startSec: 0.0, endSec: 0.8),
            RoomToneGap(id: 'too_long', startSec: 9.0, endSec: 17.5),
          ],
          windows: [
            window(id: 'tiny', start: 4.0, end: 4.1, rmsDb: -44),
            window(id: 'wind', start: 5.0, end: 6.0, rmsDb: -25, wind: -26),
          ],
          programDurationSec: 18,
          crossfadeSec: 0.2,
        ),
        presetId: RoomTonePresetId.outdoorAmbience,
      );
      expect(plan.warnings.map((warning) => warning.code).toList(), [
        'no_suitable_window',
        'sample_too_short',
        'wind_like_energy_rejected',
        'gap_exceeds_cap',
      ]);
      expect(plan.canFill, isFalse);
    });

    test('clamps a caller crossfade override into the documented range', () {
      final plan = planner.plan(
        input: sampleInput(crossfadeSec: 0.2),
        presetId: RoomTonePresetId.dialogueEdit,
      );
      expect(plan.canFill, isTrue);
      expect(plan.fills.single.edgeCrossfadeSec, 0.05);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(RoomToneWarning.crossfadeClampedCode),
      );
    });
  });

  group('canonical JSON and filter shape', () {
    test('public models round-trip with a fixed key order', () {
      expectCanonicalRoundTrip(
        RoomTonePreset.podcastBooth,
        (value) => value.toCanonicalJson(),
        RoomTonePreset.fromJson,
        RoomTonePreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        RoomToneWarning.noSuitableWindow(),
        (value) => value.toCanonicalJson(),
        RoomToneWarning.fromJson,
        RoomToneWarning.jsonKeys,
      );
      final input = sampleInput();
      expectCanonicalRoundTrip(
        input,
        (value) => value.toCanonicalJson(),
        RoomToneInput.fromJson,
        RoomToneInput.jsonKeys,
      );
      final plan = planner.plan(
        input: input,
        presetId: RoomTonePresetId.dialogueEdit,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        RoomTonePlan.fromJson,
        RoomTonePlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.fills.single,
        (value) => value.toCanonicalJson(),
        RoomToneGapPlan.fromJson,
        RoomToneGapPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.filter,
        (value) => value.toCanonicalJson(),
        RoomToneFilterSpec.fromJson,
        RoomToneFilterSpec.jsonKeys,
      );
      expect(plan.toCanonicalJson(), plan.toCanonicalJson());
    });

    test('compiled filter uses a stable parameter order', () {
      final plan = planner.plan(
        input: sampleInput(),
        presetId: RoomTonePresetId.dialogueEdit,
      );
      expect(plan.canFill, isTrue);
      expect(plan.outputLabel, 'rt_out');
      expect(plan.filterGraph, endsWith('[rt_out]'));
      expect(plan.filterGraph, contains('[0:a]asplit='));

      final stagePattern = RegExp(
        r'(atrim|afade|acrossfade|aloop|concat)=[^,;\[]*',
      );
      final stages = [
        for (final match in stagePattern.allMatches(plan.filterGraph))
          match.group(0)!,
      ];
      expect(stages, isNotEmpty, reason: plan.filterGraph);

      final atrim = stages.firstWhere((stage) => stage.startsWith('atrim='));
      expectFilterArgs(atrim, 'atrim', RoomToneFilterSpec.atrimKeyOrder);

      final fade = stages.firstWhere((stage) => stage.startsWith('afade='));
      expectFilterArgs(fade, 'afade', RoomToneFilterSpec.afadeKeyOrder);

      final across = stages.firstWhere(
        (stage) => stage.startsWith('acrossfade='),
      );
      expectFilterArgs(
        across,
        'acrossfade',
        RoomToneFilterSpec.acrossfadeKeyOrder,
      );

      final loop = stages.firstWhere((stage) => stage.startsWith('aloop='));
      expectFilterArgs(loop, 'aloop', RoomToneFilterSpec.aloopKeyOrder);

      final concat = stages.firstWhere((stage) => stage.startsWith('concat='));
      expectFilterArgs(concat, 'concat', RoomToneFilterSpec.concatKeyOrder);
      expect(concat, 'concat=n=3:v=0:a=1');
    });

    test('the same input always compiles the same plan and graph', () {
      final input = sampleInput();
      final first = planner.plan(
        input: input,
        presetId: RoomTonePresetId.interviewRoom,
      );
      final second = planner.planPreset(
        RoomTonePresetId.interviewRoom,
        input: input,
      );
      expect(second, first);
      expect(second.toCanonicalJson(), first.toCanonicalJson());
      expect(second.filterGraph, first.filterGraph);
    });
  });
}
