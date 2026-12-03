import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

String rewindCanonical<T>(
  String encoded,
  T Function(Map<String, dynamic>) parse,
  String Function(T) dump,
) {
  final decoded = jsonDecode(encoded);
  expect(decoded, isA<Map>());
  final restored = parse(Map<String, dynamic>.from(decoded as Map));
  return dump(restored);
}

ShotExposureWhiteBalanceStats stats({
  required String shotId,
  double meanR = 0.18,
  double meanG = 0.18,
  double meanB = 0.18,
  double stdR = 0.04,
  double stdG = 0.04,
  double stdB = 0.04,
  double temperatureKelvin = 6504,
  double tint = 0,
  double exposureEv = 0,
  double shadowPercentile = 0.10,
  double midtonePercentile = 0.18,
  double highlightPercentile = 0.90,
  double skinTonePixelRatio = 0,
}) {
  return ShotExposureWhiteBalanceStats(
    shotId: shotId,
    meanR: meanR,
    meanG: meanG,
    meanB: meanB,
    stdR: stdR,
    stdG: stdG,
    stdB: stdB,
    temperatureKelvin: temperatureKelvin,
    tint: tint,
    exposureEv: exposureEv,
    shadowPercentile: shadowPercentile,
    midtonePercentile: midtonePercentile,
    highlightPercentile: highlightPercentile,
    skinTonePixelRatio: skinTonePixelRatio,
  );
}

void expectJsonKeyOrder(String encoded, List<String> expected) {
  final keys = (jsonDecode(encoded) as Map).keys.toList();
  expect(keys, expected);
  final sorted = [...expected]..sort();
  expect(keys, sorted);
}

void main() {
  group('ShotExposureWhiteBalanceStats construction and guards', () {
    test(
      'accepts a well-formed mid-gray shot and exposes derived luma/range',
      () {
        final shot = stats(shotId: 'hero');
        expect(shot.shotId, 'hero');
        expect(shot.meanLuma, closeTo(0.18, 1e-12));
        expect(shot.tonalRange, closeTo(0.80, 1e-12));
        expect(shot.temperatureKelvin, 6504);
        expect(shot.tint, 0);
        expect(shot.exposureEv, 0);
      },
    );

    test('rejects empty shotId, out-of-range CCT/tint/EV, inverted percentiles and NaN', () {
      expect(
        () => stats(shotId: ''),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', temperatureKelvin: 1999.9),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', temperatureKelvin: 12000.1),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', tint: -100.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', tint: 100.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', exposureEv: -20.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', exposureEv: 20.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(
          shotId: 'a',
          shadowPercentile: 0.6,
          midtonePercentile: 0.5,
          highlightPercentile: 0.9,
        ),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', shadowPercentile: -0.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', highlightPercentile: 1.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', skinTonePixelRatio: 1.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', stdR: -0.01),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', meanR: double.nan),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', exposureEv: double.infinity),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => stats(shotId: 'a', tint: double.negativeInfinity),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
    });

    test('folds -0.0 and accepts inclusive CCT / tint / percentile bounds', () {
      final shot = ShotExposureWhiteBalanceStats(
        shotId: 'bounds',
        meanR: -0.0,
        meanG: 0.0,
        meanB: 0.0,
        stdR: -0.0,
        stdG: 0.0,
        stdB: 0.0,
        temperatureKelvin: minTemperatureKelvin,
        tint: minTint,
        exposureEv: minExposureEv,
        shadowPercentile: 0.0,
        midtonePercentile: 0.0,
        highlightPercentile: 1.0,
        skinTonePixelRatio: 1.0,
      );
      expect(shot.meanR, 0.0);
      expect(shot.meanR.isNegative, isFalse);
      expect(shot.stdR.isNegative, isFalse);
      expect(shot.temperatureKelvin, 2000.0);
      expect(shot.tint, -100.0);
      final high = stats(
        shotId: 'high',
        temperatureKelvin: maxTemperatureKelvin,
        tint: maxTint,
        exposureEv: maxExposureEv,
      );
      expect(high.temperatureKelvin, 12000.0);
      expect(high.tint, 100.0);
    });
  });

  group('ShotExposureWhiteBalanceStats from RGB buffers', () {
    test('18% gray is D65, EV 0, flat percentiles and no skin', () {
      final buffer = ScopeRgbBuffer.solid(
        width: 8,
        height: 4,
        r: 0.18,
        g: 0.18,
        b: 0.18,
      );
      final shot = ShotExposureWhiteBalanceStats.fromRgbBuffer('gray', buffer);
      expect(shot.meanR, closeTo(0.18, 1e-12));
      expect(shot.meanG, closeTo(0.18, 1e-12));
      expect(shot.meanB, closeTo(0.18, 1e-12));
      expect(shot.stdR, closeTo(0.0, 1e-12));
      expect(shot.temperatureKelvin, closeTo(d65TemperatureKelvin, 25));
      expect(shot.tint, closeTo(0.0, 3.0));
      expect(shot.exposureEv, closeTo(0.0, 1e-9));
      expect(shot.shadowPercentile, closeTo(0.18, 1e-12));
      expect(shot.midtonePercentile, closeTo(0.18, 1e-12));
      expect(shot.highlightPercentile, closeTo(0.18, 1e-12));
      expect(shot.skinTonePixelRatio, 0.0);
    });

    test('0.36 gray is +1 EV and twice-bright 0.09 gray is -1 EV', () {
      final bright = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'bright',
        ScopeRgbBuffer.solid(width: 4, height: 4, r: 0.36, g: 0.36, b: 0.36),
      );
      final dark = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'dark',
        ScopeRgbBuffer.solid(width: 4, height: 4, r: 0.09, g: 0.09, b: 0.09),
      );
      expect(bright.exposureEv, closeTo(1.0, 1e-9));
      expect(dark.exposureEv, closeTo(-1.0, 1e-9));
    });

    test('warm frames estimate a lower CCT than cool frames', () {
      final warm = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'warm',
        ScopeRgbBuffer.solid(width: 6, height: 4, r: 0.62, g: 0.42, b: 0.22),
      );
      final cool = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'cool',
        ScopeRgbBuffer.solid(width: 6, height: 4, r: 0.22, g: 0.38, b: 0.62),
      );
      final neutral = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'neutral',
        ScopeRgbBuffer.solid(width: 6, height: 4, r: 0.4, g: 0.4, b: 0.4),
      );
      expect(warm.temperatureKelvin, lessThan(neutral.temperatureKelvin));
      expect(cool.temperatureKelvin, greaterThan(neutral.temperatureKelvin));
      expect(warm.temperatureKelvin, lessThan(5000));
      expect(cool.temperatureKelvin, greaterThan(8000));
    });

    test('green frames get a positive tint and magenta a negative tint', () {
      final green = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'green',
        ScopeRgbBuffer.solid(width: 4, height: 4, r: 0.25, g: 0.55, b: 0.25),
      );
      final magenta = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'magenta',
        ScopeRgbBuffer.solid(width: 4, height: 4, r: 0.50, g: 0.22, b: 0.50),
      );
      expect(green.tint, greaterThan(15));
      expect(magenta.tint, lessThan(-15));
    });

    test('fromRgbSamples computes P10/P50/P90 and population std', () {
      final samples = <(double, double, double)>[
        for (var i = 0; i < 11; i++) (i / 10.0, i / 10.0, i / 10.0),
      ];
      final shot = ShotExposureWhiteBalanceStats.fromRgbSamples(
        'ramp',
        samples,
      );
      expect(shot.shadowPercentile, closeTo(0.10, 1e-12));
      expect(shot.midtonePercentile, closeTo(0.50, 1e-12));
      expect(shot.highlightPercentile, closeTo(0.90, 1e-12));
      expect(shot.meanR, closeTo(0.50, 1e-12));
      // Population std of 0, 0.1, ..., 1.0.
      final expectedStd = math.sqrt(
        [for (var i = 0; i < 11; i++) (i / 10.0 - 0.5) * (i / 10.0 - 0.5)]
                .reduce((a, b) => a + b) /
            11,
      );
      expect(shot.stdR, closeTo(expectedStd, 1e-12));
      expect(shot.stdG, closeTo(expectedStd, 1e-12));
      expect(shot.stdB, closeTo(expectedStd, 1e-12));
    });

    test('fromRgb8 matches fromNormalizedRgb after /255 conversion', () {
      final rgb8 = <int>[
        for (var i = 0; i < 2 * 2; i++) ...[64, 128, 192],
      ];
      final a = ShotExposureWhiteBalanceStats.fromRgb8('a', 2, 2, rgb8);
      final b = ShotExposureWhiteBalanceStats.fromNormalizedRgb('a', 2, 2, [
        for (final v in rgb8) v / 255.0,
      ]);
      expect(a.toCanonicalJsonString(), b.toCanonicalJsonString());
      expect(a.meanR, closeTo(64 / 255.0, 1e-12));
      expect(a.meanG, closeTo(128 / 255.0, 1e-12));
      expect(a.meanB, closeTo(192 / 255.0, 1e-12));
    });

    test('skin-tone pixels along the Rec.709 I-line raise the ratio', () {
      // (0.75, 0.57, 0.45) sits within 10° of the 123° skin-tone line.
      final skin = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'skin',
        ScopeRgbBuffer.solid(width: 4, height: 4, r: 0.75, g: 0.57, b: 0.45),
      );
      final teal = ShotExposureWhiteBalanceStats.fromRgbBuffer(
        'teal',
        ScopeRgbBuffer.solid(width: 4, height: 4, r: 0.15, g: 0.45, b: 0.50),
      );
      expect(skin.skinTonePixelRatio, 1.0);
      expect(teal.skinTonePixelRatio, 0.0);
    });

    test('rejects empty samples and non-finite channels', () {
      expect(
        () => ShotExposureWhiteBalanceStats.fromRgbSamples('empty', const []),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => ShotExposureWhiteBalanceStats.fromRgbSamples('nan', [
          (double.nan, 0.2, 0.2),
        ]),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
      expect(
        () => ShotExposureWhiteBalanceStats.fromRgbSamples('inf', [
          (0.2, double.infinity, 0.2),
        ]),
        throwsCode(shotExposureWhiteBalanceStatsInvalid),
      );
    });
  });

  group('ShotExposureWhiteBalanceStats canonical JSON', () {
    test('key order is fixed and byte-identical after rewind', () {
      final shot = stats(
        shotId: 'json-shot',
        meanR: 0.31,
        meanG: 0.28,
        meanB: 0.19,
        stdR: 0.05,
        stdG: 0.04,
        stdB: 0.03,
        temperatureKelvin: 4800,
        tint: -6.5,
        exposureEv: -0.25,
        shadowPercentile: 0.08,
        midtonePercentile: 0.22,
        highlightPercentile: 0.77,
        skinTonePixelRatio: 0.12,
      );
      final encoded = shot.toCanonicalJsonString();
      expect(encoded, equals(shot.toCanonicalJsonString()));
      expectJsonKeyOrder(encoded, [
        'exposureEv',
        'highlightPercentile',
        'meanB',
        'meanG',
        'meanR',
        'midtonePercentile',
        'shadowPercentile',
        'shotId',
        'skinTonePixelRatio',
        'stdB',
        'stdG',
        'stdR',
        'temperatureKelvin',
        'tint',
      ]);
      final again = rewindCanonical(
        encoded,
        ShotExposureWhiteBalanceStats.fromJson,
        (s) => s.toCanonicalJsonString(),
      );
      expect(again, encoded);
      expect(ShotExposureWhiteBalanceStats.fromJson(shot.toJson()), shot);
    });
  });

  group('BatchColorSyncConfig guards', () {
    test('default config is valid and JSON-roundtrips', () {
      final config = BatchColorSyncConfig();
      expect(config.maxExposureEvDelta, defaultMaxExposureEvDelta);
      expect(config.skinProtectionEnabled, isTrue);
      final encoded = config.toCanonicalJsonString();
      final again = rewindCanonical(
        encoded,
        BatchColorSyncConfig.fromJson,
        (s) => s.toCanonicalJsonString(),
      );
      expect(again, encoded);
    });

    test('rejects non-positive clamps, inverted ranges and NaN', () {
      expect(
        () => BatchColorSyncConfig(maxExposureEvDelta: 0),
        throwsCode(batchColorSyncInvalid),
      );
      expect(
        () => BatchColorSyncConfig(minContrastGain: 2.0, maxContrastGain: 1.0),
        throwsCode(batchColorSyncInvalid),
      );
      expect(
        () => BatchColorSyncConfig(skinProtectionStrength: 1.2),
        throwsCode(batchColorSyncInvalid),
      );
      expect(
        () => BatchColorSyncConfig(
          clippingShadowThreshold: 0.9,
          clippingHighlightThreshold: 0.1,
        ),
        throwsCode(batchColorSyncInvalid),
      );
      expect(
        () => BatchColorSyncConfig(lowDynamicRangeThreshold: 0),
        throwsCode(batchColorSyncInvalid),
      );
      expect(
        () => BatchColorSyncConfig(maxTintDelta: double.nan),
        throwsCode(batchColorSyncInvalid),
      );
    });
  });

  group('BatchColorSyncPlanner basic matching', () {
    final hero = stats(
      shotId: 'hero',
      temperatureKelvin: 6504,
      tint: 0,
      exposureEv: 0,
      shadowPercentile: 0.10,
      midtonePercentile: 0.50,
      highlightPercentile: 0.90,
    );
    final planner = BatchColorSyncPlanner();

    test(
      'warm, cool, under, over and low-contrast shots converge toward the hero',
      () {
        final warm = stats(
          shotId: 'warm',
          temperatureKelvin: 5000,
          tint: 4,
          exposureEv: 0,
          shadowPercentile: 0.10,
          midtonePercentile: 0.50,
          highlightPercentile: 0.90,
        );
        final cool = stats(
          shotId: 'cool',
          temperatureKelvin: 8000,
          tint: -5,
          exposureEv: 0,
          shadowPercentile: 0.10,
          midtonePercentile: 0.50,
          highlightPercentile: 0.90,
        );
        final under = stats(
          shotId: 'under',
          temperatureKelvin: 6504,
          exposureEv: -1.2,
          shadowPercentile: 0.10,
          midtonePercentile: 0.50,
          highlightPercentile: 0.90,
        );
        final over = stats(
          shotId: 'over',
          temperatureKelvin: 6504,
          exposureEv: 0.8,
          shadowPercentile: 0.10,
          midtonePercentile: 0.50,
          highlightPercentile: 0.90,
        );
        final flat = stats(
          shotId: 'flat',
          temperatureKelvin: 6504,
          exposureEv: 0,
          shadowPercentile: 0.25,
          midtonePercentile: 0.45,
          highlightPercentile: 0.70,
        );
        final report = planner.plan(
          heroShot: hero,
          targetShots: [warm, cool, under, over, flat],
        );
        expect(report.totalShots, 5);
        expect(
          report.meanColorDeltaAfter,
          lessThan(report.meanColorDeltaBefore),
        );
        expect(report.convergenceRatio, greaterThan(0.5));

        final byId = {for (final c in report.corrections) c.shotId: c};
        expect(byId['warm']!.temperatureDeltaKelvin, closeTo(1504, 1e-12));
        expect(byId['warm']!.tintDelta, closeTo(-4, 1e-12));
        expect(byId['cool']!.temperatureDeltaKelvin, closeTo(-1496, 1e-12));
        expect(byId['under']!.exposureDeltaEv, closeTo(1.2, 1e-12));
        expect(byId['over']!.exposureDeltaEv, closeTo(-0.8, 1e-12));
        expect(byId['flat']!.contrastGain, closeTo(0.80 / 0.45, 1e-12));
        for (final correction in report.corrections) {
          expect(
            correction.colorDeltaAfter,
            lessThan(correction.colorDeltaBefore),
          );
          expect(correction.wasClamped, isFalse);
          expect(correction.skinProtectionApplied, isFalse);
          expect(correction.confidenceScore, greaterThan(0.7));
        }
      },
    );

    test(
      'shuffled target order still yields byte-identical shotId-sorted JSON',
      () {
        final a = stats(
          shotId: 'shot_a',
          temperatureKelvin: 5200,
          exposureEv: -0.4,
        );
        final b = stats(
          shotId: 'shot_b',
          temperatureKelvin: 7100,
          exposureEv: 0.3,
        );
        final c = stats(
          shotId: 'shot_c',
          temperatureKelvin: 6504,
          tint: 8,
          shadowPercentile: 0.20,
          midtonePercentile: 0.45,
          highlightPercentile: 0.80,
        );
        final first = planner.plan(heroShot: hero, targetShots: [a, b, c]);
        final second = planner.plan(heroShot: hero, targetShots: [c, a, b]);
        expect(first.corrections.map((e) => e.shotId).toList(), [
          'shot_a',
          'shot_b',
          'shot_c',
        ]);
        expect(first.toCanonicalJsonString(), second.toCanonicalJsonString());
        expect(first, second);
      },
    );

    test('hero itself and an identical target produce zero correction and high confidence', () {
      final twin = stats(shotId: 'twin');
      final report = planner.plan(heroShot: hero, targetShots: [hero, twin]);
      expect(report.totalShots, 2);
      expect(report.corrections.map((e) => e.shotId).toList(), [
        'hero',
        'twin',
      ]);
      for (final correction in report.corrections) {
        expect(correction.temperatureDeltaKelvin, 0);
        expect(correction.tintDelta, 0);
        expect(correction.exposureDeltaEv, 0);
        expect(correction.contrastGain, 1);
        expect(correction.colorDeltaBefore, 0);
        expect(correction.colorDeltaAfter, 0);
        expect(correction.deltaEBefore, 0);
        expect(correction.deltaEAfter, 0);
        expect(correction.convergenceRatio, 1);
        expect(correction.confidenceScore, 1);
        expect(correction.skinProtectionApplied, isFalse);
        expect(correction.warnings, isEmpty);
        expect(correction.wasClamped, isFalse);
      }
      expect(report.meanColorDeltaBefore, 0);
      expect(report.meanColorDeltaAfter, 0);
      expect(report.convergenceRatio, 1);
      expect(report.averageConfidence, 1);
    });
  });

  group('BatchColorSyncPlanner skin-tone protection', () {
    test('high skin ratio attenuates extreme WB and flags the guardrail', () {
      final hero = stats(
        shotId: 'hero',
        temperatureKelvin: 6504,
        tint: 0,
        skinTonePixelRatio: 0.02,
      );
      final face = stats(
        shotId: 'face',
        temperatureKelvin: 8000,
        tint: 25,
        skinTonePixelRatio: 0.55,
      );
      final unprotected = BatchColorSyncPlanner(
        config: BatchColorSyncConfig(skinProtectionEnabled: false),
      ).plan(heroShot: hero, targetShots: [face]).corrections.single;
      final protected = BatchColorSyncPlanner()
          .plan(heroShot: hero, targetShots: [face])
          .corrections
          .single;

      expect(unprotected.skinProtectionApplied, isFalse);
      expect(unprotected.temperatureDeltaKelvin, closeTo(-1496, 1e-12));
      expect(unprotected.tintDelta, closeTo(-25, 1e-12));

      expect(protected.skinProtectionApplied, isTrue);
      expect(protected.skinProtectionNote, isNotEmpty);
      expect(
        protected.temperatureDeltaKelvin.abs(),
        lessThan(unprotected.temperatureDeltaKelvin.abs()),
      );
      expect(protected.tintDelta.abs(), lessThan(unprotected.tintDelta.abs()));
      expect(
        protected.warnings.any((w) => w.code == skinProtectionLimitedCode),
        isTrue,
      );
      expect(
        protected.colorDeltaAfter,
        greaterThan(unprotected.colorDeltaAfter),
      );
      expect(protected.colorDeltaAfter, lessThan(protected.colorDeltaBefore));
    });
  });

  group('BatchColorSyncPlanner clamps and extreme-shot warnings', () {
    test('extreme exposure and CCT deltas clamp, drop confidence and warn', () {
      final hero = stats(
        shotId: 'hero',
        temperatureKelvin: 6504,
        exposureEv: 0,
        shadowPercentile: 0.10,
        midtonePercentile: 0.50,
        highlightPercentile: 0.90,
      );
      final extreme = stats(
        shotId: 'extreme',
        temperatureKelvin: 2000,
        tint: -80,
        exposureEv: -6.0,
        shadowPercentile: 0.00,
        midtonePercentile: 0.04,
        highlightPercentile: 0.07,
        skinTonePixelRatio: 0,
      );
      final report = BatchColorSyncPlanner().plan(
        heroShot: hero,
        targetShots: [extreme],
      );
      final correction = report.corrections.single;
      expect(correction.exposureDeltaEv, defaultMaxExposureEvDelta);
      expect(
        correction.temperatureDeltaKelvin,
        defaultMaxTemperatureKelvinDelta,
      );
      expect(correction.tintDelta, defaultMaxTintDelta);
      expect(correction.contrastGain, defaultMaxContrastGain);
      expect(correction.clampedDimensions, [
        'contrastGain',
        'exposureDeltaEv',
        'temperatureDeltaKelvin',
        'tintDelta',
      ]);
      expect(correction.confidenceScore, lessThan(0.5));
      final codes = correction.warnings.map((w) => w.code).toList();
      expect(codes, contains(correctionClampedCode));
      expect(codes, contains(extremeExposureDeltaCode));
      expect(codes, contains(extremeTemperatureDeltaCode));
      expect(codes, contains(extremeTintDeltaCode));
      expect(codes, contains(lowDynamicRangeCode));
      expect(codes, contains(clippingRiskCode));
      // Still a partial pull toward the hero, never a push the wrong way.
      expect(correction.colorDeltaAfter, lessThan(correction.colorDeltaBefore));
      expect(report.clampedShotCount, 1);
      expect(report.warningShotCount, 1);
    });

    test('clamps stop an extreme over-exposed shot from being pulled through white', () {
      final hero = stats(
        shotId: 'hero',
        exposureEv: 0,
        highlightPercentile: 0.90,
      );
      final blown = stats(
        shotId: 'blown',
        exposureEv: 8,
        shadowPercentile: 0.70,
        midtonePercentile: 0.90,
        highlightPercentile: 0.995,
      );
      final correction = BatchColorSyncPlanner()
          .plan(heroShot: hero, targetShots: [blown])
          .corrections
          .single;
      // Raw delta is -8 EV; clamp keeps it at -2 rather than crushing to black.
      expect(correction.exposureDeltaEv, -defaultMaxExposureEvDelta);
      expect(correction.clampedDimensions, contains('exposureDeltaEv'));
      expect(
        correction.warnings.any((w) => w.code == correctionClampedCode),
        isTrue,
      );
    });
  });

  group('BatchColorSyncPlanner input guards', () {
    test('rejects duplicate target shotIds', () {
      final hero = stats(shotId: 'hero');
      final a = stats(shotId: 'dup');
      final b = stats(shotId: 'dup', exposureEv: 0.5);
      expect(
        () => BatchColorSyncPlanner().plan(heroShot: hero, targetShots: [a, b]),
        throwsCode(batchColorSyncInvalid),
      );
    });

    test('empty target list yields a zeroed, high-confidence report', () {
      final report = BatchColorSyncPlanner().plan(
        heroShot: stats(shotId: 'hero'),
        targetShots: const [],
      );
      expect(report.totalShots, 0);
      expect(report.corrections, isEmpty);
      expect(report.meanColorDeltaBefore, 0);
      expect(report.meanColorDeltaAfter, 0);
      expect(report.convergenceRatio, 1);
      expect(report.averageConfidence, 1);
    });
  });

  group('BatchColorSyncReport aggregates and canonical JSON', () {
    test('after < before on the report and JSON rewinds byte-identically', () {
      final hero = stats(
        shotId: 'hero',
        temperatureKelvin: 6504,
        exposureEv: 0,
      );
      final report = BatchColorSyncPlanner().plan(
        heroShot: hero,
        targetShots: [
          stats(shotId: 'zulu', temperatureKelvin: 5600, exposureEv: -0.6),
          stats(shotId: 'alpha', temperatureKelvin: 7200, exposureEv: 0.4),
        ],
      );
      expect(report.meanColorDeltaAfter, lessThan(report.meanColorDeltaBefore));
      expect(report.maxColorDeltaAfter, lessThan(report.maxColorDeltaBefore));
      expect(report.convergenceRatio, greaterThan(0.5));
      expect(report.corrections.map((c) => c.shotId).toList(), [
        'alpha',
        'zulu',
      ]);

      final encoded = report.toCanonicalJsonString();
      expect(encoded, equals(report.toCanonicalJsonString()));
      expectJsonKeyOrder(encoded, [
        'averageConfidence',
        'clampedShotCount',
        'config',
        'convergenceRatio',
        'corrections',
        'heroShotId',
        'maxColorDeltaAfter',
        'maxColorDeltaBefore',
        'meanColorDeltaAfter',
        'meanColorDeltaBefore',
        'skinProtectedShotCount',
        'totalShots',
        'warningShotCount',
      ]);
      final again = rewindCanonical(
        encoded,
        BatchColorSyncReport.fromJson,
        (s) => s.toCanonicalJsonString(),
      );
      expect(again, encoded);
      expect(BatchColorSyncReport.fromJson(report.toJson()), report);

      final correctionKeys =
          ((jsonDecode(encoded) as Map)['corrections'] as List).first as Map;
      expect(correctionKeys.keys.toList(), [
        'clampedDimensions',
        'colorDeltaAfter',
        'colorDeltaBefore',
        'confidenceScore',
        'contrastGain',
        'convergenceRatio',
        'deltaEAfter',
        'deltaEBefore',
        'exposureDeltaEv',
        'shotId',
        'skinProtectionApplied',
        'skinProtectionNote',
        'temperatureDeltaKelvin',
        'tintDelta',
        'warnings',
      ]);
    });
  });
}
