import 'dart:math' as math;

import 'optical_codes.dart';
import 'optical_json.dart';
import 'optical_validate.dart';

/// Normalized image-plane sample produced by a radial UV mapping.
final class MappedUv {
  const MappedUv(this.u, this.v);

  final double u;
  final double v;
}

/// Per-channel source UVs after radial chromatic aberration.
final class ChromaticMappedUv {
  const ChromaticMappedUv({
    required this.red,
    required this.green,
    required this.blue,
  });

  final MappedUv red;
  final MappedUv green;
  final MappedUv blue;
}

/// Lens vignette, radial chromatic aberration, and radial distortion.
///
/// [vignetteStrength] is in `[-1, 1]`: positive values darken the
/// corners (classic vignette), negative values allow a mild corner
/// lift. Helper methods expose a deterministic radial mapping for
/// shaders. This is a parameterized optical model, not a measured
/// lens calibration. Web-safe: no `dart:io`.
final class LensVignetteChromaticSpec {
  factory LensVignetteChromaticSpec({
    double vignetteStrength = 0,
    double vignetteMidpoint = 0.5,
    double vignetteRoundness = 1,
    double vignetteFeather = 0.5,
    double chromaticRedOffset = 0,
    double chromaticBlueOffset = 0,
    double distortionK1 = 0,
    double distortionK2 = 0,
    bool enabled = true,
  }) {
    requireRange(
      vignetteStrength,
      'vignetteStrength',
      code: lensVignetteChromaticSpecInvalid,
      min: -1,
      max: 1,
    );
    requireUnitRange(
      vignetteMidpoint,
      'vignetteMidpoint',
      code: lensVignetteChromaticSpecInvalid,
    );
    requireUnitRange(
      vignetteRoundness,
      'vignetteRoundness',
      code: lensVignetteChromaticSpecInvalid,
    );
    requireUnitRange(
      vignetteFeather,
      'vignetteFeather',
      code: lensVignetteChromaticSpecInvalid,
    );
    requireRange(
      chromaticRedOffset,
      'chromaticRedOffset',
      code: lensVignetteChromaticSpecInvalid,
      min: -0.1,
      max: 0.1,
    );
    requireRange(
      chromaticBlueOffset,
      'chromaticBlueOffset',
      code: lensVignetteChromaticSpecInvalid,
      min: -0.1,
      max: 0.1,
    );
    requireRange(
      distortionK1,
      'distortionK1',
      code: lensVignetteChromaticSpecInvalid,
      min: -1,
      max: 1,
    );
    requireRange(
      distortionK2,
      'distortionK2',
      code: lensVignetteChromaticSpecInvalid,
      min: -1,
      max: 1,
    );
    return LensVignetteChromaticSpec._(
      vignetteStrength: vignetteStrength,
      vignetteMidpoint: vignetteMidpoint,
      vignetteRoundness: vignetteRoundness,
      vignetteFeather: vignetteFeather,
      chromaticRedOffset: chromaticRedOffset,
      chromaticBlueOffset: chromaticBlueOffset,
      distortionK1: distortionK1,
      distortionK2: distortionK2,
      enabled: enabled,
    );
  }

  const LensVignetteChromaticSpec._({
    required this.vignetteStrength,
    required this.vignetteMidpoint,
    required this.vignetteRoundness,
    required this.vignetteFeather,
    required this.chromaticRedOffset,
    required this.chromaticBlueOffset,
    required this.distortionK1,
    required this.distortionK2,
    required this.enabled,
  });

  /// Neutral lens: no vignette, no CA, no distortion.
  static final identity = LensVignetteChromaticSpec();

  /// Corner gain in `[-1, 1]`. Positive darkens, negative lightens.
  final double vignetteStrength;

  /// Normalized radius where the vignette falloff begins, in `[0, 1]`.
  final double vignetteMidpoint;

  /// Shape mix in `[0, 1]`: `0` is rectangular (L∞), `1` is circular
  /// (L2, corners of the unit square map to radius `1`).
  final double vignetteRoundness;

  /// Softness of the vignette transition, in `[0, 1]`.
  final double vignetteFeather;

  /// Red-channel radial scale offset in `[-0.1, 0.1]`.
  final double chromaticRedOffset;

  /// Blue-channel radial scale offset in `[-0.1, 0.1]`.
  final double chromaticBlueOffset;

  /// First-order radial distortion coefficient in `[-1, 1]`.
  /// Positive [distortionK1] expands radius (barrel-like push out).
  final double distortionK1;

  /// Second-order radial distortion coefficient in `[-1, 1]`.
  final double distortionK2;

  /// When false, attenuation is `1` and mappings are identity.
  final bool enabled;

  /// Normalized radial distance in `[0, ~1+]` from the frame center.
  ///
  /// `0` at `(0.5, 0.5)`. With [vignetteRoundness] `1`, the four
  /// corners sit at radius `1`.
  double radialDistance(double u, double v) {
    requireFiniteNumber(u, 'u', code: lensVignetteChromaticSpecInvalid);
    requireFiniteNumber(v, 'v', code: lensVignetteChromaticSpecInvalid);
    final dx = (u - 0.5) * 2.0;
    final dy = (v - 0.5) * 2.0;
    final rBox = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
    final rCirc = math.sqrt(dx * dx + dy * dy) / math.sqrt(2.0);
    return lerpDouble(rBox, rCirc, vignetteRoundness);
  }

  /// Multiplicative vignette factor.
  ///
  /// Always `1` at the frame center. Positive [vignetteStrength]
  /// yields a factor `< 1` in the corners; negative strength yields
  /// a factor `> 1`. Disabled or zero-strength specs return `1`
  /// everywhere.
  double evaluateVignette(double u, double v) {
    if (!enabled || vignetteStrength == 0.0) {
      requireFiniteNumber(u, 'u', code: lensVignetteChromaticSpecInvalid);
      requireFiniteNumber(v, 'v', code: lensVignetteChromaticSpecInvalid);
      return 1.0;
    }
    final amount = _vignetteAmount(radialDistance(u, v));
    return 1.0 - vignetteStrength * amount;
  }

  double _vignetteAmount(double radius) {
    if (vignetteFeather <= 0.0) {
      return radius <= vignetteMidpoint ? 0.0 : 1.0;
    }
    if (radius <= vignetteMidpoint) return 0.0;
    final span = vignetteFeather;
    if (radius >= vignetteMidpoint + span) return 1.0;
    return smoothstepUnit((radius - vignetteMidpoint) / span);
  }

  /// Apply Brown–Conrady-style radial distortion to normalized UV.
  ///
  /// `r' = r * (1 + k1 * r² + k2 * r⁴)` about the frame center.
  /// Disabled or zero-coefficient specs return `(u, v)` unchanged.
  MappedUv mapDistortedUv(double u, double v) {
    requireFiniteNumber(u, 'u', code: lensVignetteChromaticSpecInvalid);
    requireFiniteNumber(v, 'v', code: lensVignetteChromaticSpecInvalid);
    if (!enabled || (distortionK1 == 0.0 && distortionK2 == 0.0)) {
      return MappedUv(u, v);
    }
    final dx = u - 0.5;
    final dy = v - 0.5;
    final r2 = dx * dx + dy * dy;
    final r4 = r2 * r2;
    final factor = 1.0 + distortionK1 * r2 + distortionK2 * r4;
    return MappedUv(0.5 + dx * factor, 0.5 + dy * factor);
  }

  /// Source UVs for the red / green / blue channels after distortion
  /// and a radial chromatic scale. Green stays on the distorted
  /// coordinate; red / blue are pushed along the radius by their
  /// offsets. Identity when disabled or when both offsets are zero
  /// (after distortion is applied).
  ChromaticMappedUv mapChromaticUv(double u, double v) {
    final distorted = mapDistortedUv(u, v);
    if (!enabled || (chromaticRedOffset == 0.0 && chromaticBlueOffset == 0.0)) {
      return ChromaticMappedUv(
        red: distorted,
        green: distorted,
        blue: distorted,
      );
    }
    return ChromaticMappedUv(
      red: _scaleFromCenter(distorted, 1.0 + chromaticRedOffset),
      green: distorted,
      blue: _scaleFromCenter(distorted, 1.0 + chromaticBlueOffset),
    );
  }

  static MappedUv _scaleFromCenter(MappedUv uv, double scale) {
    return MappedUv(0.5 + (uv.u - 0.5) * scale, 0.5 + (uv.v - 0.5) * scale);
  }

  Map<String, dynamic> toJson() => {
    'chromaticBlueOffset': chromaticBlueOffset,
    'chromaticRedOffset': chromaticRedOffset,
    'distortionK1': distortionK1,
    'distortionK2': distortionK2,
    'enabled': enabled,
    'vignetteFeather': vignetteFeather,
    'vignetteMidpoint': vignetteMidpoint,
    'vignetteRoundness': vignetteRoundness,
    'vignetteStrength': vignetteStrength,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  factory LensVignetteChromaticSpec.fromJson(Map<String, dynamic> json) {
    return LensVignetteChromaticSpec(
      vignetteStrength: requireFinite(
        json['vignetteStrength'],
        'vignetteStrength',
        code: lensVignetteChromaticSpecInvalid,
      ),
      vignetteMidpoint: requireFinite(
        json['vignetteMidpoint'],
        'vignetteMidpoint',
        code: lensVignetteChromaticSpecInvalid,
      ),
      vignetteRoundness: requireFinite(
        json['vignetteRoundness'],
        'vignetteRoundness',
        code: lensVignetteChromaticSpecInvalid,
      ),
      vignetteFeather: requireFinite(
        json['vignetteFeather'],
        'vignetteFeather',
        code: lensVignetteChromaticSpecInvalid,
      ),
      chromaticRedOffset: requireFinite(
        json['chromaticRedOffset'],
        'chromaticRedOffset',
        code: lensVignetteChromaticSpecInvalid,
      ),
      chromaticBlueOffset: requireFinite(
        json['chromaticBlueOffset'],
        'chromaticBlueOffset',
        code: lensVignetteChromaticSpecInvalid,
      ),
      distortionK1: requireFinite(
        json['distortionK1'],
        'distortionK1',
        code: lensVignetteChromaticSpecInvalid,
      ),
      distortionK2: json.containsKey('distortionK2')
          ? requireFinite(
              json['distortionK2'],
              'distortionK2',
              code: lensVignetteChromaticSpecInvalid,
            )
          : 0,
      enabled: json.containsKey('enabled')
          ? requireBool(
              json['enabled'],
              'enabled',
              code: lensVignetteChromaticSpecInvalid,
            )
          : true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LensVignetteChromaticSpec &&
      other.vignetteStrength == vignetteStrength &&
      other.vignetteMidpoint == vignetteMidpoint &&
      other.vignetteRoundness == vignetteRoundness &&
      other.vignetteFeather == vignetteFeather &&
      other.chromaticRedOffset == chromaticRedOffset &&
      other.chromaticBlueOffset == chromaticBlueOffset &&
      other.distortionK1 == distortionK1 &&
      other.distortionK2 == distortionK2 &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(
    vignetteStrength,
    vignetteMidpoint,
    vignetteRoundness,
    vignetteFeather,
    chromaticRedOffset,
    chromaticBlueOffset,
    distortionK1,
    distortionK2,
    enabled,
  );
}
