import 'dart:convert';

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

void expectJsonKeyOrder(String encoded, List<String> expected) {
  final keys = (jsonDecode(encoded) as Map).keys.toList();
  expect(keys, expected);
  final sorted = [...expected]..sort();
  expect(keys, sorted);
}

GradeRecipe recipe({
  String shotId = 'hero',
  String? recipeId,
  double exposureEv = 0,
  double temperatureKelvin = identityTemperatureKelvin,
  double tint = 0,
  double contrast = 1,
  double saturation = 1,
  double highlights = 0,
  double shadows = 0,
  ColorBalanceTriple colorBalance = ColorBalanceTriple.identity,
  String? lutId,
  double lutMix = 0,
}) {
  return GradeRecipe(
    recipeId: recipeId,
    shotId: shotId,
    exposureEv: exposureEv,
    temperatureKelvin: temperatureKelvin,
    tint: tint,
    contrast: contrast,
    saturation: saturation,
    highlights: highlights,
    shadows: shadows,
    colorBalance: colorBalance,
    lutId: lutId,
    lutMix: lutMix,
  );
}

LookMatchShotStats shotStats({
  required String shotId,
  double meanR = 0.18,
  double meanG = 0.18,
  double meanB = 0.18,
  double exposureEv = 0,
  double temperatureKelvin = identityTemperatureKelvin,
  double tint = 0,
  double skinTonePixelRatio = 0,
}) {
  return LookMatchShotStats(
    shotId: shotId,
    meanR: meanR,
    meanG: meanG,
    meanB: meanB,
    exposureEv: exposureEv,
    temperatureKelvin: temperatureKelvin,
    tint: tint,
    skinTonePixelRatio: skinTonePixelRatio,
  );
}

LookMatchPlan planTransfers({
  GradeRecipe? reference,
  LookMatchShotStats? referenceStats,
  required List<LookMatchTargetShot> targets,
  required double transferStrength,
  LookMatchConfig? config,
}) {
  return LookMatchPlanner(config: config).plan(
    referenceRecipe: reference ?? recipe(shotId: 'hero', recipeId: 'hero_look'),
    referenceStats: referenceStats,
    targets: targets,
    transferStrength: transferStrength,
  );
}

void main() {
  group('GradeRecipe construction, identity and guards', () {
    test('identity factory is a documented neutral recipe', () {
      final identity = GradeRecipe.identity(shotId: 'a', recipeId: 'id-a');
      expect(identity.shotId, 'a');
      expect(identity.recipeId, 'id-a');
      expect(identity.exposureEv, 0);
      expect(identity.temperatureKelvin, identityTemperatureKelvin);
      expect(identity.temperatureKelvin, 6504);
      expect(identity.tint, 0);
      expect(identity.contrast, 1);
      expect(identity.saturation, 1);
      expect(identity.highlights, 0);
      expect(identity.shadows, 0);
      expect(identity.colorBalance, ColorBalanceTriple.identity);
      expect(identity.colorBalance.lift, BalanceRgb.zeros);
      expect(identity.colorBalance.gamma, BalanceRgb.ones);
      expect(identity.colorBalance.gain, BalanceRgb.ones);
      expect(identity.lutId, isNull);
      expect(identity.lutMix, 0);
      expect(identity.isIdentity, isTrue);
    });

    test('accepts a well-formed stylized recipe including a LUT', () {
      final grade = recipe(
        shotId: 'b',
        recipeId: 'teal',
        exposureEv: 0.5,
        temperatureKelvin: 5600,
        tint: -8,
        contrast: 1.15,
        saturation: 0.85,
        highlights: -0.2,
        shadows: 0.1,
        colorBalance: ColorBalanceTriple(
          lift: BalanceRgb(r: -0.02, g: 0, b: 0.04),
          gamma: BalanceRgb(r: 1.05, g: 1, b: 0.97),
          gain: BalanceRgb(r: 0.95, g: 1, b: 1.08),
        ),
        lutId: 'teal_orange_cinematic',
        lutMix: 0.65,
      );
      expect(grade.isIdentity, isFalse);
      expect(grade.lutId, 'teal_orange_cinematic');
      expect(grade.lutMix, 0.65);
    });

    test('rejects empty shotId and out-of-range recipe parameters', () {
      expect(
        () => GradeRecipe.identity(shotId: ''),
        throwsCode(gradeRecipeInvalid),
      );
      expect(() => recipe(exposureEv: -6.01), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(exposureEv: 6.01), throwsCode(gradeRecipeInvalid));
      expect(
        () => recipe(temperatureKelvin: 1999.9),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => recipe(temperatureKelvin: 12000.1),
        throwsCode(gradeRecipeInvalid),
      );
      expect(() => recipe(tint: -100.01), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(tint: 100.01), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(contrast: 0.249), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(contrast: 4.01), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(saturation: -0.01), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(saturation: 3.01), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(highlights: -1.01), throwsCode(gradeRecipeInvalid));
      expect(() => recipe(shadows: 1.01), throwsCode(gradeRecipeInvalid));
    });

    test('rejects illegal LUT mix and out-of-range color balance', () {
      expect(
        () => recipe(lutId: null, lutMix: 0.1),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => recipe(lutId: 'a', lutMix: -0.01),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => recipe(lutId: 'a', lutMix: 1.01),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => ColorBalanceTriple(lift: BalanceRgb(r: -1.01, g: 0, b: 0)),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => ColorBalanceTriple(gamma: BalanceRgb(r: 0.09, g: 1, b: 1)),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => ColorBalanceTriple(gain: BalanceRgb(r: 4.01, g: 1, b: 1)),
        throwsCode(gradeRecipeInvalid),
      );
    });

    test('rejects NaN and Infinity on every numeric field', () {
      expect(
        () => recipe(exposureEv: double.nan),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => recipe(exposureEv: double.infinity),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => recipe(saturation: double.negativeInfinity),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => recipe(temperatureKelvin: double.nan),
        throwsCode(gradeRecipeInvalid),
      );
      expect(() => recipe(tint: double.nan), throwsCode(gradeRecipeInvalid));
      expect(
        () => recipe(contrast: double.nan),
        throwsCode(gradeRecipeInvalid),
      );
      expect(
        () => recipe(highlights: double.infinity),
        throwsCode(gradeRecipeInvalid),
      );
      expect(() => recipe(lutMix: double.nan), throwsCode(gradeRecipeInvalid));
      expect(
        () => BalanceRgb(r: double.nan, g: 0, b: 0),
        throwsCode(gradeRecipeInvalid),
      );
    });

    test('folds -0.0 to 0.0 on construction', () {
      final grade = recipe(exposureEv: -0.0, tint: -0.0, highlights: -0.0);
      expect(grade.exposureEv, 0.0);
      expect(grade.exposureEv.isNegative, isFalse);
      expect(grade.tint.isNegative, isFalse);
      expect(grade.highlights.isNegative, isFalse);
    });
  });

  group('GradeRecipe canonical JSON', () {
    test('key order is lexicographic and round-trips byte-identically', () {
      final grade = recipe(
        shotId: 'hero',
        recipeId: 'look_a',
        exposureEv: 0.25,
        temperatureKelvin: 5600,
        tint: -4,
        contrast: 1.1,
        saturation: 0.9,
        highlights: -0.1,
        shadows: 0.05,
        colorBalance: ColorBalanceTriple(
          lift: BalanceRgb(r: 0.01, g: 0, b: -0.02),
        ),
        lutId: 'warm_vintage_fade',
        lutMix: 0.4,
      );
      final encoded = grade.toCanonicalJsonString();
      expectJsonKeyOrder(encoded, [
        'colorBalance',
        'contrast',
        'exposureEv',
        'highlights',
        'lutId',
        'lutMix',
        'recipeId',
        'saturation',
        'shadows',
        'shotId',
        'temperatureKelvin',
        'tint',
      ]);
      final colorKeys = ((jsonDecode(encoded) as Map)['colorBalance'] as Map)
          .keys
          .toList();
      expect(colorKeys, ['gain', 'gamma', 'lift']);
      final liftKeys =
          (((jsonDecode(encoded) as Map)['colorBalance'] as Map)['lift'] as Map)
              .keys
              .toList();
      expect(liftKeys, ['b', 'g', 'r']);
      expect(
        rewindCanonical(
          encoded,
          GradeRecipe.fromJson,
          (v) => v.toCanonicalJsonString(),
        ),
        encoded,
      );
      expect(GradeRecipe.fromJson(grade.toCanonicalJson()), grade);
    });

    test('null recipeId and lutId survive a canonical round trip', () {
      final grade = GradeRecipe.identity(shotId: 'plain');
      final encoded = grade.toCanonicalJsonString();
      expect(encoded, contains('"lutId":null'));
      expect(encoded, contains('"recipeId":null'));
      expect(
        rewindCanonical(
          encoded,
          GradeRecipe.fromJson,
          (v) => v.toCanonicalJsonString(),
        ),
        encoded,
      );
    });
  });

  group('LookMatchPlanner transfer strength', () {
    final hero = recipe(
      shotId: 'hero',
      recipeId: 'hero_look',
      exposureEv: 1.0,
      saturation: 1.4,
      contrast: 1.2,
      temperatureKelvin: 5600,
      tint: -10,
      highlights: -0.2,
      shadows: 0.1,
      lutId: 'teal_orange_cinematic',
      lutMix: 0.8,
    );
    final current = recipe(
      shotId: 'shot_b',
      recipeId: 'shot_b_grade',
      exposureEv: 0.0,
      saturation: 1.0,
      contrast: 1.0,
      temperatureKelvin: 6504,
      tint: 0,
      highlights: 0,
      shadows: 0,
    );

    test(
      'strength 0 keeps the current recipe (or identity) with zero delta',
      () {
        final withCurrent = planTransfers(
          reference: hero,
          targets: [
            LookMatchTargetShot(shotId: 'shot_b', currentRecipe: current),
          ],
          transferStrength: 0,
        );
        expect(withCurrent.totalShots, 1);
        final kept = withCurrent.transfers.single;
        expect(kept.transferredRecipe, current);
        expect(kept.deltaVsCurrent.isZero, isTrue);
        expect(kept.confidenceScore, 1.0);
        expect(kept.skinProtectionApplied, isFalse);
        expect(kept.wasClamped, isFalse);
        expect(kept.transferredRecipe.lutId, isNull);

        final noCurrent = planTransfers(
          reference: hero,
          targets: [LookMatchTargetShot(shotId: 'shot_c')],
          transferStrength: 0,
        );
        final identity = noCurrent.transfers.single;
        expect(identity.transferredRecipe.isIdentity, isTrue);
        expect(identity.transferredRecipe.shotId, 'shot_c');
        expect(identity.deltaVsCurrent.isZero, isTrue);
        expect(identity.confidenceScore, 1.0);
        expect(noCurrent.lutTransferredCount, 0);
      },
    );

    test(
      'strength 1 aligns transferable params with the hero when unclamped',
      () {
        final plan = planTransfers(
          reference: hero,
          targets: [
            LookMatchTargetShot(shotId: 'shot_b', currentRecipe: current),
          ],
          transferStrength: 1,
        );
        final transfer = plan.transfers.single;
        expect(transfer.transferredRecipe.sameTransferableParams(hero), isTrue);
        expect(transfer.transferredRecipe.shotId, 'shot_b');
        expect(transfer.transferredRecipe.recipeId, 'shot_b_grade');
        expect(transfer.transferredRecipe.exposureEv, 1.0);
        expect(transfer.transferredRecipe.saturation, 1.4);
        expect(transfer.transferredRecipe.lutId, 'teal_orange_cinematic');
        expect(transfer.transferredRecipe.lutMix, 0.8);
        expect(transfer.deltaVsCurrent.exposureEv, 1.0);
        expect(transfer.deltaVsCurrent.saturation, closeTo(0.4, 1e-12));
        expect(transfer.deltaVsReference.exposureEv, 0);
        expect(transfer.deltaVsReference.lutIdChanged, isFalse);
        expect(transfer.wasClamped, isFalse);
        expect(transfer.skinProtectionApplied, isFalse);
        expect(plan.lutTransferredCount, 1);
      },
    );

    test('strength 0.5 is the exact midpoint of exposure and saturation', () {
      final plan = planTransfers(
        reference: hero,
        targets: [
          LookMatchTargetShot(shotId: 'shot_b', currentRecipe: current),
        ],
        transferStrength: 0.5,
      );
      final grade = plan.transfers.single.transferredRecipe;
      expect(grade.exposureEv, 0.5);
      expect(grade.saturation, 1.2);
      expect(grade.contrast, 1.1);
      expect(grade.temperatureKelvin, (6504 + 5600) / 2);
      expect(grade.tint, -5);
      expect(grade.highlights, -0.1);
      expect(grade.shadows, 0.05);
      expect(grade.lutId, 'teal_orange_cinematic');
      expect(grade.lutMix, 0.4);
    });
  });

  group('LookMatchPlanner determinism and aggregates', () {
    test('shuffled targets yield identical JSON and Markdown', () {
      final hero = recipe(
        shotId: 'hero',
        recipeId: 'hero_look',
        exposureEv: 0.4,
        saturation: 1.2,
        lutId: 'warm_vintage_fade',
        lutMix: 0.5,
      );
      LookMatchTargetShot target(String id, {double ev = 0, double sat = 1}) {
        return LookMatchTargetShot(
          shotId: id,
          currentRecipe: recipe(shotId: id, exposureEv: ev, saturation: sat),
        );
      }

      final a = target('alpha', ev: 0.0);
      final b = target('bravo', ev: 0.1, sat: 0.9);
      final c = target('charlie', ev: -0.2, sat: 1.1);
      final canonical = planTransfers(
        reference: hero,
        targets: [a, b, c],
        transferStrength: 0.75,
      );
      final shuffled = planTransfers(
        reference: hero,
        targets: [c, a, b],
        transferStrength: 0.75,
      );
      expect(shuffled.transfers.map((t) => t.shotId).toList(), [
        'alpha',
        'bravo',
        'charlie',
      ]);
      expect(
        shuffled.toCanonicalJsonString(),
        canonical.toCanonicalJsonString(),
      );
      expect(shuffled.toMarkdown(), canonical.toMarkdown());
      expect(shuffled, canonical);
    });

    test(
      'plan aggregates and Markdown stay consistent after JSON round trip',
      () {
        final hero = recipe(
          shotId: 'hero',
          exposureEv: 0.6,
          saturation: 1.3,
          lutId: 'teal_orange_cinematic',
          lutMix: 1.0,
        );
        final plan = planTransfers(
          reference: hero,
          referenceStats: shotStats(shotId: 'hero', skinTonePixelRatio: 0.02),
          targets: [
            LookMatchTargetShot(
              shotId: 'zeta',
              currentRecipe: recipe(
                shotId: 'zeta',
                exposureEv: -0.2,
                saturation: 0.8,
              ),
            ),
            LookMatchTargetShot(
              shotId: 'alpha',
              currentRecipe: recipe(shotId: 'alpha'),
            ),
          ],
          transferStrength: 1,
        );
        expect(plan.totalShots, 2);
        expect(plan.transfers.first.shotId, 'alpha');
        expect(plan.meanAbsExposureDelta, closeTo((0.6 + 0.8) / 2, 1e-12));
        expect(plan.maxAbsExposureDelta, closeTo(0.8, 1e-12));
        expect(plan.meanAbsSaturationDelta, closeTo((0.3 + 0.5) / 2, 1e-12));
        expect(plan.maxAbsSaturationDelta, closeTo(0.5, 1e-12));
        expect(plan.lutTransferredCount, 2);
        expect(plan.averageConfidence, inInclusiveRange(0.0, 1.0));

        final encoded = plan.toCanonicalJsonString();
        expectJsonKeyOrder(encoded, [
          'averageConfidence',
          'clampedShotCount',
          'config',
          'lutTransferredCount',
          'maxAbsExposureDelta',
          'maxAbsSaturationDelta',
          'meanAbsExposureDelta',
          'meanAbsSaturationDelta',
          'referenceRecipe',
          'referenceStats',
          'totalShots',
          'transferStrength',
          'transfers',
          'warningShotCount',
        ]);
        expect(
          rewindCanonical(
            encoded,
            LookMatchPlan.fromJson,
            (v) => v.toCanonicalJsonString(),
          ),
          encoded,
        );
        final restored = LookMatchPlan.fromJson(plan.toCanonicalJson());
        expect(restored, plan);
        expect(restored.toMarkdown(), plan.toMarkdown());
        expect(
          plan.toMarkdown(),
          contains('# Look-Match / Grade Recipe Transfer Plan'),
        );
        expect(plan.toMarkdown(), contains('`hero`'));
        expect(plan.toMarkdown(), contains('`alpha`'));
        expect(plan.toMarkdown(), contains('`zeta`'));
        expect(plan.toMarkdown(), contains('teal_orange_cinematic'));
        expect(plan.toMarkdown().endsWith('\n'), isTrue);
        expect(plan.toMarkdown(), plan.toMarkdown());
      },
    );
  });

  group('LookMatchPlanner warnings, clamps and skin protection', () {
    test('large saturation or exposure spans emit warnings', () {
      final plan = planTransfers(
        reference: recipe(shotId: 'hero', exposureEv: 2.0, saturation: 2.2),
        targets: [
          LookMatchTargetShot(
            shotId: 'dark',
            currentRecipe: recipe(shotId: 'dark', exposureEv: 0, saturation: 1),
          ),
        ],
        transferStrength: 1,
      );
      final codes = plan.transfers.single.warnings.map((w) => w.code).toList();
      expect(codes, contains(lookMatchExtremeExposureCode));
      expect(codes, contains(lookMatchExtremeSaturationCode));
      expect(plan.warningShotCount, 1);
      expect(
        plan.transfers.single.warnings.every((w) => w.messageZh.isNotEmpty),
        isTrue,
      );
      expect(
        plan.transfers.single.warnings.every((w) => w.messageEn.isNotEmpty),
        isTrue,
      );
    });

    test('max single-step clamp records dimensions and caps the result', () {
      final plan = planTransfers(
        reference: recipe(
          shotId: 'hero',
          exposureEv: 3.0,
          saturation: 2.5,
          contrast: 2.0,
          temperatureKelvin: 4000,
        ),
        targets: [
          LookMatchTargetShot(
            shotId: 'plain',
            currentRecipe: GradeRecipe.identity(shotId: 'plain'),
          ),
        ],
        transferStrength: 1,
        config: LookMatchConfig(
          gradeMaxExposureEvDelta: 0.5,
          gradeMaxSaturationDelta: 0.25,
          gradeMaxContrastDelta: 0.2,
          gradeMaxTemperatureKelvinDelta: 300,
        ),
      );
      final transfer = plan.transfers.single;
      expect(transfer.wasClamped, isTrue);
      expect(
        transfer.clampedDimensions,
        containsAll([
          'contrast',
          'exposureEv',
          'saturation',
          'temperatureKelvin',
        ]),
      );
      expect(transfer.transferredRecipe.exposureEv, 0.5);
      expect(transfer.transferredRecipe.saturation, 1.25);
      expect(transfer.transferredRecipe.contrast, 1.2);
      expect(transfer.transferredRecipe.temperatureKelvin, 6204);
      expect(
        transfer.warnings.map((w) => w.code),
        contains(lookMatchTransferClampedCode),
      );
      expect(plan.clampedShotCount, 1);
      expect(
        transfer.transferredRecipe.sameTransferableParams(
          recipe(
            shotId: 'hero',
            exposureEv: 3.0,
            saturation: 2.5,
            contrast: 2.0,
            temperatureKelvin: 4000,
          ),
        ),
        isFalse,
      );
    });

    test(
      'high skin-tone ratio attenuates extreme temperature and saturation',
      () {
        final hero = recipe(
          shotId: 'hero',
          temperatureKelvin: 4000,
          tint: 30,
          saturation: 2.0,
        );
        final unprotected = planTransfers(
          reference: hero,
          targets: [
            LookMatchTargetShot(
              shotId: 'face',
              currentRecipe: GradeRecipe.identity(shotId: 'face'),
              stats: shotStats(shotId: 'face', skinTonePixelRatio: 0.4),
            ),
          ],
          transferStrength: 1,
          config: LookMatchConfig(skinProtectionEnabled: false),
        );
        final protected = planTransfers(
          reference: hero,
          targets: [
            LookMatchTargetShot(
              shotId: 'face',
              currentRecipe: GradeRecipe.identity(shotId: 'face'),
              stats: shotStats(shotId: 'face', skinTonePixelRatio: 0.4),
            ),
          ],
          transferStrength: 1,
          config: LookMatchConfig(skinProtectionEnabled: true),
        );
        final raw = unprotected.transfers.single.transferredRecipe;
        final guarded = protected.transfers.single;
        expect(guarded.skinProtectionApplied, isTrue);
        expect(
          guarded.warnings.map((w) => w.code),
          contains(lookMatchSkinProtectionLimitedCode),
        );
        expect(
          (guarded.transferredRecipe.saturation - 1.0).abs(),
          lessThan((raw.saturation - 1.0).abs()),
        );
        expect(
          (guarded.transferredRecipe.temperatureKelvin -
                  identityTemperatureKelvin)
              .abs(),
          lessThan((raw.temperatureKelvin - identityTemperatureKelvin).abs()),
        );
        expect(
          (guarded.transferredRecipe.tint - 0.0).abs(),
          lessThan((raw.tint - 0.0).abs()),
        );
        expect(unprotected.transfers.single.skinProtectionApplied, isFalse);
      },
    );
  });

  group('LookMatchPlanner LUT migration', () {
    test('reference LUT is mixed by strength and omitted at strength 0', () {
      final hero = recipe(
        shotId: 'hero',
        lutId: 'teal_orange_cinematic',
        lutMix: 1.0,
      );
      final zero = planTransfers(
        reference: hero,
        targets: [LookMatchTargetShot(shotId: 'x')],
        transferStrength: 0,
      ).transfers.single.transferredRecipe;
      expect(zero.lutId, isNull);
      expect(zero.lutMix, 0);

      final half = planTransfers(
        reference: hero,
        targets: [LookMatchTargetShot(shotId: 'x')],
        transferStrength: 0.5,
      ).transfers.single.transferredRecipe;
      expect(half.lutId, 'teal_orange_cinematic');
      expect(half.lutMix, 0.5);

      final full = planTransfers(
        reference: hero,
        targets: [LookMatchTargetShot(shotId: 'x')],
        transferStrength: 1,
      ).transfers.single.transferredRecipe;
      expect(full.lutId, 'teal_orange_cinematic');
      expect(full.lutMix, 1.0);
    });

    test('same LUT id lerps mix from the current value', () {
      final hero = recipe(shotId: 'hero', lutId: 'shared', lutMix: 1.0);
      final target = recipe(shotId: 'y', lutId: 'shared', lutMix: 0.2);
      final half = planTransfers(
        reference: hero,
        targets: [LookMatchTargetShot(shotId: 'y', currentRecipe: target)],
        transferStrength: 0.5,
      ).transfers.single.transferredRecipe;
      expect(half.lutId, 'shared');
      expect(half.lutMix, closeTo(0.6, 1e-12));
    });
  });

  group('LookMatchPlanner input guards', () {
    test(
      'rejects empty shotId, duplicate targets and out-of-range strength',
      () {
        final planner = LookMatchPlanner();
        final hero = GradeRecipe.identity(shotId: 'hero');
        expect(
          () => LookMatchTargetShot(shotId: ''),
          throwsCode(lookMatchInvalid),
        );
        expect(
          () => planner.plan(
            referenceRecipe: hero,
            targets: [
              LookMatchTargetShot(shotId: 'a'),
              LookMatchTargetShot(shotId: 'a'),
            ],
            transferStrength: 1,
          ),
          throwsCode(lookMatchInvalid),
        );
        expect(
          () => planner.plan(
            referenceRecipe: hero,
            targets: [LookMatchTargetShot(shotId: 'a')],
            transferStrength: -0.01,
          ),
          throwsCode(lookMatchInvalid),
        );
        expect(
          () => planner.plan(
            referenceRecipe: hero,
            targets: [LookMatchTargetShot(shotId: 'a')],
            transferStrength: 1.01,
          ),
          throwsCode(lookMatchInvalid),
        );
        expect(
          () => planner.plan(
            referenceRecipe: hero,
            targets: [LookMatchTargetShot(shotId: 'a')],
            transferStrength: double.nan,
          ),
          throwsCode(lookMatchInvalid),
        );
        expect(
          () => LookMatchTargetShot(
            shotId: 'a',
            currentRecipe: GradeRecipe.identity(shotId: 'b'),
          ),
          throwsCode(lookMatchInvalid),
        );
        expect(
          () => LookMatchTargetShot(
            shotId: 'a',
            stats: shotStats(shotId: 'b'),
          ),
          throwsCode(lookMatchInvalid),
        );
      },
    );

    test('empty target list is a valid high-confidence empty plan', () {
      final plan = planTransfers(targets: const [], transferStrength: 1);
      expect(plan.totalShots, 0);
      expect(plan.transfers, isEmpty);
      expect(plan.averageConfidence, 1.0);
      expect(plan.meanAbsExposureDelta, 0);
      expect(plan.toMarkdown(), contains('*(no transfers)*'));
    });

    test('config and warning JSON round-trip with lexicographic keys', () {
      final config = LookMatchConfig(gradeMaxExposureEvDelta: 1.25);
      final encoded = config.toCanonicalJsonString();
      expect(
        rewindCanonical(
          encoded,
          LookMatchConfig.fromJson,
          (v) => v.toCanonicalJsonString(),
        ),
        encoded,
      );
      expect(LookMatchConfig.fromJson(config.toCanonicalJson()), config);

      final warning = LookMatchWarning(
        code: lookMatchExtremeExposureCode,
        messageEn: 'too far',
        messageZh: '过远',
      );
      expect(
        rewindCanonical(
          warning.toCanonicalJsonString(),
          LookMatchWarning.fromJson,
          (v) => v.toCanonicalJsonString(),
        ),
        warning.toCanonicalJsonString(),
      );
    });
  });

  group('LookMatchShotStats 17.02 adapter', () {
    test('adapts ShotExposureWhiteBalanceStats without mutating it', () {
      final source = ShotExposureWhiteBalanceStats(
        shotId: 's1',
        meanR: 0.2,
        meanG: 0.18,
        meanB: 0.16,
        stdR: 0.04,
        stdG: 0.04,
        stdB: 0.04,
        temperatureKelvin: 5600,
        tint: 4,
        exposureEv: 0.3,
        shadowPercentile: 0.1,
        midtonePercentile: 0.2,
        highlightPercentile: 0.8,
        skinTonePixelRatio: 0.15,
      );
      final adapted = LookMatchShotStats.fromExposureWhiteBalanceStats(source);
      expect(adapted.shotId, 's1');
      expect(adapted.meanR, 0.2);
      expect(adapted.meanG, 0.18);
      expect(adapted.meanB, 0.16);
      expect(adapted.temperatureKelvin, 5600);
      expect(adapted.tint, 4);
      expect(adapted.exposureEv, 0.3);
      expect(adapted.skinTonePixelRatio, 0.15);
      expect(source.skinTonePixelRatio, 0.15);
    });
  });
}
