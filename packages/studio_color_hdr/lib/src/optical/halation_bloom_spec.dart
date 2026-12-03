import '../matrix.dart';
import 'optical_codes.dart';
import 'optical_json.dart';
import 'optical_validate.dart';

/// Red-orange halation plus highlight bloom (soft glow) specification.
///
/// This is a parameterized optical-look model for shaders and the
/// CPU reference evaluator. It does not claim a measured film-base
/// halation scan or a vendor bloom plug-in. Web-safe: no `dart:io`.
final class HalationBloomSpec {
  /// Creates a validated halation / bloom spec.
  ///
  /// [halationColorShift] is in `[-1, 1]`: `-1` is deep red, `0` is
  /// the default red-orange, and `+1` is amber-orange.
  /// [bloomRadius] is non-negative (shader blur radius, also used as
  /// a mild energy scale in the reference evaluator).
  factory HalationBloomSpec({
    double halationStrength = 0,
    double halationThreshold = 0.75,
    double halationRadius = 0.08,
    double halationColorShift = 0,
    double bloomStrength = 0,
    double bloomThreshold = 0.8,
    double bloomRadius = 0.1,
    bool enabled = true,
  }) {
    requireUnitRange(
      halationStrength,
      'halationStrength',
      code: halationBloomSpecInvalid,
    );
    requireUnitRange(
      halationThreshold,
      'halationThreshold',
      code: halationBloomSpecInvalid,
    );
    requireUnitRange(
      halationRadius,
      'halationRadius',
      code: halationBloomSpecInvalid,
    );
    requireRange(
      halationColorShift,
      'halationColorShift',
      code: halationBloomSpecInvalid,
      min: -1,
      max: 1,
    );
    requireUnitRange(
      bloomStrength,
      'bloomStrength',
      code: halationBloomSpecInvalid,
    );
    requireUnitRange(
      bloomThreshold,
      'bloomThreshold',
      code: halationBloomSpecInvalid,
    );
    requireNonNegative(
      bloomRadius,
      'bloomRadius',
      code: halationBloomSpecInvalid,
    );
    return HalationBloomSpec._(
      halationStrength: halationStrength,
      halationThreshold: halationThreshold,
      halationRadius: halationRadius,
      halationColorShift: halationColorShift,
      bloomStrength: bloomStrength,
      bloomThreshold: bloomThreshold,
      bloomRadius: bloomRadius,
      enabled: enabled,
    );
  }

  const HalationBloomSpec._({
    required this.halationStrength,
    required this.halationThreshold,
    required this.halationRadius,
    required this.halationColorShift,
    required this.bloomStrength,
    required this.bloomThreshold,
    required this.bloomRadius,
    required this.enabled,
  });

  /// Neutral glow: both strengths are zero.
  static final identity = HalationBloomSpec();

  /// Halation mix in `[0, 1]`.
  final double halationStrength;

  /// Luma threshold in `[0, 1]` that must be exceeded to trigger
  /// red-orange halation.
  final double halationThreshold;

  /// Normalized halation spread in `[0, 1]`. Consumed by shaders as
  /// a blur radius; the reference evaluator uses it as a mild energy
  /// scale so the parameter is not inert.
  final double halationRadius;

  /// Warmth control in `[-1, 1]` from deep red to amber-orange.
  final double halationColorShift;

  /// Neutral soft-glow mix in `[0, 1]`.
  final double bloomStrength;

  /// Luma threshold in `[0, 1]` that must be exceeded to trigger bloom.
  final double bloomThreshold;

  /// Non-negative bloom radius (shader blur radius / mild energy scale).
  final double bloomRadius;

  /// When false the evaluator returns a zero additive glow.
  final bool enabled;

  /// Deterministic red-orange tint implied by [halationColorShift].
  ///
  /// `-1` → deep red `(1.00, 0.08, 0.04)`, `0` → classic red-orange
  /// `(1.00, 0.32, 0.06)`, `+1` → amber `(1.00, 0.62, 0.14)`.
  Rgb get halationTint {
    final t = (halationColorShift + 1.0) * 0.5;
    if (t <= 0.5) {
      final u = t * 2.0;
      return Rgb(1.0, lerpDouble(0.08, 0.32, u), lerpDouble(0.04, 0.06, u));
    }
    final u = (t - 0.5) * 2.0;
    return Rgb(1.0, lerpDouble(0.32, 0.62, u), lerpDouble(0.06, 0.14, u));
  }

  /// Additive glow `(dR, dG, dB)` driven by [luma] (or
  /// [neighborhoodLuma] when provided as the trigger signal).
  ///
  /// Below each threshold the corresponding glow is zero. Above the
  /// halation threshold a red-orange residual is added; above the
  /// bloom threshold a neutral soft-light residual is added.
  Rgb evaluateAdditiveGlow({required double luma, double? neighborhoodLuma}) {
    requireFiniteNumber(luma, 'luma', code: halationBloomSpecInvalid);
    if (neighborhoodLuma != null) {
      requireFiniteNumber(
        neighborhoodLuma,
        'neighborhoodLuma',
        code: halationBloomSpecInvalid,
      );
    }
    if (!enabled) return const Rgb(0, 0, 0);
    final trigger = neighborhoodLuma ?? luma;
    var dR = 0.0;
    var dG = 0.0;
    var dB = 0.0;
    if (halationStrength > 0.0 && trigger > halationThreshold) {
      final excess = trigger - halationThreshold;
      final weight = 1.0 + 0.25 * halationRadius;
      final amount = halationStrength * excess * weight;
      final tint = halationTint;
      dR += amount * tint.r;
      dG += amount * tint.g;
      dB += amount * tint.b;
    }
    if (bloomStrength > 0.0 && trigger > bloomThreshold) {
      final excess = trigger - bloomThreshold;
      final radiusTerm = bloomRadius / (1.0 + bloomRadius);
      final weight = 0.5 + 0.5 * radiusTerm;
      final amount = bloomStrength * excess * (1.0 + weight);
      dR += amount;
      dG += amount;
      dB += amount;
    }
    return Rgb(dR, dG, dB);
  }

  Map<String, dynamic> toJson() => {
    'bloomRadius': bloomRadius,
    'bloomStrength': bloomStrength,
    'bloomThreshold': bloomThreshold,
    'enabled': enabled,
    'halationColorShift': halationColorShift,
    'halationRadius': halationRadius,
    'halationStrength': halationStrength,
    'halationThreshold': halationThreshold,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  factory HalationBloomSpec.fromJson(Map<String, dynamic> json) {
    return HalationBloomSpec(
      halationStrength: requireFinite(
        json['halationStrength'],
        'halationStrength',
        code: halationBloomSpecInvalid,
      ),
      halationThreshold: requireFinite(
        json['halationThreshold'],
        'halationThreshold',
        code: halationBloomSpecInvalid,
      ),
      halationRadius: requireFinite(
        json['halationRadius'],
        'halationRadius',
        code: halationBloomSpecInvalid,
      ),
      halationColorShift: requireFinite(
        json['halationColorShift'],
        'halationColorShift',
        code: halationBloomSpecInvalid,
      ),
      bloomStrength: requireFinite(
        json['bloomStrength'],
        'bloomStrength',
        code: halationBloomSpecInvalid,
      ),
      bloomThreshold: requireFinite(
        json['bloomThreshold'],
        'bloomThreshold',
        code: halationBloomSpecInvalid,
      ),
      bloomRadius: requireFinite(
        json['bloomRadius'],
        'bloomRadius',
        code: halationBloomSpecInvalid,
      ),
      enabled: json.containsKey('enabled')
          ? requireBool(
              json['enabled'],
              'enabled',
              code: halationBloomSpecInvalid,
            )
          : true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HalationBloomSpec &&
      other.halationStrength == halationStrength &&
      other.halationThreshold == halationThreshold &&
      other.halationRadius == halationRadius &&
      other.halationColorShift == halationColorShift &&
      other.bloomStrength == bloomStrength &&
      other.bloomThreshold == bloomThreshold &&
      other.bloomRadius == bloomRadius &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(
    halationStrength,
    halationThreshold,
    halationRadius,
    halationColorShift,
    bloomStrength,
    bloomThreshold,
    bloomRadius,
    enabled,
  );
}
