import '../color_math.dart';
import '../matrix.dart';
import 'qualifier_codes.dart';
import 'qualifier_validate.dart';

/// Deterministic HSL qualifier (secondary keyer) that produces a
/// `[0, 1]` mask alpha from per-channel soft gates.
///
/// Hue uses the shortest circular distance on a `0..360°` wheel, so a
/// window centered at `5°` with width `30°` correctly includes `355°`
/// and `15°` (the wrap across the red `0°/360°` boundary). Saturation
/// and luminance are linear gates on `[0, 1]`. Disabled channels
/// contribute `1`. The three soft gates are multiplied, then
/// [cleanBlack] / [cleanWhite] remapped, then optionally inverted.
///
/// This is a rule-based mathematical qualifier. It does not claim
/// general-purpose AI subject detection or vendor-plugin compatibility.
/// Web-safe: no `dart:io`.
final class HslQualifierSpec {
  /// Creates a validated qualifier. [hueCenterDeg] is wrapped into
  /// `[0, 360)`. Defaults select the full HSL volume.
  factory HslQualifierSpec({
    double hueCenterDeg = 0,
    double hueWidthDeg = 360,
    double hueSoftnessDeg = 0,
    bool hueEnabled = true,
    double satCenter = 0.5,
    double satWidth = 1,
    double satSoftness = 0,
    bool satEnabled = true,
    double lumaCenter = 0.5,
    double lumaWidth = 1,
    double lumaSoftness = 0,
    bool lumaEnabled = true,
    double cleanBlack = 0,
    double cleanWhite = 1,
    bool invert = false,
  }) {
    requireFiniteNumber(
      hueCenterDeg,
      'hueCenterDeg',
      code: hslQualifierInvalid,
    );
    requireRange(
      hueWidthDeg,
      'hueWidthDeg',
      code: hslQualifierInvalid,
      min: 0,
      max: 360,
    );
    requireNonNegative(
      hueSoftnessDeg,
      'hueSoftnessDeg',
      code: hslQualifierInvalid,
    );
    requireUnitRange(satCenter, 'satCenter', code: hslQualifierInvalid);
    requireNonNegative(satWidth, 'satWidth', code: hslQualifierInvalid);
    requireNonNegative(satSoftness, 'satSoftness', code: hslQualifierInvalid);
    requireUnitRange(lumaCenter, 'lumaCenter', code: hslQualifierInvalid);
    requireNonNegative(lumaWidth, 'lumaWidth', code: hslQualifierInvalid);
    requireNonNegative(lumaSoftness, 'lumaSoftness', code: hslQualifierInvalid);
    requireFiniteNumber(cleanBlack, 'cleanBlack', code: hslQualifierInvalid);
    requireFiniteNumber(cleanWhite, 'cleanWhite', code: hslQualifierInvalid);
    if (cleanBlack < 0.0 || cleanBlack >= 1.0) {
      throwInvalid(hslQualifierInvalid, 'cleanBlack');
    }
    if (cleanWhite <= 0.0 || cleanWhite > 1.0) {
      throwInvalid(hslQualifierInvalid, 'cleanWhite');
    }
    if (cleanBlack >= cleanWhite) {
      throwInvalid(hslQualifierInvalid, 'cleanBlack');
    }
    return HslQualifierSpec._(
      hueCenterDeg: wrapDegrees(hueCenterDeg),
      hueWidthDeg: hueWidthDeg,
      hueSoftnessDeg: hueSoftnessDeg,
      hueEnabled: hueEnabled,
      satCenter: satCenter,
      satWidth: satWidth,
      satSoftness: satSoftness,
      satEnabled: satEnabled,
      lumaCenter: lumaCenter,
      lumaWidth: lumaWidth,
      lumaSoftness: lumaSoftness,
      lumaEnabled: lumaEnabled,
      cleanBlack: cleanBlack,
      cleanWhite: cleanWhite,
      invert: invert,
    );
  }

  const HslQualifierSpec._({
    required this.hueCenterDeg,
    required this.hueWidthDeg,
    required this.hueSoftnessDeg,
    required this.hueEnabled,
    required this.satCenter,
    required this.satWidth,
    required this.satSoftness,
    required this.satEnabled,
    required this.lumaCenter,
    required this.lumaWidth,
    required this.lumaSoftness,
    required this.lumaEnabled,
    required this.cleanBlack,
    required this.cleanWhite,
    required this.invert,
  });

  /// Full-volume qualifier: every finite in-gamut sample yields `1`.
  static final full = HslQualifierSpec();

  /// Hue center, already wrapped into `[0, 360)`.
  final double hueCenterDeg;

  /// Inclusive hard-window width in degrees, in `[0, 360]`.
  final double hueWidthDeg;

  /// Soft falloff (degrees) beyond each hard edge. `0` is a hard gate.
  final double hueSoftnessDeg;
  final bool hueEnabled;

  /// Saturation gate center in `[0, 1]`.
  final double satCenter;
  final double satWidth;
  final double satSoftness;
  final bool satEnabled;

  /// HSL lightness gate center in `[0, 1]`.
  final double lumaCenter;
  final double lumaWidth;
  final double lumaSoftness;
  final bool lumaEnabled;

  /// Raw alphas at or below this threshold (in `[0, 1)`) collapse to `0`.
  final double cleanBlack;

  /// Raw alphas at or above this threshold (in `(0, 1]`) lift to `1`.
  /// Must be strictly greater than [cleanBlack].
  final double cleanWhite;

  /// When true, the finished mask is `1 - alpha`.
  final bool invert;

  /// Mask alpha in `[0, 1]` from an RGB sample. Non-finite channels
  /// throw; out-of-range finite channels are clamped into `[0, 1]`
  /// before a deterministic RGB→HSL conversion.
  double evaluateRgb(double r, double g, double b) {
    requireFiniteNumber(r, 'r', code: hslQualifierInvalid);
    requireFiniteNumber(g, 'g', code: hslQualifierInvalid);
    requireFiniteNumber(b, 'b', code: hslQualifierInvalid);
    final rgb = Rgb(clampUnit(r), clampUnit(g), clampUnit(b));
    final hsl = rgbToHsl(rgb);
    return evaluateHsl(hsl.$1, hsl.$2, hsl.$3);
  }

  /// Mask alpha in `[0, 1]` from an HSL sample. [hDeg] is wrapped
  /// onto the hue wheel; [s] and [l] are used as-is (finite required).
  double evaluateHsl(double hDeg, double s, double l) {
    requireFiniteNumber(hDeg, 'hDeg', code: hslQualifierInvalid);
    requireFiniteNumber(s, 's', code: hslQualifierInvalid);
    requireFiniteNumber(l, 'l', code: hslQualifierInvalid);
    final hue = hueEnabled
        ? _softGate(
            circularHueDistance(hDeg, hueCenterDeg),
            hueWidthDeg,
            hueSoftnessDeg,
          )
        : 1.0;
    final sat = satEnabled
        ? _softGate((s - satCenter).abs(), satWidth, satSoftness)
        : 1.0;
    final luma = lumaEnabled
        ? _softGate((l - lumaCenter).abs(), lumaWidth, lumaSoftness)
        : 1.0;
    return _finish(hue * sat * luma);
  }

  /// Hard interval is `width / 2` around the center. [distance] is
  /// already the absolute (or circular) distance from the center.
  static double _softGate(double distance, double width, double softness) {
    final half = width / 2.0;
    if (distance <= half) return 1.0;
    if (softness <= 0.0) return 0.0;
    final over = distance - half;
    if (over >= softness) return 0.0;
    return clampUnit(1.0 - over / softness);
  }

  double _finish(double combined) {
    var alpha = combined;
    if (alpha <= cleanBlack) {
      alpha = 0.0;
    } else if (alpha >= cleanWhite) {
      alpha = 1.0;
    } else {
      alpha = (alpha - cleanBlack) / (cleanWhite - cleanBlack);
    }
    if (invert) alpha = 1.0 - alpha;
    return clampUnit(alpha);
  }

  Map<String, dynamic> toJson() => {
    'hueCenterDeg': hueCenterDeg,
    'hueWidthDeg': hueWidthDeg,
    'hueSoftnessDeg': hueSoftnessDeg,
    'hueEnabled': hueEnabled,
    'satCenter': satCenter,
    'satWidth': satWidth,
    'satSoftness': satSoftness,
    'satEnabled': satEnabled,
    'lumaCenter': lumaCenter,
    'lumaWidth': lumaWidth,
    'lumaSoftness': lumaSoftness,
    'lumaEnabled': lumaEnabled,
    'cleanBlack': cleanBlack,
    'cleanWhite': cleanWhite,
    'invert': invert,
  };

  factory HslQualifierSpec.fromJson(Map<String, dynamic> json) {
    return HslQualifierSpec(
      hueCenterDeg: requireFinite(
        json['hueCenterDeg'],
        'hueCenterDeg',
        code: hslQualifierInvalid,
      ),
      hueWidthDeg: requireFinite(
        json['hueWidthDeg'],
        'hueWidthDeg',
        code: hslQualifierInvalid,
      ),
      hueSoftnessDeg: requireFinite(
        json['hueSoftnessDeg'],
        'hueSoftnessDeg',
        code: hslQualifierInvalid,
      ),
      hueEnabled: json.containsKey('hueEnabled')
          ? requireBool(
              json['hueEnabled'],
              'hueEnabled',
              code: hslQualifierInvalid,
            )
          : true,
      satCenter: requireFinite(
        json['satCenter'],
        'satCenter',
        code: hslQualifierInvalid,
      ),
      satWidth: requireFinite(
        json['satWidth'],
        'satWidth',
        code: hslQualifierInvalid,
      ),
      satSoftness: requireFinite(
        json['satSoftness'],
        'satSoftness',
        code: hslQualifierInvalid,
      ),
      satEnabled: json.containsKey('satEnabled')
          ? requireBool(
              json['satEnabled'],
              'satEnabled',
              code: hslQualifierInvalid,
            )
          : true,
      lumaCenter: requireFinite(
        json['lumaCenter'],
        'lumaCenter',
        code: hslQualifierInvalid,
      ),
      lumaWidth: requireFinite(
        json['lumaWidth'],
        'lumaWidth',
        code: hslQualifierInvalid,
      ),
      lumaSoftness: requireFinite(
        json['lumaSoftness'],
        'lumaSoftness',
        code: hslQualifierInvalid,
      ),
      lumaEnabled: json.containsKey('lumaEnabled')
          ? requireBool(
              json['lumaEnabled'],
              'lumaEnabled',
              code: hslQualifierInvalid,
            )
          : true,
      cleanBlack: requireFinite(
        json['cleanBlack'],
        'cleanBlack',
        code: hslQualifierInvalid,
      ),
      cleanWhite: requireFinite(
        json['cleanWhite'],
        'cleanWhite',
        code: hslQualifierInvalid,
      ),
      invert: json['invert'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HslQualifierSpec &&
      other.hueCenterDeg == hueCenterDeg &&
      other.hueWidthDeg == hueWidthDeg &&
      other.hueSoftnessDeg == hueSoftnessDeg &&
      other.hueEnabled == hueEnabled &&
      other.satCenter == satCenter &&
      other.satWidth == satWidth &&
      other.satSoftness == satSoftness &&
      other.satEnabled == satEnabled &&
      other.lumaCenter == lumaCenter &&
      other.lumaWidth == lumaWidth &&
      other.lumaSoftness == lumaSoftness &&
      other.lumaEnabled == lumaEnabled &&
      other.cleanBlack == cleanBlack &&
      other.cleanWhite == cleanWhite &&
      other.invert == invert;

  @override
  int get hashCode => Object.hash(
    hueCenterDeg,
    hueWidthDeg,
    hueSoftnessDeg,
    hueEnabled,
    satCenter,
    satWidth,
    satSoftness,
    satEnabled,
    lumaCenter,
    lumaWidth,
    lumaSoftness,
    lumaEnabled,
    cleanBlack,
    cleanWhite,
    invert,
  );
}
