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

void expectFilterKeyOrder(String filter, List<String> keys) {
  expect(filter.startsWith('loudnorm='), isTrue, reason: filter);
  final args = filter.substring('loudnorm='.length).split(':');
  expect(args, hasLength(keys.length), reason: filter);
  for (var i = 0; i < keys.length; i++) {
    expect(
      args[i].startsWith('${keys[i]}='),
      isTrue,
      reason: 'expected key ${keys[i]} at position $i in $filter',
    );
  }
}

LoudnessConformInput sampleInput({
  double integratedLufs = -10,
  double shortTermLufs = -8,
  double loudnessRangeLu = 6,
  double truePeakDbTp = -0.2,
  double? measuredThreshLufs,
  double? offset,
}) {
  return LoudnessConformInput(
    integratedLufs: integratedLufs,
    shortTermLufs: shortTermLufs,
    loudnessRangeLu: loudnessRangeLu,
    truePeakDbTp: truePeakDbTp,
    measuredThreshLufs: measuredThreshLufs,
    offset: offset,
  );
}

void main() {
  const planner = LoudnessConformPlanner();

  group('LoudnessConformPreset catalog', () {
    test('exposes four stable snake_case presets with documented targets', () {
      expect(LoudnessConformPresetId.catalog, hasLength(4));
      expect(LoudnessConformPresetId.catalog.map((id) => id.id).toList(), [
        'ebu_r128_broadcast',
        'youtube_streaming',
        'podcast_spotify',
        'netflix_delivery',
      ]);
      expect(LoudnessConformPreset.catalog, hasLength(4));

      final ebu = LoudnessConformPreset.ebuR128Broadcast;
      expect(ebu.nameZh, '广播电视 EBU R128');
      expect(ebu.nameEn, 'EBU R128 Broadcast');
      expect(ebu.targetIntegratedLufs, -23.0);
      expect(ebu.truePeakCeilingDbTp, -1.0);
      expect(ebu.maxLoudnessRangeLu, 18.0);
      expect(ebu.loudnormTargetLra, 11.0);
      expect(ebu.integratedToleranceLu, 1.0);
      expect(ebu.truePeakToleranceDb, 0.1);

      final youtube = LoudnessConformPreset.youtubeStreaming;
      expect(youtube.nameEn, 'YouTube Streaming');
      expect(youtube.targetIntegratedLufs, -14.0);
      expect(youtube.truePeakCeilingDbTp, -1.0);
      expect(youtube.maxLoudnessRangeLu, 20.0);
      expect(youtube.loudnormTargetLra, 11.0);
      expect(youtube.integratedToleranceLu, 1.0);

      final podcast = LoudnessConformPreset.podcastSpotify;
      expect(podcast.nameEn, 'Spotify Podcast');
      expect(podcast.targetIntegratedLufs, -16.0);
      expect(podcast.truePeakCeilingDbTp, -1.0);
      expect(podcast.maxLoudnessRangeLu, 16.0);
      expect(podcast.loudnormTargetLra, 11.0);
      expect(podcast.integratedToleranceLu, 1.0);

      final netflix = LoudnessConformPreset.netflixDelivery;
      expect(netflix.nameEn, 'Netflix Delivery');
      expect(netflix.targetIntegratedLufs, -27.0);
      expect(netflix.truePeakCeilingDbTp, -2.0);
      expect(netflix.maxLoudnessRangeLu, 20.0);
      expect(netflix.loudnormTargetLra, 11.0);
      expect(netflix.integratedToleranceLu, 2.0);
      expect(netflix.truePeakToleranceDb, 0.1);

      for (final preset in LoudnessConformPreset.catalog) {
        expect(LoudnessConformPreset.byId(preset.id), preset);
        expect(LoudnessConformPreset.fromId(preset.id.id), preset);
        expect(
          preset.loudnormTargetLra,
          lessThanOrEqualTo(preset.maxLoudnessRangeLu),
        );
        expect(preset.truePeakToleranceDb, 0.1);
      }
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => LoudnessConformPresetId.fromId('ebu-r128'),
        throwsArgumentError,
      );
      expect(
        () => LoudnessConformPreset.fromId('not-a-preset'),
        throwsArgumentError,
      );
    });

    test('rejects out-of-range and mismatched preset fields', () {
      expect(
        () => LoudnessConformPreset(
          id: LoudnessConformPresetId.ebuR128Broadcast,
          targetIntegratedLufs: -4,
          maxLoudnessRangeLu: 18,
          loudnormTargetLra: 11,
          truePeakCeilingDbTp: -1,
          integratedToleranceLu: 1,
          truePeakToleranceDb: 0.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => LoudnessConformPreset(
          id: LoudnessConformPresetId.ebuR128Broadcast,
          targetIntegratedLufs: -23,
          maxLoudnessRangeLu: 8,
          loudnormTargetLra: 11,
          truePeakCeilingDbTp: -1,
          integratedToleranceLu: 1,
          truePeakToleranceDb: 0.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => LoudnessConformPreset.fromJson({
          'id': 'ebu_r128_broadcast',
          'nameZh': 'wrong',
          'nameEn': 'EBU R128 Broadcast',
          'targetIntegratedLufs': -23.0,
          'maxLoudnessRangeLu': 18.0,
          'loudnormTargetLra': 11.0,
          'truePeakCeilingDbTp': -1.0,
          'integratedToleranceLu': 1.0,
          'truePeakToleranceDb': 0.1,
        }),
        throwsArgumentError,
      );
    });
  });

  group('LoudnessConformInput guardrails', () {
    test('rejects non-finite or out-of-range metrics', () {
      expect(
        () => sampleInput(integratedLufs: double.nan),
        throwsArgumentError,
      );
      expect(() => sampleInput(loudnessRangeLu: -0.1), throwsArgumentError);
      expect(() => sampleInput(truePeakDbTp: 13), throwsArgumentError);
      expect(() => sampleInput(measuredThreshLufs: 0.1), throwsArgumentError);
    });

    test('defaults measured thresh to integrated minus 10 LU', () {
      final input = sampleInput(integratedLufs: -10);
      expect(input.measuredThreshLufs, isNull);
      expect(input.effectiveMeasuredThreshLufs, -20.0);
      expect(input.effectiveOffset, 0.0);
    });
  });

  group('planner gain, limiter and two-pass decisions', () {
    test('too-loud programme computes negative gain toward EBU -23 LUFS', () {
      final plan = planner.plan(
        input: sampleInput(
          integratedLufs: -10,
          shortTermLufs: -8,
          loudnessRangeLu: 6,
          truePeakDbTp: -0.2,
        ),
        presetId: LoudnessConformPresetId.ebuR128Broadcast,
      );
      expect(plan.requiredGainDb, closeTo(-13.0, 1e-12));
      expect(plan.recommendTwoPass, isTrue);
      expect(plan.limiterRequired, isFalse);
      expect(plan.limiterThresholdDbTp, -1.0);
      expect(plan.estimate.estimatedIntegratedLufs, -23.0);
      expect(plan.estimate.estimatedShortTermLufs, closeTo(-21.0, 1e-12));
      expect(plan.estimate.estimatedLoudnessRangeLu, 6.0);
      expect(plan.estimate.estimatedTruePeakDbTp, closeTo(-13.2, 1e-12));
      expect(plan.warnings.map((w) => w.code), [
        LoudnessConformWarning.largeAttenuationCode,
      ]);
    });

    test('too-quiet programme computes a boost and large_boost warning', () {
      final plan = planner.planPreset(
        LoudnessConformPresetId.youtubeStreaming,
        input: sampleInput(
          integratedLufs: -28,
          shortTermLufs: -24,
          loudnessRangeLu: 8,
          truePeakDbTp: -16,
        ),
      );
      expect(plan.requiredGainDb, closeTo(14.0, 1e-12));
      expect(plan.recommendTwoPass, isTrue);
      expect(plan.limiterRequired, isFalse);
      expect(plan.estimate.estimatedIntegratedLufs, -14.0);
      expect(plan.estimate.estimatedTruePeakDbTp, closeTo(-2.0, 1e-12));
      expect(plan.warnings.map((w) => w.code), [
        LoudnessConformWarning.largeBoostCode,
      ]);
      expect(
        plan.warnings.single.messageEn,
        LoudnessConformWarning.largeBoost().messageEn,
      );
    });

    test('in-window input still trims to the exact target', () {
      final plan = planner.plan(
        input: sampleInput(
          integratedLufs: -22.6,
          shortTermLufs: -21,
          loudnessRangeLu: 7,
          truePeakDbTp: -2.0,
        ),
        preset: LoudnessConformPreset.ebuR128Broadcast,
      );
      expect(plan.preset.integratedInTolerance(-22.6), isTrue);
      expect(plan.requiredGainDb, closeTo(-0.4, 1e-12));
      expect(plan.limiterRequired, isFalse);
      expect(plan.recommendTwoPass, isTrue);
      expect(plan.estimate.estimatedIntegratedLufs, -23.0);
      expect(plan.warnings.map((w) => w.code), [
        LoudnessConformWarning.alreadyInWindowCode,
      ]);
      expect(
        plan.warnings.single.messageZh,
        LoudnessConformWarning.alreadyInWindow().messageZh,
      );
    });

    test('high true peak after gain engages the limiter threshold', () {
      final plan = planner.plan(
        input: sampleInput(
          integratedLufs: -16.0,
          shortTermLufs: -14.0,
          loudnessRangeLu: 5,
          truePeakDbTp: 0.0,
        ),
        presetId: LoudnessConformPresetId.podcastSpotify,
      );
      expect(plan.requiredGainDb, closeTo(0.0, 1e-12));
      expect(plan.limiterRequired, isTrue);
      expect(plan.limiterThresholdDbTp, -1.0);
      expect(plan.estimate.estimatedTruePeakDbTp, -1.0);
      expect(plan.warnings.map((w) => w.code), [
        LoudnessConformWarning.truePeakOvershootCode,
      ]);
    });

    test('youtube boost that would exceed the ceiling also limits', () {
      final plan = planner.plan(
        input: sampleInput(
          integratedLufs: -18,
          shortTermLufs: -16,
          loudnessRangeLu: 9,
          truePeakDbTp: -2.0,
        ),
        presetId: LoudnessConformPresetId.youtubeStreaming,
      );
      expect(plan.requiredGainDb, closeTo(4.0, 1e-12));
      expect(plan.limiterRequired, isTrue);
      expect(plan.estimate.estimatedTruePeakDbTp, -1.0);
      expect(plan.warnings.map((w) => w.code), [
        LoudnessConformWarning.truePeakOvershootCode,
      ]);
    });

    test('high LRA emits lra_exceeds_cap and caps the estimated range', () {
      final plan = planner.plan(
        input: sampleInput(
          integratedLufs: -23.0,
          shortTermLufs: -16.0,
          loudnessRangeLu: 22.0,
          truePeakDbTp: -4.0,
        ),
        presetId: LoudnessConformPresetId.ebuR128Broadcast,
      );
      expect(plan.requiredGainDb, closeTo(0.0, 1e-12));
      expect(plan.estimate.estimatedLoudnessRangeLu, 11.0);
      expect(plan.warnings.map((w) => w.code), [
        LoudnessConformWarning.alreadyInWindowCode,
        LoudnessConformWarning.lraExceedsCapCode,
      ]);
      expect(
        plan.warnings
            .firstWhere(
              (w) => w.code == LoudnessConformWarning.lraExceedsCapCode,
            )
            .messageEn,
        LoudnessConformWarning.lraExceedsCap().messageEn,
      );
    });

    test('netflix delivery from a hot programme needs a large cut', () {
      final plan = planner.planPreset(
        LoudnessConformPresetId.netflixDelivery,
        input: sampleInput(
          integratedLufs: -10,
          shortTermLufs: -8,
          loudnessRangeLu: 5,
          truePeakDbTp: -0.1,
        ),
      );
      expect(plan.requiredGainDb, closeTo(-17.0, 1e-12));
      expect(plan.limiterRequired, isFalse);
      expect(plan.limiterThresholdDbTp, -2.0);
      expect(plan.estimate.estimatedIntegratedLufs, -27.0);
      expect(plan.estimate.estimatedTruePeakDbTp, closeTo(-17.1, 1e-12));
      expect(plan.warnings.map((w) => w.code), [
        LoudnessConformWarning.largeAttenuationCode,
      ]);
    });

    test('warning codes and bilingual text are stable', () {
      expect(LoudnessConformWarning.canonicalCodeOrder, [
        'already_in_window',
        'large_attenuation',
        'large_boost',
        'lra_exceeds_cap',
        'true_peak_overshoot',
      ]);
      expect(LoudnessConformWarning.alreadyInWindow().messageZh, isNotEmpty);
      expect(LoudnessConformWarning.alreadyInWindow().messageEn, isNotEmpty);
      expect(
        LoudnessConformWarning.largeAttenuation().code,
        'large_attenuation',
      );
      expect(LoudnessConformWarning.largeBoost().code, 'large_boost');
      expect(LoudnessConformWarning.lraExceedsCap().code, 'lra_exceeds_cap');
      expect(
        LoudnessConformWarning.truePeakOvershoot().code,
        'true_peak_overshoot',
      );
    });
  });

  group('FFmpeg 7.1.5 loudnorm filter compilation', () {
    test('first-pass and second-pass strings use a fixed key order', () {
      final plan = planner.plan(
        input: sampleInput(
          integratedLufs: -10.12,
          shortTermLufs: -8.4,
          loudnessRangeLu: 5.3,
          truePeakDbTp: -0.05,
          measuredThreshLufs: -20.12,
          offset: -0.20,
        ),
        presetId: LoudnessConformPresetId.ebuR128Broadcast,
      );
      expect(
        plan.firstPassFilter,
        'loudnorm=I=-23.0:TP=-1.0:LRA=11.0:print_format=json',
      );
      expectFilterKeyOrder(
        plan.firstPassFilter,
        LoudnessConformFilterSpec.firstPassKeyOrder,
      );
      expect(
        plan.secondPassFilter,
        'loudnorm=I=-23.0:TP=-1.0:LRA=11.0:measured_I=-10.12:measured_LRA=5.30:measured_TP=-0.05:measured_thresh=-20.12:offset=-0.20:linear=true:print_format=json',
      );
      expectFilterKeyOrder(
        plan.secondPassFilter,
        LoudnessConformFilterSpec.secondPassKeyOrder,
      );
      expect(plan.filter.firstPassFilter, plan.firstPassFilter);
      expect(plan.secondPassFilter, startsWith('loudnorm='));
      expect(plan.secondPassFilter.contains('linear=true'), isTrue);
    });

    test('second-pass can be rebuilt from a real first-pass measurement', () {
      final rebuilt = LoudnessConformFilterSpec.compileSecondPass(
        preset: LoudnessConformPreset.youtubeStreaming,
        measuredIntegratedLufs: -9.87,
        measuredLra: 4.10,
        measuredTruePeakDbTp: -0.31,
        measuredThreshLufs: -19.55,
        offset: 0.12,
      );
      expect(
        rebuilt,
        'loudnorm=I=-14.0:TP=-1.0:LRA=11.0:measured_I=-9.87:measured_LRA=4.10:measured_TP=-0.31:measured_thresh=-19.55:offset=0.12:linear=true:print_format=json',
      );
    });

    test('omitted thresh and offset use the documented defaults', () {
      final plan = planner.plan(
        input: sampleInput(integratedLufs: -16.0, truePeakDbTp: -3.0),
        presetId: LoudnessConformPresetId.podcastSpotify,
      );
      expect(plan.secondPassFilter.contains('measured_I=-16.00'), isTrue);
      expect(plan.secondPassFilter.contains('measured_thresh=-26.00'), isTrue);
      expect(plan.secondPassFilter.contains('offset=0.00'), isTrue);
    });

    test('netflix first-pass uses -27.0 LUFS and -2.0 dBTP', () {
      expect(
        LoudnessConformFilterSpec.compileFirstPass(
          LoudnessConformPreset.netflixDelivery,
        ),
        'loudnorm=I=-27.0:TP=-2.0:LRA=11.0:print_format=json',
      );
    });
  });

  group('canonical JSON round-trip', () {
    test(
      'preset, input, warning, estimate, filter and plan are byte-stable',
      () {
        for (final preset in LoudnessConformPreset.catalog) {
          expectCanonicalRoundTrip(
            preset,
            (value) => value.toCanonicalJson(),
            LoudnessConformPreset.fromJson,
            LoudnessConformPreset.jsonKeys,
          );
        }

        final input = sampleInput(
          integratedLufs: -10.5,
          shortTermLufs: -8.25,
          loudnessRangeLu: 6.5,
          truePeakDbTp: -0.25,
          measuredThreshLufs: -20.5,
          offset: 0.0,
        );
        expectCanonicalRoundTrip(
          input,
          (value) => value.toCanonicalJson(),
          LoudnessConformInput.fromJson,
          LoudnessConformInput.jsonKeys,
        );

        expectCanonicalRoundTrip(
          LoudnessConformWarning.truePeakOvershoot(),
          (value) => value.toCanonicalJson(),
          LoudnessConformWarning.fromJson,
          LoudnessConformWarning.jsonKeys,
        );

        final plan = planner.plan(
          input: input,
          presetId: LoudnessConformPresetId.ebuR128Broadcast,
        );
        expectCanonicalRoundTrip(
          plan.estimate,
          (value) => value.toCanonicalJson(),
          LoudnessConformEstimate.fromJson,
          LoudnessConformEstimate.jsonKeys,
        );
        expectCanonicalRoundTrip(
          plan.filter,
          (value) => value.toCanonicalJson(),
          LoudnessConformFilterSpec.fromJson,
          LoudnessConformFilterSpec.jsonKeys,
        );
        expectCanonicalRoundTrip(
          plan,
          (value) => value.toCanonicalJson(),
          LoudnessConformPlan.fromJson,
          LoudnessConformPlan.jsonKeys,
        );
      },
    );

    test('optional input fields default to null when missing', () {
      const encoded =
          '{"integratedLufs":-10.0,"shortTermLufs":-8.0,"loudnessRangeLu":6.0,"truePeakDbTp":-0.2}';
      final restored = LoudnessConformInput.fromJson(decodeMap(encoded));
      expect(restored.measuredThreshLufs, isNull);
      expect(restored.offset, isNull);
      expect(
        restored.toCanonicalJson().contains('"measuredThreshLufs":null'),
        isTrue,
      );
    });

    test('missing required fields fail deterministically', () {
      expect(
        () => LoudnessConformInput.fromJson({'integratedLufs': -10.0}),
        throwsArgumentError,
      );
      expect(
        () => LoudnessConformPreset.fromJson({'id': 'ebu_r128_broadcast'}),
        throwsArgumentError,
      );
      expect(
        () => LoudnessConformWarning.fromJson({'code': 'already_in_window'}),
        throwsArgumentError,
      );
      expect(
        () => LoudnessConformPlan.fromJson({'presetId': 'ebu_r128_broadcast'}),
        throwsArgumentError,
      );
    });
  });
}
