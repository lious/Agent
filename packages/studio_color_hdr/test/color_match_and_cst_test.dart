import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void expectRgb(Rgb actual, Rgb expected, {double eps = 1e-12}) {
  expect(actual.r, closeTo(expected.r, eps), reason: 'R');
  expect(actual.g, closeTo(expected.g, eps), reason: 'G');
  expect(actual.b, closeTo(expected.b, eps), reason: 'B');
}

Matcher throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

double rgbDistance(Rgb a, Rgb b) {
  final dR = a.r - b.r;
  final dG = a.g - b.g;
  final dB = a.b - b.b;
  return dR * dR + dG * dG + dB * dB;
}

TonalZoneStats zone({
  required double r,
  required double g,
  required double b,
  double std = 0.02,
}) => TonalZoneStats(
  meanR: r,
  meanG: g,
  meanB: b,
  stdR: std,
  stdG: std,
  stdB: std,
);

ShotColorStats shot({
  required TonalZoneStats shadows,
  required TonalZoneStats midtones,
  required TonalZoneStats highlights,
}) => ShotColorStats(
  shadows: shadows,
  midtones: midtones,
  highlights: highlights,
);

void main() {
  group('ColorSpaceTransformSpec encodings and presets', () {
    test('canonical specs cover the six named encodings / mappings', () {
      expect(ColorSpaceTransformSpec.canonicalSpecs, hasLength(6));
      expect(ColorEncodingId.values, hasLength(6));

      expect(ColorSpaceTransformSpec.rec709.source, ColorEncodingId.rec709);
      expect(ColorSpaceTransformSpec.rec709.destination, ColorEncodingId.rec709);
      expect(ColorSpaceTransformSpec.rec709.isIdentity, isTrue);
      expect(ColorSpaceTransformSpec.rec709.gamutCompressionRequired, isFalse);
      expect(ColorSpaceTransformSpec.rec709.hdrToneMappingRequired, isFalse);
      expect(ColorSpaceTransformSpec.rec709.gamutWarningLevel, GamutWarningLevel.none);
      expect(ColorSpaceTransformSpec.rec709.isVendorLut, isFalse);

      expect(ColorSpaceTransformSpec.srgb.source, ColorEncodingId.srgb);
      expect(ColorSpaceTransformSpec.srgb.destination, ColorEncodingId.srgb);
      expect(ColorSpaceTransformSpec.srgb.sourceGamut, ColorGamutId.rec709);
      expect(ColorSpaceTransformSpec.srgb.isIdentity, isTrue);

      expect(ColorSpaceTransformSpec.displayP3.source, ColorEncodingId.displayP3);
      expect(ColorSpaceTransformSpec.displayP3.isIdentity, isTrue);
      expect(ColorSpaceTransformSpec.displayP3.sourceGamut, ColorGamutId.displayP3);

      expect(ColorSpaceTransformSpec.rec2020Hlg.source, ColorEncodingId.rec2020Hlg);
      expect(ColorSpaceTransformSpec.rec2020Hlg.sourceTransfer, TransferFunctionId.hlgAribB67);
      expect(ColorSpaceTransformSpec.rec2020Hlg.isIdentity, isTrue);

      expect(ColorSpaceTransformSpec.rec2020Pq.source, ColorEncodingId.rec2020Pq);
      expect(ColorSpaceTransformSpec.rec2020Pq.sourceTransfer, TransferFunctionId.pqSt2084);
      expect(ColorSpaceTransformSpec.rec2020Pq.isIdentity, isTrue);

      expect(ColorSpaceTransformSpec.logToRec709.id, 'log-to-rec709');
      expect(ColorSpaceTransformSpec.logToRec709.source, ColorEncodingId.genericLog);
      expect(ColorSpaceTransformSpec.logToRec709.destination, ColorEncodingId.rec709);
      expect(ColorSpaceTransformSpec.logToRec709.isVendorLut, isFalse);
      expect(ColorSpaceTransformSpec.logToRec709.isParameterizedMathSpec, isTrue);
      expect(ColorSpaceTransformSpec.logToRec709.hdrToneMappingRequired, isTrue);
      expect(ColorSpaceTransformSpec.logToRec709.gamutCompressionRequired, isFalse);
      expect(
        ColorSpaceTransformSpec.logToRec709.gamutWarningCode,
        logToRec709TransferCode,
      );
      expect(
        ColorSpaceTransformSpec.logToRec709.warningMessageEn.toLowerCase(),
        contains('not a camera-vendor lut'),
      );
      expect(ColorSpaceTransformSpec.logToRec709.warningMessageZh, contains('并非'));
      expect(ColorSpaceTransformSpec.logToRec709.logParams, GenericLogParams.standard);
    });

    test('built-in registry serves SDR, wide-gamut, HDR and log presets', () {
      expect(ColorSpaceTransformSpec.preset('rec709'), ColorSpaceTransformSpec.rec709);
      expect(ColorSpaceTransformSpec.preset('srgb-to-rec709').transferConversionRequired, isTrue);
      expect(ColorSpaceTransformSpec.preset('srgb-to-rec709').gamutCompressionRequired, isFalse);
      expect(ColorSpaceTransformSpec.preset('rec709-to-srgb').gamutCompressionRequired, isFalse);
      expect(
        ColorSpaceTransformSpec.preset('display-p3-to-rec709'),
        ColorSpaceTransformSpec.displayP3ToRec709,
      );
      expect(
        ColorSpaceTransformSpec.preset('rec2020-hlg-to-rec709'),
        ColorSpaceTransformSpec.rec2020HlgToRec709,
      );
      expect(
        ColorSpaceTransformSpec.preset('rec2020-pq-to-rec709'),
        ColorSpaceTransformSpec.rec2020PqToRec709,
      );
      expect(ColorSpaceTransformSpec.preset('log-to-rec709'), ColorSpaceTransformSpec.logToRec709);
      expect(() => ColorSpaceTransformSpec.preset('adobe-cc-lut'), throwsCode(colorSpaceTransformInvalid));
    });

    test('narrow-to-wide vs wide-to-narrow vs HDR-to-SDR warning flags', () {
      final narrowToWide = ColorSpaceTransformSpec.rec709ToDisplayP3;
      expect(narrowToWide.gamutCompressionRequired, isFalse);
      expect(narrowToWide.hdrToneMappingRequired, isFalse);
      expect(narrowToWide.gamutWarningLevel, GamutWarningLevel.info);
      expect(narrowToWide.gamutWarningCode, destinationWiderGamutCode);

      final wideToNarrow = ColorSpaceTransformSpec.displayP3ToRec709;
      expect(wideToNarrow.gamutCompressionRequired, isTrue);
      expect(wideToNarrow.hdrToneMappingRequired, isFalse);
      expect(wideToNarrow.gamutWarningLevel, GamutWarningLevel.warning);
      expect(wideToNarrow.gamutWarningCode, gamutCompressionRequiredCode);
      expect(wideToNarrow.warningMessageZh, contains('色域'));

      final hlg = ColorSpaceTransformSpec.rec2020HlgToRec709;
      expect(hlg.gamutCompressionRequired, isTrue);
      expect(hlg.hdrToneMappingRequired, isTrue);
      expect(hlg.gamutWarningLevel, GamutWarningLevel.high);
      expect(hlg.gamutWarningCode, gamutAndHdrMappingRequiredCode);

      final pq = ColorSpaceTransformSpec.rec2020PqToRec709;
      expect(pq.gamutCompressionRequired, isTrue);
      expect(pq.hdrToneMappingRequired, isTrue);
      expect(pq.gamutWarningLevel, GamutWarningLevel.high);
      expect(pq.gamutWarningCode, gamutAndHdrMappingRequiredCode);

      final sdrSdr = ColorSpaceTransformSpec.srgbToRec709;
      expect(sdrSdr.gamutCompressionRequired, isFalse);
      expect(sdrSdr.hdrToneMappingRequired, isFalse);
      expect(sdrSdr.transferConversionRequired, isTrue);
      expect(sdrSdr.gamutWarningLevel, GamutWarningLevel.none);
    });

    test('sample-level legal gamut checks flag out-of-gamut wide primaries', () {
      final p3To709 = ColorSpaceTransformSpec.displayP3ToRec709;
      final white = p3To709.diagnoseLinearSample(const Rgb(1, 1, 1));
      expect(white.outOfDestinationGamut, isFalse);
      expectRgb(white.converted, const Rgb(1, 1, 1), eps: 1e-12);

      final p3Red = p3To709.diagnoseLinearSample(const Rgb(1, 0, 0));
      expect(p3Red.outOfDestinationGamut, isTrue);
      expect(p3Red.converted.r, greaterThan(1));
      expect(p3Red.converted.g, lessThan(0));
      expect(p3Red.clippedChannels, greaterThan(0));
      expect(p3Red.warningCode, gamutCompressionRequiredCode);
      expect(p3To709.isInLegalRange(p3Red.clipped), isTrue);

      final rec709ToP3 = ColorSpaceTransformSpec.rec709ToDisplayP3;
      final rec709Red = rec709ToP3.diagnoseLinearSample(const Rgb(1, 0, 0));
      expect(rec709Red.outOfDestinationGamut, isFalse);
      expect(rec709ToP3.isInLegalRange(rec709Red.converted), isTrue);

      final rec2020To709 = ColorSpaceTransformSpec.rec2020PqToRec709;
      final rec2020Red = rec2020To709.diagnoseLinearSample(const Rgb(1, 0, 0));
      expect(rec2020Red.outOfDestinationGamut, isTrue);
      expect(rec2020Red.warningCode, gamutAndHdrMappingRequiredCode);

      final logSpec = ColorSpaceTransformSpec.logToRec709;
      final midGrey = logSpec.logParams!.toLinear(0.5);
      expect(midGrey, closeTo(0.18, 1e-12));
      expect(logSpec.logParams!.fromLinear(0.18), closeTo(0.5, 1e-12));
      final highlightLinear = logSpec.decodeToLinear(0.85);
      expect(highlightLinear, greaterThan(1));
      final logHighlight = logSpec.diagnoseLinearSample(Rgb(highlightLinear, highlightLinear, highlightLinear));
      expect(logHighlight.outOfDestinationGamut, isTrue);
    });

    test('JSON round-trip is deterministic for all six canonical specs and presets', () {
      final specs = [
        ...ColorSpaceTransformSpec.canonicalSpecs,
        ColorSpaceTransformSpec.srgbToRec709,
        ColorSpaceTransformSpec.displayP3ToRec709,
        ColorSpaceTransformSpec.rec709ToDisplayP3,
        ColorSpaceTransformSpec.rec2020HlgToRec709,
        ColorSpaceTransformSpec.rec2020PqToRec709,
        ColorSpaceTransformSpec(
          source: ColorEncodingId.genericLog,
          destination: ColorEncodingId.rec709,
          id: 'log-to-rec709-custom',
          logParams: GenericLogParams(stopRange: 14, midGreyLinear: 0.2),
        ),
      ];
      for (final spec in specs) {
        final decoded = ColorSpaceTransformSpec.fromJson(spec.toJson());
        expect(decoded, spec, reason: spec.id);
        expect(decoded.toJson(), spec.toJson(), reason: spec.id);
      }
    });

    test('fromJson rejects illegal encodings, vendor-LUT flags and non-finite log params', () {
      expect(
        () => ColorSpaceTransformSpec.fromJson({'source': 'acescg', 'destination': 'rec709'}),
        throwsCode(colorSpaceTransformInvalid),
      );
      expect(
        () => ColorSpaceTransformSpec.fromJson({
          'source': 'rec709',
          'destination': 'rec709',
          'isVendorLut': true,
        }),
        throwsCode(colorSpaceTransformInvalid),
      );
      expect(
        () => GenericLogParams(stopRange: double.nan),
        throwsCode(colorSpaceTransformInvalid),
      );
      expect(
        () => GenericLogParams(midGreyLinear: 0),
        throwsCode(colorSpaceTransformInvalid),
      );
      expect(
        () => GenericLogParams.fromJson({
          'curveId': 'genericLog',
          'stopRange': double.infinity,
          'midGreyLinear': 0.18,
        }),
        throwsCode(colorSpaceTransformInvalid),
      );
      expect(
        () => ColorSpaceTransformSpec(
          source: ColorEncodingId.rec709,
          destination: ColorEncodingId.srgb,
          logParams: GenericLogParams.standard,
        ),
        throwsCode(colorSpaceTransformInvalid),
      );
    });
  });

  group('ShotColorStats', () {
    test('rejects non-finite or out-of-range means and negative stddev', () {
      TonalZoneStats valid() => zone(r: 0.2, g: 0.2, b: 0.2);
      expect(
        () => TonalZoneStats(
          meanR: double.nan,
          meanG: 0.2,
          meanB: 0.2,
          stdR: 0,
          stdG: 0,
          stdB: 0,
        ),
        throwsCode(shotColorStatsInvalid),
      );
      expect(
        () => TonalZoneStats(
          meanR: 1.2,
          meanG: 0.2,
          meanB: 0.2,
          stdR: 0,
          stdG: 0,
          stdB: 0,
        ),
        throwsCode(shotColorStatsInvalid),
      );
      expect(
        () => TonalZoneStats(
          meanR: 0.2,
          meanG: 0.2,
          meanB: 0.2,
          stdR: -0.01,
          stdG: 0,
          stdB: 0,
        ),
        throwsCode(shotColorStatsInvalid),
      );
      expect(
        () => ShotColorStats(
          shadows: valid(),
          midtones: valid(),
          highlights: valid(),
          meanLuma: double.infinity,
        ),
        throwsCode(shotColorStatsInvalid),
      );
    });

    test('fromRgbSamples builds deterministic zone stats and JSON round-trips', () {
      const samples = [
        Rgb(0.04, 0.05, 0.08),
        Rgb(0.06, 0.07, 0.10),
        Rgb(0.40, 0.38, 0.42),
        Rgb(0.48, 0.50, 0.46),
        Rgb(0.82, 0.84, 0.78),
        Rgb(0.90, 0.88, 0.80),
      ];
      final stats = ShotColorStats.fromRgbSamples(samples);
      expect(stats.shadows.meanR, closeTo(0.05, 1e-12));
      expect(stats.shadows.meanG, closeTo(0.06, 1e-12));
      expect(stats.shadows.meanB, closeTo(0.09, 1e-12));
      expect(stats.midtones.meanR, closeTo(0.44, 1e-12));
      expect(stats.highlights.meanR, closeTo(0.86, 1e-12));
      expect(stats.shadows.stdR, greaterThan(0));
      expect(stats.meanLuma, inInclusiveRange(0.0, 1.0));
      expect(stats.meanSaturation, inInclusiveRange(0.0, 1.0));

      final decoded = ShotColorStats.fromJson(stats.toJson());
      expect(decoded, stats);
      expect(decoded.toJson(), stats.toJson());

      expect(
        () => ShotColorStats.fromRgbSamples(const []),
        throwsCode(shotColorStatsInvalid),
      );
      expect(
        () => ShotColorStats.fromRgbSamples(const [Rgb(double.nan, 0, 0)]),
        throwsCode(shotColorStatsInvalid),
      );
    });
  });

  group('ShotColorMatcher', () {
    const matcher = ShotColorMatcher();

    final coolDark = shot(
      shadows: zone(r: 0.08, g: 0.10, b: 0.16),
      midtones: zone(r: 0.28, g: 0.32, b: 0.42),
      highlights: zone(r: 0.55, g: 0.62, b: 0.75),
    );
    final warmBright = shot(
      shadows: zone(r: 0.14, g: 0.11, b: 0.08),
      midtones: zone(r: 0.48, g: 0.42, b: 0.32),
      highlights: zone(r: 0.88, g: 0.80, b: 0.68),
    );

    test('identical source and reference yield identity grade parameters', () {
      final result = matcher.match(source: coolDark, reference: coolDark);
      expect(result.params.isIdentity, isTrue);
      expectRgb(result.params.lift, const Rgb(0, 0, 0));
      expectRgb(result.params.gamma, const Rgb(1, 1, 1));
      expectRgb(result.params.gain, const Rgb(1, 1, 1));
      expect(result.params.saturation, 1);
      expect(result.clamped, isFalse);
      expectRgb(result.applyToRgb(0.28, 0.32, 0.42), coolDark.midtones.mean);
      expectRgb(result.applyToRgb(0.08, 0.10, 0.16), coolDark.shadows.mean);
    });

    test('strength 0 is a strict identity regardless of source/reference gap', () {
      final result = matcher.match(
        source: coolDark,
        reference: warmBright,
        strength: 0,
      );
      expect(result.params.isIdentity, isTrue);
      expectRgb(result.params.lift, const Rgb(0, 0, 0));
      expectRgb(result.params.gamma, const Rgb(1, 1, 1));
      expectRgb(result.params.gain, const Rgb(1, 1, 1));
      expect(result.params.saturation, 1.0);
      expectRgb(result.applyToRgb(0.55, 0.62, 0.75), coolDark.highlights.mean);
    });

    test('strength interpolates monotonically from 0 to 0.5 to 1.0', () {
      final zero = matcher.match(source: coolDark, reference: warmBright, strength: 0);
      final half = matcher.match(source: coolDark, reference: warmBright, strength: 0.5);
      final full = matcher.match(source: coolDark, reference: warmBright, strength: 1);
      expect(zero.params.isIdentity, isTrue);
      expect(full.params.isIdentity, isFalse);

      void expectMid(double a, double mid, double b, String label) {
        expect(mid, closeTo((a + b) / 2, 1e-12), reason: label);
        if (b >= a) {
          expect(mid, greaterThanOrEqualTo(a), reason: label);
          expect(mid, lessThanOrEqualTo(b), reason: label);
        } else {
          expect(mid, lessThanOrEqualTo(a), reason: label);
          expect(mid, greaterThanOrEqualTo(b), reason: label);
        }
      }

      expectMid(zero.params.lift.r, half.params.lift.r, full.params.lift.r, 'lift.r');
      expectMid(zero.params.lift.g, half.params.lift.g, full.params.lift.g, 'lift.g');
      expectMid(zero.params.lift.b, half.params.lift.b, full.params.lift.b, 'lift.b');
      expectMid(zero.params.gain.r, half.params.gain.r, full.params.gain.r, 'gain.r');
      expectMid(zero.params.gamma.r, half.params.gamma.r, full.params.gamma.r, 'gamma.r');
      expectMid(
        zero.params.saturation,
        half.params.saturation,
        full.params.saturation,
        'saturation',
      );

      final quarter = matcher.match(source: coolDark, reference: warmBright, strength: 0.25);
      final threeQuarter = matcher.match(
        source: coolDark,
        reference: warmBright,
        strength: 0.75,
      );
      expect(quarter.params.lift.r, closeTo(full.params.lift.r * 0.25, 1e-12));
      expect(threeQuarter.params.gain.b, closeTo(1 + (full.params.gain.b - 1) * 0.75, 1e-12));
    });

    test('near-zero and zero highlight means do not divide by zero', () {
      final blackHighlights = shot(
        shadows: zone(r: 0, g: 0, b: 0, std: 0),
        midtones: zone(r: 0.2, g: 0.2, b: 0.2, std: 0),
        highlights: zone(r: 0, g: 0, b: 0, std: 0),
      );
      final tinyHighlights = shot(
        shadows: zone(r: 0.01, g: 0.01, b: 0.01, std: 0),
        midtones: zone(r: 0.2, g: 0.2, b: 0.2, std: 0),
        highlights: zone(r: 1e-12, g: 1e-12, b: 1e-12, std: 0),
      );
      final bright = shot(
        shadows: zone(r: 0.1, g: 0.1, b: 0.1, std: 0),
        midtones: zone(r: 0.5, g: 0.5, b: 0.5, std: 0),
        highlights: zone(r: 0.9, g: 0.9, b: 0.9, std: 0),
      );
      final zeroMeans = matcher.match(source: blackHighlights, reference: bright);
      expect(zeroMeans.params.gain.r.isFinite, isTrue);
      expect(zeroMeans.params.gain.r, equals(ColorMatchClampLimits.gainMax));
      expect(zeroMeans.params.parameterClamped, isTrue);

      final tinyMeans = matcher.match(source: tinyHighlights, reference: bright);
      expect(tinyMeans.params.gain.r.isFinite, isTrue);
      expect(tinyMeans.params.parameterClamped, isTrue);
    });

    test('matching a cool dark source to a warm bright reference reduces zone error', () {
      final result = matcher.match(
        source: coolDark,
        reference: warmBright,
        strength: 1,
      );
      expect(result.params.lift.r, greaterThan(0));
      expect(result.params.lift.b, lessThan(0));
      expect(result.params.gain.r, greaterThan(1));
      expect(result.params.gain.b, lessThan(result.params.gain.r));

      var before = 0.0;
      var after = 0.0;
      for (final tonal in TonalZone.values) {
        final src = coolDark.zone(tonal).mean;
        final ref = warmBright.zone(tonal).mean;
        final applied = result.applyToRgb(src.r, src.g, src.b);
        final d0 = rgbDistance(src, ref);
        final d1 = rgbDistance(applied, ref);
        expect(d1, lessThan(d0), reason: tonal.name);
        before += d0;
        after += d1;
      }
      expect(after, lessThan(before * 0.5));
    });

    test('extreme values clamp to the legal gamut and raise warnings', () {
      final extremeSource = shot(
        shadows: zone(r: 0.01, g: 0.01, b: 0.20, std: 0),
        midtones: zone(r: 0.05, g: 0.05, b: 0.40, std: 0),
        highlights: zone(r: 0.08, g: 0.08, b: 0.90, std: 0),
      );
      final extremeReference = shot(
        shadows: zone(r: 0.85, g: 0.80, b: 0.01, std: 0),
        midtones: zone(r: 0.92, g: 0.88, b: 0.05, std: 0),
        highlights: zone(r: 0.99, g: 0.97, b: 0.08, std: 0),
      );
      final result = matcher.match(
        source: extremeSource,
        reference: extremeReference,
        strength: 1,
        targetSpec: ColorSpaceTransformSpec.displayP3ToRec709,
      );
      expect(result.params.parameterClamped, isTrue);
      expect(result.clamped, isTrue);
      expect(result.gamutWarning, isTrue);
      expect(result.targetSpec.gamutCompressionRequired, isTrue);

      final applied = result.applyToRgbSample(const Rgb(0.08, 0.08, 0.90));
      expect(applied.rgb.r, inInclusiveRange(0.0, 1.0));
      expect(applied.rgb.g, inInclusiveRange(0.0, 1.0));
      expect(applied.rgb.b, inInclusiveRange(0.0, 1.0));

      expect(
        () => matcher.match(source: coolDark, reference: warmBright, strength: -0.1),
        throwsCode(shotColorMatchInvalid),
      );
      expect(
        () => matcher.match(source: coolDark, reference: warmBright, strength: 1.1),
        throwsCode(shotColorMatchInvalid),
      );
      expect(
        () => matcher.match(
          source: coolDark,
          reference: warmBright,
          strength: double.nan,
        ),
        throwsCode(shotColorMatchInvalid),
      );
    });

    test('result JSON round-trip preserves grade parameters and context', () {
      final result = matcher.match(
        source: coolDark,
        reference: warmBright,
        strength: 0.5,
        targetSpec: ColorSpaceTransformSpec.rec2020PqToRec709,
      );
      expect(result.gamutWarning, isTrue);
      final decoded = ShotColorMatchResult.fromJson(result.toJson());
      expect(decoded, result);
      expect(decoded.toJson(), result.toJson());
      expectRgb(decoded.params.lift, result.params.lift);
      expectRgb(decoded.params.gamma, result.params.gamma);
      expectRgb(decoded.params.gain, result.params.gain);
      expect(decoded.params.saturation, result.params.saturation);
      expectRgb(
        decoded.applyToRgb(0.28, 0.32, 0.42),
        result.applyToRgb(0.28, 0.32, 0.42),
      );
    });
  });
}
