import 'dart:convert';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void expectRgb(Rgb actual, Rgb expected, {double eps = 1e-12}) {
  expect(actual.r, closeTo(expected.r, eps), reason: 'R');
  expect(actual.g, closeTo(expected.g, eps), reason: 'G');
  expect(actual.b, closeTo(expected.b, eps), reason: 'B');
}

void expectInUnitGamut(Rgb rgb) {
  expect(rgb.r, inInclusiveRange(0.0, 1.0), reason: 'R');
  expect(rgb.g, inInclusiveRange(0.0, 1.0), reason: 'G');
  expect(rgb.b, inInclusiveRange(0.0, 1.0), reason: 'B');
}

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

void main() {
  group('FilmGrainSpec gauge scale and envelope', () {
    test('8mm > 16mm > 35mm > 65mm grain scale is strictly monotone', () {
      final mm8 = FilmGrainSpec(gauge: FilmGauge.mm8, intensity: 1, seed: 7);
      final mm16 = FilmGrainSpec(gauge: FilmGauge.mm16, intensity: 1, seed: 7);
      final mm35 = FilmGrainSpec(gauge: FilmGauge.mm35, intensity: 1, seed: 7);
      final mm65 = FilmGrainSpec(gauge: FilmGauge.mm65, intensity: 1, seed: 7);
      expect(mm8.grainScale, greaterThan(mm16.grainScale));
      expect(mm16.grainScale, greaterThan(mm35.grainScale));
      expect(mm35.grainScale, greaterThan(mm65.grainScale));
      expect(mm8.grainSizePx, equals(mm8.grainScale));
      expect(FilmGrainSpec.cellSizeFor(FilmGauge.mm35), 0.0125);
    });

    test('shadow and highlight responses scale the grain envelope', () {
      final shadows = FilmGrainSpec(
        intensity: 1,
        seed: 11,
        shadowResponse: 2,
        midtoneResponse: 1,
        highlightResponse: 0.25,
      );
      final highlights = FilmGrainSpec(
        intensity: 1,
        seed: 11,
        shadowResponse: 0.25,
        midtoneResponse: 1,
        highlightResponse: 2,
      );
      expect(shadows.envelope(0), closeTo(2, 1e-12));
      expect(shadows.envelope(0.5), closeTo(1, 1e-12));
      expect(shadows.envelope(1), closeTo(0.25, 1e-12));
      expect(highlights.envelope(1), closeTo(2, 1e-12));
      final low = shadows.sample(0.31, 0.44, 0, 0.0);
      final highOnShadowCurve = shadows.sample(0.31, 0.44, 0, 1.0);
      expect(low.r.abs(), greaterThan(highOnShadowCurve.r.abs()));
      final high = highlights.sample(0.31, 0.44, 0, 1.0);
      final lowOnHighlightCurve = highlights.sample(0.31, 0.44, 0, 0.0);
      expect(high.r.abs(), greaterThan(lowOnHighlightCurve.r.abs()));
    });

    test('chromaRatio 0 is monochrome grain; >0 introduces chroma', () {
      final mono = FilmGrainSpec(
        intensity: 1,
        chromaRatio: 0,
        seed: 21,
        shadowResponse: 1,
        highlightResponse: 1,
      );
      final chroma = FilmGrainSpec(
        intensity: 1,
        chromaRatio: 1,
        seed: 21,
        shadowResponse: 1,
        highlightResponse: 1,
      );
      final m = mono.sample(0.22, 0.67, 3, 0.5);
      expect(m.r, closeTo(m.g, 1e-12));
      expect(m.g, closeTo(m.b, 1e-12));
      expect(m.r.abs(), greaterThan(0));
      final c = chroma.sample(0.22, 0.67, 3, 0.5);
      final spread = (c.r - c.g).abs() + (c.g - c.b).abs() + (c.b - c.r).abs();
      expect(spread, greaterThan(1e-9));
    });

    test('identical seeds reproduce; intensity 0 is a zero delta', () {
      final a = FilmGrainSpec(intensity: 0.8, chromaRatio: 0.4, seed: 99);
      final b = FilmGrainSpec(intensity: 0.8, chromaRatio: 0.4, seed: 99);
      final c = FilmGrainSpec(intensity: 0.8, chromaRatio: 0.4, seed: 100);
      expectRgb(a.sample(0.4, 0.6, 2, 0.3), b.sample(0.4, 0.6, 2, 0.3));
      expect(a.sample(0.4, 0.6, 2, 0.3) == c.sample(0.4, 0.6, 2, 0.3), isFalse);
      expectRgb(
        FilmGrainSpec(intensity: 0, seed: 99).sample(0.4, 0.6, 2, 0.3),
        const Rgb(0, 0, 0),
      );
      expectRgb(
        FilmGrainSpec(
          intensity: 1,
          enabled: false,
          seed: 99,
        ).sample(0.4, 0.6, 2, 0.3),
        const Rgb(0, 0, 0),
      );
    });

    test('rejects NaN, Inf, out-of-range parameters and illegal seeds', () {
      expect(
        () => FilmGrainSpec(intensity: double.nan),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () => FilmGrainSpec(intensity: double.infinity),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () => FilmGrainSpec(intensity: -0.01),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () => FilmGrainSpec(intensity: 1.01),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () => FilmGrainSpec(shadowResponse: 2.01),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () => FilmGrainSpec(midtoneResponse: -0.1),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () => FilmGrainSpec(highlightResponse: 2.5),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () => FilmGrainSpec(chromaRatio: 1.2),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(() => FilmGrainSpec(seed: -1), throwsCode(filmGrainSpecInvalid));
      expect(
        () => FilmGrainSpec(seed: 0x7FFFFFFF + 1),
        throwsCode(filmGrainSpecInvalid),
      );
      expect(
        () =>
            FilmGrainSpec(intensity: 1, seed: 1).sample(double.nan, 0, 0, 0.5),
        throwsCode(filmGrainSpecInvalid),
      );
    });

    test('JSON round-trip is canonical and byte-identical', () {
      final spec = FilmGrainSpec(
        intensity: 0.4,
        gauge: FilmGauge.mm16,
        shadowResponse: 1.5,
        midtoneResponse: 0.8,
        highlightResponse: 0.3,
        chromaRatio: 0.25,
        seed: 42,
        enabled: true,
      );
      final encoded = spec.toCanonicalJsonString();
      expect(encoded, contains('"gauge":"mm16"'));
      expect(encoded, equals(spec.toCanonicalJsonString()));
      final again = rewindCanonical(
        encoded,
        FilmGrainSpec.fromJson,
        (s) => s.toCanonicalJsonString(),
      );
      expect(again, encoded);
      expect(FilmGrainSpec.fromJson(spec.toJson()), spec);
    });
  });

  group('HalationBloomSpec thresholds and tint', () {
    test('below threshold there is no glow; above it a red-orange residual appears', () {
      final spec = HalationBloomSpec(
        halationStrength: 0.8,
        halationThreshold: 0.7,
        halationRadius: 0.1,
        halationColorShift: 0,
        bloomStrength: 0,
        bloomThreshold: 0.9,
      );
      final below = spec.evaluateAdditiveGlow(luma: 0.69);
      expectRgb(below, const Rgb(0, 0, 0));
      final above = spec.evaluateAdditiveGlow(luma: 0.9);
      expect(above.r, greaterThan(0));
      expect(above.r, greaterThan(above.g));
      expect(above.g, greaterThan(above.b));
    });

    test('bloom adds a neutral soft-light residual above its threshold', () {
      final spec = HalationBloomSpec(
        halationStrength: 0,
        bloomStrength: 0.6,
        bloomThreshold: 0.65,
        bloomRadius: 0.2,
      );
      expectRgb(spec.evaluateAdditiveGlow(luma: 0.64), const Rgb(0, 0, 0));
      final glow = spec.evaluateAdditiveGlow(luma: 0.85);
      expect(glow.r, greaterThan(0));
      expect(glow.r, closeTo(glow.g, 1e-12));
      expect(glow.g, closeTo(glow.b, 1e-12));
    });

    test('color shift moves the tint from deep red toward amber', () {
      final red = HalationBloomSpec(halationColorShift: -1).halationTint;
      final mid = HalationBloomSpec(halationColorShift: 0).halationTint;
      final amber = HalationBloomSpec(halationColorShift: 1).halationTint;
      expect(red.g, lessThan(mid.g));
      expect(mid.g, lessThan(amber.g));
      expect(red.b, lessThan(amber.b));
      expect(red.r, closeTo(1, 1e-12));
    });

    test('rejects NaN, Inf and out-of-range parameters', () {
      expect(
        () => HalationBloomSpec(halationStrength: double.nan),
        throwsCode(halationBloomSpecInvalid),
      );
      expect(
        () => HalationBloomSpec(halationThreshold: 1.2),
        throwsCode(halationBloomSpecInvalid),
      );
      expect(
        () => HalationBloomSpec(halationRadius: -0.01),
        throwsCode(halationBloomSpecInvalid),
      );
      expect(
        () => HalationBloomSpec(halationColorShift: 1.1),
        throwsCode(halationBloomSpecInvalid),
      );
      expect(
        () => HalationBloomSpec(bloomStrength: -0.1),
        throwsCode(halationBloomSpecInvalid),
      );
      expect(
        () => HalationBloomSpec(bloomRadius: -0.01),
        throwsCode(halationBloomSpecInvalid),
      );
      expect(
        () => HalationBloomSpec(bloomThreshold: double.infinity),
        throwsCode(halationBloomSpecInvalid),
      );
    });

    test('JSON round-trip is canonical and byte-identical', () {
      final spec = HalationBloomSpec(
        halationStrength: 0.3,
        halationThreshold: 0.66,
        halationRadius: 0.12,
        halationColorShift: -0.25,
        bloomStrength: 0.2,
        bloomThreshold: 0.8,
        bloomRadius: 0.15,
      );
      final encoded = spec.toCanonicalJsonString();
      expect(
        rewindCanonical(
          encoded,
          HalationBloomSpec.fromJson,
          (s) => s.toCanonicalJsonString(),
        ),
        encoded,
      );
    });
  });

  group('LensVignetteChromaticSpec mapping and vignette', () {
    test('center has no vignette; corners darken with positive strength', () {
      final spec = LensVignetteChromaticSpec(
        vignetteStrength: 0.8,
        vignetteMidpoint: 0.35,
        vignetteRoundness: 1,
        vignetteFeather: 0.4,
      );
      expect(spec.evaluateVignette(0.5, 0.5), closeTo(1, 1e-12));
      expect(spec.radialDistance(0.5, 0.5), closeTo(0, 1e-12));
      expect(spec.radialDistance(0, 0), closeTo(1, 1e-12));
      expect(spec.radialDistance(1, 1), closeTo(1, 1e-12));
      expect(spec.evaluateVignette(0, 0), lessThan(1));
      expect(
        spec.evaluateVignette(1, 1),
        lessThan(spec.evaluateVignette(0.5, 0.5)),
      );
      expect(
        spec.evaluateVignette(0, 0),
        closeTo(spec.evaluateVignette(1, 0), 1e-12),
      );
    });

    test('negative strength lifts the corners', () {
      final spec = LensVignetteChromaticSpec(
        vignetteStrength: -0.4,
        vignetteMidpoint: 0.3,
        vignetteFeather: 0.5,
      );
      expect(spec.evaluateVignette(0.5, 0.5), closeTo(1, 1e-12));
      expect(spec.evaluateVignette(0, 0), greaterThan(1));
    });

    test('radial chromatic offsets push R and B away from green', () {
      final spec = LensVignetteChromaticSpec(
        chromaticRedOffset: 0.05,
        chromaticBlueOffset: -0.04,
      );
      final mapped = spec.mapChromaticUv(0.8, 0.2);
      expect(mapped.green.u, closeTo(0.8, 1e-12));
      expect(mapped.green.v, closeTo(0.2, 1e-12));
      expect(
        (mapped.red.u - 0.5).abs(),
        greaterThan((mapped.green.u - 0.5).abs()),
      );
      expect(
        (mapped.blue.u - 0.5).abs(),
        lessThan((mapped.green.u - 0.5).abs()),
      );
    });

    test('positive k1 expands radius; zero coefficients are identity', () {
      final barrel = LensVignetteChromaticSpec(distortionK1: 0.5);
      final mapped = barrel.mapDistortedUv(0.8, 0.2);
      expect((mapped.u - 0.5).abs(), greaterThan(0.3));
      expect((mapped.v - 0.5).abs(), greaterThan(0.3));
      final identity = LensVignetteChromaticSpec.identity.mapDistortedUv(
        0.8,
        0.2,
      );
      expect(identity.u, closeTo(0.8, 1e-12));
      expect(identity.v, closeTo(0.2, 1e-12));
    });

    test(
      'rejects NaN, Inf and out-of-range CA / distortion / vignette fields',
      () {
        expect(
          () => LensVignetteChromaticSpec(vignetteStrength: 1.2),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
        expect(
          () => LensVignetteChromaticSpec(vignetteMidpoint: -0.01),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
        expect(
          () => LensVignetteChromaticSpec(vignetteRoundness: 1.1),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
        expect(
          () => LensVignetteChromaticSpec(chromaticRedOffset: 0.2),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
        expect(
          () => LensVignetteChromaticSpec(chromaticBlueOffset: -0.2),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
        expect(
          () => LensVignetteChromaticSpec(distortionK1: -1.01),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
        expect(
          () => LensVignetteChromaticSpec(distortionK2: 1.2),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
        expect(
          () => LensVignetteChromaticSpec(vignetteFeather: double.nan),
          throwsCode(lensVignetteChromaticSpecInvalid),
        );
      },
    );

    test('JSON round-trip is canonical and byte-identical', () {
      final spec = LensVignetteChromaticSpec(
        vignetteStrength: 0.3,
        vignetteMidpoint: 0.4,
        vignetteRoundness: 0.7,
        vignetteFeather: 0.2,
        chromaticRedOffset: 0.01,
        chromaticBlueOffset: -0.02,
        distortionK1: -0.15,
        distortionK2: 0.05,
      );
      final encoded = spec.toCanonicalJsonString();
      expect(
        rewindCanonical(
          encoded,
          LensVignetteChromaticSpec.fromJson,
          (s) => s.toCanonicalJsonString(),
        ),
        encoded,
      );
    });
  });

  group('FilmStockLookPreset built-in looks', () {
    test(
      'exposes five presets with bilingual names and honest disclaimers',
      () {
        expect(FilmStockLookPreset.builtIn, hasLength(5));
        expect(FilmStockLookPreset.builtIn.map((p) => p.id).toList(), [
          'kodak_2383_print',
          'fuji_eterna_250d',
          'vintage_16mm_warm',
          'monochrome_noir_400',
          'anamorphic_neon_bloom',
        ]);
        for (final preset in FilmStockLookPreset.builtIn) {
          expect(preset.nameZh, isNotEmpty);
          expect(preset.nameEn, isNotEmpty);
          expect(preset.descriptionZh, contains('参数化'));
          expect(preset.descriptionEn.toLowerCase(), contains('parameterized'));
          expect(preset.descriptionZh, contains('官方认证'));
          expect(
            preset.descriptionEn.toLowerCase(),
            contains('not an official'),
          );
          expect(preset.descriptionZh, contains('LUT'));
          expect(preset.descriptionEn, contains('LUT'));
          expect(FilmStockLookPreset.byId(preset.id), preset);
          expect(FilmStockLookPreset.tryById(preset.id), preset);
          final encoded = preset.toCanonicalJsonString();
          expect(
            rewindCanonical(
              encoded,
              FilmStockLookPreset.fromJson,
              (s) => s.toCanonicalJsonString(),
            ),
            encoded,
          );
        }
        expect(
          () => FilmStockLookPreset.byId('official-kodak-lut'),
          throwsCode(filmStockLookPresetInvalid),
        );
        expect(FilmStockLookPreset.tryById('missing'), isNull);
      },
    );

    test('preset pipelines compile uniforms and evaluate distinct looks', () {
      final source = const Rgb(0.72, 0.55, 0.4);
      final results = <String, Rgb>{};
      for (final preset in FilmStockLookPreset.builtIn) {
        final pipeline = OpticalLookPipeline.fromPreset(preset);
        expect(pipeline.presetId, preset.id);
        final uniforms = pipeline.compileUniforms();
        expect(uniforms.keys, isNotEmpty);
        expect(uniforms['pipeline.presetId'], preset.id);
        expect(uniforms['grain.gauge'], preset.grain.gauge.name);
        final pixel = pipeline.evaluatePixel(
          source.r,
          source.g,
          source.b,
          u: 0.52,
          v: 0.48,
          frameIndex: 4,
        );
        expectInUnitGamut(pixel);
        results[preset.id] = pixel;
      }
      expect(
        results['kodak_2383_print'] == results['fuji_eterna_250d'],
        isFalse,
      );
      expect(
        results['vintage_16mm_warm'] == results['anamorphic_neon_bloom'],
        isFalse,
      );
    });

    test('monochrome_noir_400 evaluates to grayscale', () {
      final pipeline = OpticalLookPipeline.fromPreset(
        FilmStockLookPreset.monochromeNoir400,
      );
      expect(pipeline.monochromeMix, 1);
      final pixel = pipeline.evaluatePixel(
        0.8,
        0.25,
        0.15,
        u: 0.5,
        v: 0.5,
        frameIndex: 1,
      );
      expectInUnitGamut(pixel);
      expect(pixel.r, closeTo(pixel.g, 1e-12));
      expect(pixel.g, closeTo(pixel.b, 1e-12));
    });

    test('anamorphic_neon_bloom adds a visible warm glow on highlights', () {
      final pipeline = OpticalLookPipeline.fromPreset(
        FilmStockLookPreset.anamorphicNeonBloom,
      );
      // Keep grain off so the glow is isolated from noise.
      final glowOnly = OpticalLookPipeline(
        grain: FilmGrainSpec(intensity: 0, seed: pipeline.grain.seed),
        halationBloom: pipeline.halationBloom,
        lens: LensVignetteChromaticSpec.identity,
        presetId: pipeline.presetId,
      );
      final mid = glowOnly.evaluatePixel(0.4, 0.4, 0.4, u: 0.5, v: 0.5);
      final high = glowOnly.evaluatePixel(0.62, 0.62, 0.62, u: 0.5, v: 0.5);
      expect(mid.r, closeTo(0.4, 1e-9));
      expect(high.r, greaterThan(0.62));
      expect(high.r, lessThan(1.0));
      expect(high.r, greaterThan(high.g));
      expect(high.g, greaterThan(high.b));
      expect(high.r - 0.62, greaterThan(mid.r - 0.4));
    });
  });

  group('OpticalLookPipeline uniforms, eval and JSON', () {
    test('compileUniforms uses a fixed lexicographic key order', () {
      final pipeline = OpticalLookPipeline.fromPreset(
        FilmStockLookPreset.kodak2383Print,
      );
      final uniforms = pipeline.compileUniforms();
      final keys = uniforms.keys.toList();
      final sorted = [...keys]..sort();
      expect(keys, sorted);
      expect(keys.first, 'bloom.enabled');
      expect(keys.last, 'vignette.strength');
      expect(
        keys,
        containsAll([
          'grain.intensity',
          'halation.strength',
          'bloom.threshold',
          'vignette.midpoint',
          'chromatic.redOffset',
          'distortion.k1',
          'pipeline.mix',
        ]),
      );
      expect(pipeline.compileUniforms().keys.toList(), keys);
    });

    test(
      'mix 0 is identity; a fully inert pipeline leaves the pixel unchanged',
      () {
        final colorful = OpticalLookPipeline.fromPreset(
          FilmStockLookPreset.vintage16mmWarm,
          mix: 0,
        );
        expectRgb(
          colorful.evaluatePixel(0.2, 0.4, 0.6, u: 0.1, v: 0.9, frameIndex: 8),
          const Rgb(0.2, 0.4, 0.6),
        );
        final inert = OpticalLookPipeline.identity;
        expectRgb(
          inert.evaluatePixel(0.15, 0.25, 0.35, u: 0.2, v: 0.8),
          const Rgb(0.15, 0.25, 0.35),
        );
      },
    );

    test('evaluatePixel is deterministic and clamps into [0, 1]', () {
      final pipeline = OpticalLookPipeline(
        grain: FilmGrainSpec(intensity: 1, chromaRatio: 0.8, seed: 123),
        halationBloom: HalationBloomSpec(
          halationStrength: 1,
          halationThreshold: 0.2,
          bloomStrength: 1,
          bloomThreshold: 0.2,
          bloomRadius: 1,
        ),
        lens: LensVignetteChromaticSpec(
          vignetteStrength: -1,
          vignetteMidpoint: 0,
          vignetteFeather: 0.1,
          chromaticRedOffset: 0.1,
        ),
        monochromeMix: 0.2,
      );
      final a = pipeline.evaluatePixel(
        0.95,
        0.95,
        0.95,
        u: 0.05,
        v: 0.05,
        frameIndex: 2,
      );
      final b = pipeline.evaluatePixel(
        0.95,
        0.95,
        0.95,
        u: 0.05,
        v: 0.05,
        frameIndex: 2,
      );
      expectRgb(a, b);
      expectInUnitGamut(a);
      pipeline.validate();
    });

    test('rejects NaN, Inf and out-of-range mix values', () {
      expect(
        () => OpticalLookPipeline(mix: double.nan),
        throwsCode(opticalLookPipelineInvalid),
      );
      expect(
        () => OpticalLookPipeline(mix: 1.2),
        throwsCode(opticalLookPipelineInvalid),
      );
      expect(
        () => OpticalLookPipeline(monochromeMix: -0.01),
        throwsCode(opticalLookPipelineInvalid),
      );
      expect(
        () => OpticalLookPipeline.identity.evaluatePixel(
          double.infinity,
          0,
          0,
          u: 0.5,
          v: 0.5,
        ),
        throwsCode(opticalLookPipelineInvalid),
      );
    });

    test('canonical JSON is lexicographic and byte-identical on re-encode', () {
      final pipeline = OpticalLookPipeline.fromPreset(
        FilmStockLookPreset.fujiEterna250d,
      );
      final encoded = pipeline.toCanonicalJsonString();
      // Top-level keys must appear in lexicographic order.
      final keyOrder = RegExp(
        r'"(grain|halationBloom|lens|mix|monochromeMix|presetId)"',
      );
      expect(keyOrder.allMatches(encoded).map((m) => m.group(1)).toList(), [
        'grain',
        'halationBloom',
        'lens',
        'mix',
        'monochromeMix',
        'presetId',
      ]);
      final again = rewindCanonical(
        encoded,
        OpticalLookPipeline.fromJson,
        (s) => s.toCanonicalJsonString(),
      );
      expect(again, encoded);
      expect(jsonDecode(encoded), pipeline.toJson());
      expect(OpticalLookPipeline.fromJson(pipeline.toJson()), pipeline);
    });
  });
}
