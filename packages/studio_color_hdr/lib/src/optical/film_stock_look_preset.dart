import 'film_grain_spec.dart';
import 'halation_bloom_spec.dart';
import 'lens_vignette_chromatic_spec.dart';
import 'optical_codes.dart';
import 'optical_json.dart';
import 'optical_validate.dart';

/// A parameterized film / optical look preset.
///
/// Every built-in entry is an original parameter set for
/// [OpticalLookPipeline]. Names may evoke historical stocks, but the
/// presets are **not** official manufacturer certifications and do
/// **not** embed a third-party LUT. Web-safe: no `dart:io`.
final class FilmStockLookPreset {
  factory FilmStockLookPreset({
    required String id,
    required String nameZh,
    required String nameEn,
    required String descriptionZh,
    required String descriptionEn,
    required FilmGrainSpec grain,
    required HalationBloomSpec halationBloom,
    required LensVignetteChromaticSpec lens,
    double mix = 1,
    double monochromeMix = 0,
  }) {
    final trimmedId = requireNonEmptyString(
      id,
      'id',
      code: filmStockLookPresetInvalid,
    );
    final zhName = requireNonEmptyString(
      nameZh,
      'nameZh',
      code: filmStockLookPresetInvalid,
    );
    final enName = requireNonEmptyString(
      nameEn,
      'nameEn',
      code: filmStockLookPresetInvalid,
    );
    final zhDesc = requireNonEmptyString(
      descriptionZh,
      'descriptionZh',
      code: filmStockLookPresetInvalid,
    );
    final enDesc = requireNonEmptyString(
      descriptionEn,
      'descriptionEn',
      code: filmStockLookPresetInvalid,
    );
    requireUnitRange(mix, 'mix', code: filmStockLookPresetInvalid);
    requireUnitRange(
      monochromeMix,
      'monochromeMix',
      code: filmStockLookPresetInvalid,
    );
    return FilmStockLookPreset._(
      id: trimmedId,
      nameZh: zhName,
      nameEn: enName,
      descriptionZh: zhDesc,
      descriptionEn: enDesc,
      grain: grain,
      halationBloom: halationBloom,
      lens: lens,
      mix: mix,
      monochromeMix: monochromeMix,
    );
  }

  const FilmStockLookPreset._({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.descriptionZh,
    required this.descriptionEn,
    required this.grain,
    required this.halationBloom,
    required this.lens,
    required this.mix,
    required this.monochromeMix,
  });

  /// Stable machine id, e.g. `kodak_2383_print`.
  final String id;

  /// Chinese display name, including an honest "parametric" qualifier.
  final String nameZh;

  /// English display name, including an honest "parametric" qualifier.
  final String nameEn;

  /// Chinese description. States that this is a parameterized look,
  /// not an official certification and not a third-party LUT.
  final String descriptionZh;

  /// English description. Same honesty constraints as [descriptionZh].
  final String descriptionEn;

  final FilmGrainSpec grain;
  final HalationBloomSpec halationBloom;
  final LensVignetteChromaticSpec lens;

  /// Default pipeline mix in `[0, 1]`.
  final double mix;

  /// Rec.709 monochrome mix in `[0, 1]`. `1` is a full grayscale look
  /// (used by `monochrome_noir_400`).
  final double monochromeMix;

  /// Built-in presets in the documented display order (deterministic,
  /// not re-sorted at runtime).
  static final builtIn = List<FilmStockLookPreset>.unmodifiable([
    kodak2383Print,
    fujiEterna250d,
    vintage16mmWarm,
    monochromeNoir400,
    anamorphicNeonBloom,
  ]);

  static final kodak2383Print = FilmStockLookPreset(
    id: 'kodak_2383_print',
    nameZh: '柯达 2383 印片风格（参数化模拟）',
    nameEn: 'Kodak 2383 Print Look (Parametric Simulation)',
    descriptionZh:
        '以 35mm 细颗粒、温和暖色高光柔光与轻微剧场暗角模拟印片风格。此为原创参数化光学风格，非柯达官方认证，亦不内嵌第三方 LUT。',
    descriptionEn: 'A fine 35 mm grain, gentle warm highlight bloom and mild theatrical vignette that evoke a print-film finish. This is an original parameterized optical look, not an official Kodak certification, and it does not embed a third-party LUT.',
    grain: FilmGrainSpec(
      intensity: 0.22,
      gauge: FilmGauge.mm35,
      shadowResponse: 1.2,
      midtoneResponse: 0.9,
      highlightResponse: 0.55,
      chromaRatio: 0.28,
      seed: 2383,
    ),
    halationBloom: HalationBloomSpec(
      halationStrength: 0.18,
      halationThreshold: 0.72,
      halationRadius: 0.08,
      halationColorShift: 0.15,
      bloomStrength: 0.12,
      bloomThreshold: 0.78,
      bloomRadius: 0.1,
    ),
    lens: LensVignetteChromaticSpec(
      vignetteStrength: 0.22,
      vignetteMidpoint: 0.45,
      vignetteRoundness: 0.85,
      vignetteFeather: 0.55,
      chromaticRedOffset: 0.002,
      chromaticBlueOffset: -0.002,
      distortionK1: 0.02,
    ),
  );

  static final fujiEterna250d = FilmStockLookPreset(
    id: 'fuji_eterna_250d',
    nameZh: '富士 Eterna 250D 风格（参数化模拟）',
    nameEn: 'Fuji Eterna 250D Look (Parametric Simulation)',
    descriptionZh:
        '以较干净的 35mm 颗粒、克制的高光柔光与轻微冷向色偏模拟日光负片风格。此为原创参数化光学风格，非富士官方认证，亦不内嵌第三方 LUT。',
    descriptionEn: 'A cleaner 35 mm grain, restrained highlight bloom and a slight cool bias that evoke a daylight negative. This is an original parameterized optical look, not an official Fujifilm certification, and it does not embed a third-party LUT.',
    grain: FilmGrainSpec(
      intensity: 0.16,
      gauge: FilmGauge.mm35,
      shadowResponse: 1.05,
      midtoneResponse: 1.0,
      highlightResponse: 0.7,
      chromaRatio: 0.18,
      seed: 250,
    ),
    halationBloom: HalationBloomSpec(
      halationStrength: 0.08,
      halationThreshold: 0.8,
      halationRadius: 0.06,
      halationColorShift: -0.2,
      bloomStrength: 0.08,
      bloomThreshold: 0.82,
      bloomRadius: 0.07,
    ),
    lens: LensVignetteChromaticSpec(
      vignetteStrength: 0.12,
      vignetteMidpoint: 0.5,
      vignetteRoundness: 0.9,
      vignetteFeather: 0.5,
      chromaticRedOffset: 0.001,
      chromaticBlueOffset: -0.0015,
      distortionK1: 0.01,
    ),
  );

  static final vintage16mmWarm = FilmStockLookPreset(
    id: 'vintage_16mm_warm',
    nameZh: '复古 16mm 暖调风格（参数化模拟）',
    nameEn: 'Vintage 16 mm Warm Look (Parametric Simulation)',
    descriptionZh: '以更粗的 16mm 颗粒、明显暖色红橙光晕与较深暗角模拟复古小画幅胶片。此为原创参数化光学风格，非任何厂商官方认证，亦不内嵌第三方 LUT。',
    descriptionEn: 'Coarser 16 mm grain, visible warm red-orange halation and a deeper vignette that evoke a vintage small-gauge print. This is an original parameterized optical look, not an official manufacturer certification, and it does not embed a third-party LUT.',
    grain: FilmGrainSpec(
      intensity: 0.55,
      gauge: FilmGauge.mm16,
      shadowResponse: 1.6,
      midtoneResponse: 1.1,
      highlightResponse: 0.8,
      chromaRatio: 0.45,
      seed: 1600,
    ),
    halationBloom: HalationBloomSpec(
      halationStrength: 0.42,
      halationThreshold: 0.62,
      halationRadius: 0.14,
      halationColorShift: 0.45,
      bloomStrength: 0.28,
      bloomThreshold: 0.68,
      bloomRadius: 0.16,
    ),
    lens: LensVignetteChromaticSpec(
      vignetteStrength: 0.42,
      vignetteMidpoint: 0.38,
      vignetteRoundness: 0.7,
      vignetteFeather: 0.48,
      chromaticRedOffset: 0.006,
      chromaticBlueOffset: -0.007,
      distortionK1: 0.08,
      distortionK2: 0.02,
    ),
  );

  static final monochromeNoir400 = FilmStockLookPreset(
    id: 'monochrome_noir_400',
    nameZh: '黑白黑色电影 400 风格（参数化模拟）',
    nameEn: 'Monochrome Noir 400 Look (Parametric Simulation)',
    descriptionZh: '以全强度 Rec.709 去色、高对比颗粒与深暗角模拟 400 度黑白胶片的黑色电影风格。此为原创参数化光学风格，非任何厂商官方认证，亦不内嵌第三方 LUT。',
    descriptionEn: 'A full Rec.709 monochrome mix, punchy luma grain and a deep vignette that evoke a 400-speed noir print. This is an original parameterized optical look, not an official manufacturer certification, and it does not embed a third-party LUT.',
    grain: FilmGrainSpec(
      intensity: 0.62,
      gauge: FilmGauge.mm35,
      shadowResponse: 1.8,
      midtoneResponse: 1.2,
      highlightResponse: 0.9,
      chromaRatio: 0.0,
      seed: 400,
    ),
    halationBloom: HalationBloomSpec(
      halationStrength: 0.04,
      halationThreshold: 0.78,
      halationRadius: 0.05,
      halationColorShift: -0.8,
      bloomStrength: 0.16,
      bloomThreshold: 0.74,
      bloomRadius: 0.08,
    ),
    lens: LensVignetteChromaticSpec(
      vignetteStrength: 0.58,
      vignetteMidpoint: 0.35,
      vignetteRoundness: 0.8,
      vignetteFeather: 0.42,
    ),
    monochromeMix: 1,
  );

  static final anamorphicNeonBloom = FilmStockLookPreset(
    id: 'anamorphic_neon_bloom',
    nameZh: '变形宽银幕霓虹光晕风格（参数化模拟）',
    nameEn: 'Anamorphic Neon Bloom Look (Parametric Simulation)',
    descriptionZh: '以强烈红橙光晕、高光柔光、可见径向色差与轻度桶形畸变模拟变形宽银幕霓虹外观。此为原创参数化光学风格，非任何镜头或胶片厂商官方认证，亦不内嵌第三方 LUT。',
    descriptionEn: 'Strong red-orange halation, highlight bloom, visible radial chromatic aberration and a mild barrel distortion that evoke an anamorphic neon look. This is an original parameterized optical look, not an official lens or film-stock certification, and it does not embed a third-party LUT.',
    grain: FilmGrainSpec(
      intensity: 0.18,
      gauge: FilmGauge.mm35,
      shadowResponse: 1.1,
      midtoneResponse: 0.85,
      highlightResponse: 0.5,
      chromaRatio: 0.35,
      seed: 1858,
    ),
    halationBloom: HalationBloomSpec(
      halationStrength: 0.72,
      halationThreshold: 0.55,
      halationRadius: 0.22,
      halationColorShift: 0.55,
      bloomStrength: 0.78,
      bloomThreshold: 0.52,
      bloomRadius: 0.28,
    ),
    lens: LensVignetteChromaticSpec(
      vignetteStrength: 0.28,
      vignetteMidpoint: 0.5,
      vignetteRoundness: 0.4,
      vignetteFeather: 0.6,
      chromaticRedOffset: 0.012,
      chromaticBlueOffset: -0.014,
      distortionK1: -0.12,
      distortionK2: 0.04,
    ),
  );

  /// Look up a built-in preset by [id]. Unknown ids are rejected.
  static FilmStockLookPreset byId(String id) {
    final trimmed = requireNonEmptyString(
      id,
      'id',
      code: filmStockLookPresetInvalid,
    );
    for (final preset in builtIn) {
      if (preset.id == trimmed) return preset;
    }
    throwInvalid(filmStockLookPresetInvalid, 'id');
  }

  /// Look up a built-in preset by [id], or `null` when it is unknown.
  static FilmStockLookPreset? tryById(String id) {
    for (final preset in builtIn) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'descriptionEn': descriptionEn,
    'descriptionZh': descriptionZh,
    'grain': grain.toJson(),
    'halationBloom': halationBloom.toJson(),
    'id': id,
    'lens': lens.toJson(),
    'mix': mix,
    'monochromeMix': monochromeMix,
    'nameEn': nameEn,
    'nameZh': nameZh,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  factory FilmStockLookPreset.fromJson(Map<String, dynamic> json) {
    return FilmStockLookPreset(
      id: requireNonEmptyString(
        json['id'],
        'id',
        code: filmStockLookPresetInvalid,
      ),
      nameZh: requireNonEmptyString(
        json['nameZh'],
        'nameZh',
        code: filmStockLookPresetInvalid,
      ),
      nameEn: requireNonEmptyString(
        json['nameEn'],
        'nameEn',
        code: filmStockLookPresetInvalid,
      ),
      descriptionZh: requireNonEmptyString(
        json['descriptionZh'],
        'descriptionZh',
        code: filmStockLookPresetInvalid,
      ),
      descriptionEn: requireNonEmptyString(
        json['descriptionEn'],
        'descriptionEn',
        code: filmStockLookPresetInvalid,
      ),
      grain: FilmGrainSpec.fromJson(
        requireObject(json['grain'], 'grain', code: filmStockLookPresetInvalid),
      ),
      halationBloom: HalationBloomSpec.fromJson(
        requireObject(
          json['halationBloom'],
          'halationBloom',
          code: filmStockLookPresetInvalid,
        ),
      ),
      lens: LensVignetteChromaticSpec.fromJson(
        requireObject(json['lens'], 'lens', code: filmStockLookPresetInvalid),
      ),
      mix: json.containsKey('mix')
          ? requireFinite(json['mix'], 'mix', code: filmStockLookPresetInvalid)
          : 1,
      monochromeMix: json.containsKey('monochromeMix')
          ? requireFinite(
              json['monochromeMix'],
              'monochromeMix',
              code: filmStockLookPresetInvalid,
            )
          : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FilmStockLookPreset &&
      other.id == id &&
      other.nameZh == nameZh &&
      other.nameEn == nameEn &&
      other.descriptionZh == descriptionZh &&
      other.descriptionEn == descriptionEn &&
      other.grain == grain &&
      other.halationBloom == halationBloom &&
      other.lens == lens &&
      other.mix == mix &&
      other.monochromeMix == monochromeMix;

  @override
  int get hashCode => Object.hash(
    id,
    nameZh,
    nameEn,
    descriptionZh,
    descriptionEn,
    grain,
    halationBloom,
    lens,
    mix,
    monochromeMix,
  );
}
