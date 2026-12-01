import 'dart:math' as math;

/// ARIB STD-B67 / Rec.2100 HLG OETF and EOTF (scene-referred).
/// Scene-linear E is in [0, 1]. Encoded values are in [0, 1].
final class HlgAribB67 {
  const HlgAribB67();

  static const a = 0.17883277;
  static const b = 0.28466892;
  static const c = 0.55991073;

  /// OETF: scene-linear E → HLG code.
  double oetf(double sceneLinear) {
    final e = sceneLinear.clamp(0.0, 1.0);
    if (e <= 1 / 12) {
      return math.sqrt(3 * e);
    }
    return a * math.log(12 * e - b) + c;
  }

  /// EOTF: HLG code → scene-linear E.
  double eotf(double code) {
    final n = code.clamp(0.0, 1.0);
    if (n <= 0.5) {
      return (n * n) / 3;
    }
    return (math.exp((n - c) / a) + b) / 12;
  }

  /// Display-referred luminance in nits for a 1000-nit reference
  /// display (system gamma 1.2). This is a numerical reference, not
  /// an appearance qualification.
  double displayNits(double sceneLinear, {double peakNits = 1000}) {
    final e = sceneLinear.clamp(0.0, 1.0);
    const gamma = 1.2;
    return peakNits * math.pow(e, gamma).toDouble();
  }
}
