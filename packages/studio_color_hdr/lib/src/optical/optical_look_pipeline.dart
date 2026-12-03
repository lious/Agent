import '../color_math.dart';
import '../matrix.dart';
import 'film_grain_spec.dart';
import 'film_stock_look_preset.dart';
import 'halation_bloom_spec.dart';
import 'lens_vignette_chromatic_spec.dart';
import 'optical_codes.dart';
import 'optical_json.dart';
import 'optical_validate.dart';

/// Deterministic multi-stage optical look pipeline.
///
/// Combines film grain, red-orange halation / highlight bloom, and
/// lens vignette / chromatic aberration / distortion. The CPU
/// [evaluatePixel] method is a reference evaluator for tests and
/// software fallbacks; [compileUniforms] emits a lexicographically
/// ordered uniform dictionary for GPU / Web shaders. Web-safe: no
/// `dart:io`.
final class OpticalLookPipeline {
  factory OpticalLookPipeline({
    FilmGrainSpec? grain,
    HalationBloomSpec? halationBloom,
    LensVignetteChromaticSpec? lens,
    double mix = 1,
    double monochromeMix = 0,
    String? presetId,
  }) {
    requireUnitRange(mix, 'mix', code: opticalLookPipelineInvalid);
    requireUnitRange(
      monochromeMix,
      'monochromeMix',
      code: opticalLookPipelineInvalid,
    );
    final id = optionalNonEmptyString(
      presetId,
      'presetId',
      code: opticalLookPipelineInvalid,
    );
    return OpticalLookPipeline._(
      grain: grain ?? FilmGrainSpec.identity,
      halationBloom: halationBloom ?? HalationBloomSpec.identity,
      lens: lens ?? LensVignetteChromaticSpec.identity,
      mix: mix,
      monochromeMix: monochromeMix,
      presetId: id,
    );
  }

  const OpticalLookPipeline._({
    required this.grain,
    required this.halationBloom,
    required this.lens,
    required this.mix,
    required this.monochromeMix,
    required this.presetId,
  });

  /// Identity pipeline: every sub-stage is inert and [mix] is `1`.
  static final identity = OpticalLookPipeline();

  final FilmGrainSpec grain;
  final HalationBloomSpec halationBloom;
  final LensVignetteChromaticSpec lens;

  /// Global dry/wet mix in `[0, 1]`. `0` returns the source pixel
  /// unchanged.
  final double mix;

  /// Rec.709 monochrome mix in `[0, 1]`, applied after grain.
  final double monochromeMix;

  /// Optional originating preset id (metadata only; stored specs win).
  final String? presetId;

  /// Build a pipeline from a (built-in or custom) preset.
  factory OpticalLookPipeline.fromPreset(
    FilmStockLookPreset preset, {
    double? mix,
  }) {
    final resolvedMix = mix ?? preset.mix;
    requireUnitRange(resolvedMix, 'mix', code: opticalLookPipelineInvalid);
    return OpticalLookPipeline(
      grain: preset.grain,
      halationBloom: preset.halationBloom,
      lens: preset.lens,
      mix: resolvedMix,
      monochromeMix: preset.monochromeMix,
      presetId: preset.id,
    );
  }

  /// Re-run parameter guards. A successfully constructed pipeline
  /// always passes; the method exists so callers can validate a
  /// pipeline they received from an untyped boundary.
  void validate() {
    requireUnitRange(mix, 'mix', code: opticalLookPipelineInvalid);
    requireUnitRange(
      monochromeMix,
      'monochromeMix',
      code: opticalLookPipelineInvalid,
    );
    if (presetId != null && presetId!.isEmpty) {
      throwInvalid(opticalLookPipelineInvalid, 'presetId');
    }
  }

  /// Multi-stage shader uniform dictionary with a fixed
  /// lexicographic key order (`bloom.*`, `chromatic.*`,
  /// `distortion.*`, `grain.*`, `halation.*`, `pipeline.*`,
  /// `vignette.*`). Identical pipelines always emit identical maps.
  Map<String, Object> compileUniforms() {
    final tint = halationBloom.halationTint;
    return orderedUniforms({
      'bloom.enabled': halationBloom.enabled,
      'bloom.radius': halationBloom.bloomRadius,
      'bloom.strength': halationBloom.bloomStrength,
      'bloom.threshold': halationBloom.bloomThreshold,
      'chromatic.blueOffset': lens.chromaticBlueOffset,
      'chromatic.enabled': lens.enabled,
      'chromatic.redOffset': lens.chromaticRedOffset,
      'distortion.enabled': lens.enabled,
      'distortion.k1': lens.distortionK1,
      'distortion.k2': lens.distortionK2,
      'grain.chromaRatio': grain.chromaRatio,
      'grain.enabled': grain.enabled,
      'grain.gauge': grain.gauge.name,
      'grain.grainScale': grain.grainScale,
      'grain.grainSizePx': grain.grainSizePx,
      'grain.highlightResponse': grain.highlightResponse,
      'grain.intensity': grain.intensity,
      'grain.midtoneResponse': grain.midtoneResponse,
      'grain.seed': grain.seed,
      'grain.shadowResponse': grain.shadowResponse,
      'halation.colorShift': halationBloom.halationColorShift,
      'halation.enabled': halationBloom.enabled,
      'halation.radius': halationBloom.halationRadius,
      'halation.strength': halationBloom.halationStrength,
      'halation.threshold': halationBloom.halationThreshold,
      'halation.tintB': tint.b,
      'halation.tintG': tint.g,
      'halation.tintR': tint.r,
      'pipeline.mix': mix,
      'pipeline.monochromeMix': monochromeMix,
      'pipeline.presetId': presetId ?? '',
      'vignette.enabled': lens.enabled,
      'vignette.feather': lens.vignetteFeather,
      'vignette.midpoint': lens.vignetteMidpoint,
      'vignette.roundness': lens.vignetteRoundness,
      'vignette.strength': lens.vignetteStrength,
    });
  }

  /// Reference evaluator. Stages run in a fixed order:
  ///
  /// 1. Vignette attenuation
  /// 2. Radial chromatic-aberration approximation (R/B gain)
  /// 3. Red-orange halation and highlight bloom
  /// 4. Film grain
  /// 5. Monochrome mix
  /// 6. Global [mix] and legal-gamut clamp into `[0, 1]`
  ///
  /// [u] / [v] are normalized frame coordinates. [neighborhoodLuma]
  /// (when provided) is the trigger signal for halation / bloom,
  /// approximating a blurred highlight neighborhood. `mix == 0` or a
  /// fully inert pipeline leaves an in-gamut source pixel unchanged.
  /// The finished result is always in `[0, 1]`.
  Rgb evaluatePixel(
    double r,
    double g,
    double b, {
    required double u,
    required double v,
    int frameIndex = 0,
    double? neighborhoodLuma,
  }) {
    requireFiniteNumber(r, 'r', code: opticalLookPipelineInvalid);
    requireFiniteNumber(g, 'g', code: opticalLookPipelineInvalid);
    requireFiniteNumber(b, 'b', code: opticalLookPipelineInvalid);
    requireFiniteNumber(u, 'u', code: opticalLookPipelineInvalid);
    requireFiniteNumber(v, 'v', code: opticalLookPipelineInvalid);
    if (neighborhoodLuma != null) {
      requireFiniteNumber(
        neighborhoodLuma,
        'neighborhoodLuma',
        code: opticalLookPipelineInvalid,
      );
    }
    if (mix == 0.0) {
      return Rgb(r, g, b);
    }

    var wr = r;
    var wg = g;
    var wb = b;

    if (lens.enabled) {
      final attenuation = lens.evaluateVignette(u, v);
      wr *= attenuation;
      wg *= attenuation;
      wb *= attenuation;
      final radius = lens.radialDistance(u, v);
      wr *= 1.0 + lens.chromaticRedOffset * radius;
      wb *= 1.0 + lens.chromaticBlueOffset * radius;
    }

    if (halationBloom.enabled) {
      final sampleLuma = rec709Luma(wr, wg, wb);
      final glow = halationBloom.evaluateAdditiveGlow(
        luma: sampleLuma,
        neighborhoodLuma: neighborhoodLuma,
      );
      wr += glow.r;
      wg += glow.g;
      wb += glow.b;
    }

    if (grain.enabled && grain.intensity > 0.0) {
      final grainLuma = rec709Luma(wr, wg, wb);
      final delta = grain.sample(u, v, frameIndex, grainLuma);
      wr += delta.r;
      wg += delta.g;
      wb += delta.b;
    }

    if (monochromeMix > 0.0) {
      final y = rec709Luma(wr, wg, wb);
      wr = lerpDouble(wr, y, monochromeMix);
      wg = lerpDouble(wg, y, monochromeMix);
      wb = lerpDouble(wb, y, monochromeMix);
    }

    final outR = r + (wr - r) * mix;
    final outG = g + (wg - g) * mix;
    final outB = b + (wb - b) * mix;
    return Rgb(clampUnit(outR), clampUnit(outG), clampUnit(outB));
  }

  Map<String, dynamic> toJson() => {
    'grain': grain.toJson(),
    'halationBloom': halationBloom.toJson(),
    'lens': lens.toJson(),
    'mix': mix,
    'monochromeMix': monochromeMix,
    'presetId': presetId,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  factory OpticalLookPipeline.fromJson(Map<String, dynamic> json) {
    return OpticalLookPipeline(
      grain: json.containsKey('grain')
          ? FilmGrainSpec.fromJson(
              requireObject(
                json['grain'],
                'grain',
                code: opticalLookPipelineInvalid,
              ),
            )
          : FilmGrainSpec.identity,
      halationBloom: json.containsKey('halationBloom')
          ? HalationBloomSpec.fromJson(
              requireObject(
                json['halationBloom'],
                'halationBloom',
                code: opticalLookPipelineInvalid,
              ),
            )
          : HalationBloomSpec.identity,
      lens: json.containsKey('lens')
          ? LensVignetteChromaticSpec.fromJson(
              requireObject(
                json['lens'],
                'lens',
                code: opticalLookPipelineInvalid,
              ),
            )
          : LensVignetteChromaticSpec.identity,
      mix: json.containsKey('mix')
          ? requireFinite(json['mix'], 'mix', code: opticalLookPipelineInvalid)
          : 1,
      monochromeMix: json.containsKey('monochromeMix')
          ? requireFinite(
              json['monochromeMix'],
              'monochromeMix',
              code: opticalLookPipelineInvalid,
            )
          : 0,
      presetId: json.containsKey('presetId')
          ? optionalNonEmptyString(
              json['presetId'],
              'presetId',
              code: opticalLookPipelineInvalid,
            )
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OpticalLookPipeline &&
      other.grain == grain &&
      other.halationBloom == halationBloom &&
      other.lens == lens &&
      other.mix == mix &&
      other.monochromeMix == monochromeMix &&
      other.presetId == presetId;

  @override
  int get hashCode =>
      Object.hash(grain, halationBloom, lens, mix, monochromeMix, presetId);
}
