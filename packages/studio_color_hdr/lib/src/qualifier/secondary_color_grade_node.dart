import '../color_math.dart';
import '../matrix.dart';
import 'hsl_qualifier_spec.dart';
import 'power_window_spec.dart';
import 'qualifier_codes.dart';
import 'qualifier_validate.dart';

/// How an HSL qualifier mask is combined with a Power Window mask
/// when both are present on a [SecondaryColorGradeNode].
///
/// When only one mask is provided, that mask is used directly and
/// [QualifierCombineMode] has no effect. When neither is provided the
/// mask is `1` (the grade applies over the whole frame).
enum QualifierCombineMode {
  /// Soft intersection: `hslAlpha * windowAlpha`.
  ///
  /// Multiplication is the standard soft-matte AND. It is identical to
  /// `min(hslAlpha, windowAlpha)` whenever either operand is `0` or `1`.
  and,

  /// Soft union: `max(hslAlpha, windowAlpha)`.
  ///
  /// At the `0` / `1` boundaries this matches `clamp(hsl + window, 0, 1)`
  /// as well (`max(1, x) = 1`, `max(0, x) = x`).
  or,

  /// Subtract the window from the HSL selection:
  /// `clamp(hslAlpha - windowAlpha, 0, 1)`.
  subtract,
}

/// Local Hue / Saturation / Luma / Temperature / Tint adjustment mixed
/// over a qualifier + Power Window mask.
final class SecondaryGradeAdjustment {
  factory SecondaryGradeAdjustment({
    double hueShiftDeg = 0,
    double saturation = 1,
    double lumaOffset = 0,
    double temperature = 0,
    double tint = 0,
    double mix = 1,
  }) {
    requireRange(
      hueShiftDeg,
      'hueShiftDeg',
      code: secondaryColorGradeInvalid,
      min: -180,
      max: 180,
    );
    requireRange(
      saturation,
      'saturation',
      code: secondaryColorGradeInvalid,
      min: 0,
      max: 3,
    );
    requireRange(
      lumaOffset,
      'lumaOffset',
      code: secondaryColorGradeInvalid,
      min: -1,
      max: 1,
    );
    requireRange(
      temperature,
      'temperature',
      code: secondaryColorGradeInvalid,
      min: -1,
      max: 1,
    );
    requireRange(
      tint,
      'tint',
      code: secondaryColorGradeInvalid,
      min: -1,
      max: 1,
    );
    requireUnitRange(mix, 'mix', code: secondaryColorGradeInvalid);
    return SecondaryGradeAdjustment._(
      hueShiftDeg: hueShiftDeg,
      saturation: saturation,
      lumaOffset: lumaOffset,
      temperature: temperature,
      tint: tint,
      mix: mix,
    );
  }

  const SecondaryGradeAdjustment._({
    required this.hueShiftDeg,
    required this.saturation,
    required this.lumaOffset,
    required this.temperature,
    required this.tint,
    required this.mix,
  });

  static final identity = SecondaryGradeAdjustment();

  /// Hue rotation in degrees, in `[-180, 180]`.
  final double hueShiftDeg;

  /// Saturation multiplier, in `[0, 3]`. `1` is unchanged.
  final double saturation;

  /// HSL lightness offset, in `[-1, 1]`.
  final double lumaOffset;

  /// Warm / cool axis in `[-1, 1]`: positive adds red and subtracts
  /// blue; negative does the opposite.
  final double temperature;

  /// Green / magenta axis in `[-1, 1]`: positive adds green; negative
  /// subtracts green (toward magenta).
  final double tint;

  /// Global mix / strength in `[0, 1]`. The effective blend weight is
  /// `maskAlpha * mix`.
  final double mix;

  /// True when every color parameter is a no-op (ignores [mix]).
  bool get isIdentity =>
      hueShiftDeg == 0.0 &&
      saturation == 1.0 &&
      lumaOffset == 0.0 &&
      temperature == 0.0 &&
      tint == 0.0;

  Map<String, dynamic> toJson() => {
    'hueShiftDeg': hueShiftDeg,
    'saturation': saturation,
    'lumaOffset': lumaOffset,
    'temperature': temperature,
    'tint': tint,
    'mix': mix,
  };

  factory SecondaryGradeAdjustment.fromJson(Map<String, dynamic> json) {
    return SecondaryGradeAdjustment(
      hueShiftDeg: json.containsKey('hueShiftDeg')
          ? requireFinite(
              json['hueShiftDeg'],
              'hueShiftDeg',
              code: secondaryColorGradeInvalid,
            )
          : 0,
      saturation: json.containsKey('saturation')
          ? requireFinite(
              json['saturation'],
              'saturation',
              code: secondaryColorGradeInvalid,
            )
          : 1,
      lumaOffset: json.containsKey('lumaOffset')
          ? requireFinite(
              json['lumaOffset'],
              'lumaOffset',
              code: secondaryColorGradeInvalid,
            )
          : 0,
      temperature: json.containsKey('temperature')
          ? requireFinite(
              json['temperature'],
              'temperature',
              code: secondaryColorGradeInvalid,
            )
          : 0,
      tint: json.containsKey('tint')
          ? requireFinite(
              json['tint'],
              'tint',
              code: secondaryColorGradeInvalid,
            )
          : 0,
      mix: json.containsKey('mix')
          ? requireFinite(json['mix'], 'mix', code: secondaryColorGradeInvalid)
          : json.containsKey('strength')
          ? requireFinite(
              json['strength'],
              'strength',
              code: secondaryColorGradeInvalid,
            )
          : 1,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SecondaryGradeAdjustment &&
      other.hueShiftDeg == hueShiftDeg &&
      other.saturation == saturation &&
      other.lumaOffset == lumaOffset &&
      other.temperature == temperature &&
      other.tint == tint &&
      other.mix == mix;

  @override
  int get hashCode =>
      Object.hash(hueShiftDeg, saturation, lumaOffset, temperature, tint, mix);
}

/// Result of [SecondaryColorGradeNode.applyToPixel].
final class SecondaryGradePixelResult {
  const SecondaryGradePixelResult({
    required this.r,
    required this.g,
    required this.b,
    required this.maskAlpha,
    required this.gamutClamped,
  });

  final double r;
  final double g;
  final double b;

  /// Combined qualifier / window mask in `[0, 1]`, before [SecondaryGradeAdjustment.mix].
  final double maskAlpha;

  /// True when the returned sample was forced into the legal
  /// `[0, 1]` working gamut, including input clamping when the grade
  /// is skipped.
  final bool gamutClamped;

  Rgb get rgb => Rgb(r, g, b);

  Map<String, dynamic> toJson() => {
    'r': r,
    'g': g,
    'b': b,
    'maskAlpha': maskAlpha,
    'gamutClamped': gamutClamped,
  };

  @override
  bool operator ==(Object other) =>
      other is SecondaryGradePixelResult &&
      other.r == r &&
      other.g == g &&
      other.b == b &&
      other.maskAlpha == maskAlpha &&
      other.gamutClamped == gamutClamped;

  @override
  int get hashCode => Object.hash(r, g, b, maskAlpha, gamutClamped);
}

/// Immutable secondary grade: an optional [HslQualifierSpec] and
/// optional [PowerWindowSpec] are combined, then
/// [SecondaryGradeAdjustment] is mixed over the source by
/// `maskAlpha * mix` and the result is clamped to the legal
/// `[0, 1]` working gamut.
///
/// Web-safe: no `dart:io`.
final class SecondaryColorGradeNode {
  factory SecondaryColorGradeNode({
    HslQualifierSpec? qualifier,
    PowerWindowSpec? window,
    QualifierCombineMode combineMode = QualifierCombineMode.and,
    SecondaryGradeAdjustment? adjustment,
  }) {
    return SecondaryColorGradeNode._(
      qualifier: qualifier,
      window: window,
      combineMode: combineMode,
      adjustment: adjustment ?? SecondaryGradeAdjustment.identity,
    );
  }

  const SecondaryColorGradeNode._({
    required this.qualifier,
    required this.window,
    required this.combineMode,
    required this.adjustment,
  });

  final HslQualifierSpec? qualifier;
  final PowerWindowSpec? window;
  final QualifierCombineMode combineMode;
  final SecondaryGradeAdjustment adjustment;

  /// Combined mask in `[0, 1]` at a color + image-space sample.
  double evaluateMask(double r, double g, double b, double x, double y) {
    final hslAlpha = qualifier?.evaluateRgb(r, g, b);
    final windowAlpha = window?.evaluatePoint(x, y);
    if (hslAlpha == null && windowAlpha == null) return 1.0;
    if (hslAlpha == null) return windowAlpha!;
    if (windowAlpha == null) return hslAlpha;
    return _combine(hslAlpha, windowAlpha);
  }

  double _combine(double hslAlpha, double windowAlpha) {
    switch (combineMode) {
      case QualifierCombineMode.and:
        return clampUnit(hslAlpha * windowAlpha);
      case QualifierCombineMode.or:
        return hslAlpha >= windowAlpha ? hslAlpha : windowAlpha;
      case QualifierCombineMode.subtract:
        return clampUnit(hslAlpha - windowAlpha);
    }
  }

  /// Apply the local grade and force the result into `[0, 1]`.
  ///
  /// When the effective weight `maskAlpha * mix` is `0`, or every
  /// adjustment parameter is identity, the source pixel is returned
  /// unchanged aside from clamping each channel into `[0, 1]`.
  SecondaryGradePixelResult applyToPixel(
    double r,
    double g,
    double b,
    double x,
    double y,
  ) {
    requireFiniteNumber(r, 'r', code: secondaryColorGradeInvalid);
    requireFiniteNumber(g, 'g', code: secondaryColorGradeInvalid);
    requireFiniteNumber(b, 'b', code: secondaryColorGradeInvalid);
    requireFiniteNumber(x, 'x', code: secondaryColorGradeInvalid);
    requireFiniteNumber(y, 'y', code: secondaryColorGradeInvalid);
    final inputClamped = !isLegalUnitRgb(r, g, b);
    final srcR = clampUnit(r);
    final srcG = clampUnit(g);
    final srcB = clampUnit(b);
    final maskAlpha = evaluateMask(srcR, srcG, srcB, x, y);
    final weight = maskAlpha * adjustment.mix;
    if (weight <= 0.0 || adjustment.isIdentity) {
      return SecondaryGradePixelResult(
        r: srcR,
        g: srcG,
        b: srcB,
        maskAlpha: maskAlpha,
        gamutClamped: inputClamped,
      );
    }
    final graded = _grade(srcR, srcG, srcB);
    final mixedR = srcR + (graded.$1 - srcR) * weight;
    final mixedG = srcG + (graded.$2 - srcG) * weight;
    final mixedB = srcB + (graded.$3 - srcB) * weight;
    final gamutClamped =
        inputClamped || !isLegalUnitRgb(mixedR, mixedG, mixedB);
    return SecondaryGradePixelResult(
      r: clampUnit(mixedR),
      g: clampUnit(mixedG),
      b: clampUnit(mixedB),
      maskAlpha: maskAlpha,
      gamutClamped: gamutClamped,
    );
  }

  (double, double, double) _grade(double r, double g, double b) {
    final hsl = rgbToHsl(Rgb(r, g, b));
    final h = wrapDegrees(hsl.$1 + adjustment.hueShiftDeg);
    final s = hsl.$2 * adjustment.saturation;
    final l = hsl.$3 + adjustment.lumaOffset;
    final rgb = hslToRgb(h, s, l);
    return (
      rgb.r + adjustment.temperature,
      rgb.g + adjustment.tint,
      rgb.b - adjustment.temperature,
    );
  }

  Map<String, dynamic> toJson() => {
    'qualifier': qualifier?.toJson(),
    'window': window?.toJson(),
    'combineMode': combineMode.name,
    'adjustment': adjustment.toJson(),
  };

  factory SecondaryColorGradeNode.fromJson(Map<String, dynamic> json) {
    final qualifierJson = json['qualifier'];
    final windowJson = json['window'];
    return SecondaryColorGradeNode(
      qualifier: qualifierJson == null
          ? null
          : HslQualifierSpec.fromJson(
              requireObject(
                qualifierJson,
                'qualifier',
                code: secondaryColorGradeInvalid,
              ),
            ),
      window: windowJson == null
          ? null
          : PowerWindowSpec.fromJson(
              requireObject(
                windowJson,
                'window',
                code: secondaryColorGradeInvalid,
              ),
            ),
      combineMode: json.containsKey('combineMode')
          ? requireEnum(
              json['combineMode'],
              'combineMode',
              QualifierCombineMode.values,
              code: secondaryColorGradeInvalid,
            )
          : QualifierCombineMode.and,
      adjustment: json.containsKey('adjustment')
          ? SecondaryGradeAdjustment.fromJson(
              requireObject(
                json['adjustment'],
                'adjustment',
                code: secondaryColorGradeInvalid,
              ),
            )
          : SecondaryGradeAdjustment.identity,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SecondaryColorGradeNode &&
      other.qualifier == qualifier &&
      other.window == window &&
      other.combineMode == combineMode &&
      other.adjustment == adjustment;

  @override
  int get hashCode => Object.hash(qualifier, window, combineMode, adjustment);
}
