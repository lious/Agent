import 'dart:math' as math;

import '../color_wheels.dart';
import '../matrix.dart';
import 'color_match_codes.dart';
import 'color_match_validate.dart';
import 'color_space_transform_spec.dart';
import 'shot_color_stats.dart';

/// Safe intervals applied to solved Lift / Gamma / Gain / Saturation
/// and to legal working-domain RGB.
final class ColorMatchClampLimits {
  const ColorMatchClampLimits();

  static const liftMin = -0.5;
  static const liftMax = 0.5;
  static const gammaMin = 0.1;
  static const gammaMax = 4.0;
  static const gainMin = 0.1;
  static const gainMax = 4.0;
  static const saturationMin = 0.0;
  static const saturationMax = 4.0;
  static const legalMin = 0.0;
  static const legalMax = 1.0;
  static const ratioEpsilon = 1e-8;
}

/// Lift / Gamma / Gain / Saturation grade solved by [ShotColorMatcher].
final class ColorMatchGradeParams {
  factory ColorMatchGradeParams({
    required Rgb lift,
    required Rgb gamma,
    required Rgb gain,
    required double saturation,
    required bool parameterClamped,
    required bool sampleGamutClamped,
    required bool gamutWarning,
  }) {
    requireFiniteNumber(lift.r, 'lift.r', code: shotColorMatchInvalid);
    requireFiniteNumber(lift.g, 'lift.g', code: shotColorMatchInvalid);
    requireFiniteNumber(lift.b, 'lift.b', code: shotColorMatchInvalid);
    requireFiniteNumber(gamma.r, 'gamma.r', code: shotColorMatchInvalid);
    requireFiniteNumber(gamma.g, 'gamma.g', code: shotColorMatchInvalid);
    requireFiniteNumber(gamma.b, 'gamma.b', code: shotColorMatchInvalid);
    requireFiniteNumber(gain.r, 'gain.r', code: shotColorMatchInvalid);
    requireFiniteNumber(gain.g, 'gain.g', code: shotColorMatchInvalid);
    requireFiniteNumber(gain.b, 'gain.b', code: shotColorMatchInvalid);
    requireFiniteNumber(saturation, 'saturation', code: shotColorMatchInvalid);
    return ColorMatchGradeParams._(
      lift: lift,
      gamma: gamma,
      gain: gain,
      saturation: saturation,
      parameterClamped: parameterClamped,
      sampleGamutClamped: sampleGamutClamped,
      gamutWarning: gamutWarning,
    );
  }

  const ColorMatchGradeParams._({
    required this.lift,
    required this.gamma,
    required this.gain,
    required this.saturation,
    required this.parameterClamped,
    required this.sampleGamutClamped,
    required this.gamutWarning,
  });

  static const identity = ColorMatchGradeParams._(
    lift: Rgb(0, 0, 0),
    gamma: Rgb(1, 1, 1),
    gain: Rgb(1, 1, 1),
    saturation: 1,
    parameterClamped: false,
    sampleGamutClamped: false,
    gamutWarning: false,
  );

  final Rgb lift;
  final Rgb gamma;
  final Rgb gain;
  final double saturation;
  final bool parameterClamped;
  final bool sampleGamutClamped;

  /// True when a parameter or sample was clamped, or the target
  /// transform documents a gamut / HDR mapping risk.
  final bool gamutWarning;

  bool get clamped => parameterClamped || sampleGamutClamped;

  bool get isIdentity =>
      lift.r == 0 &&
      lift.g == 0 &&
      lift.b == 0 &&
      gamma.r == 1 &&
      gamma.g == 1 &&
      gamma.b == 1 &&
      gain.r == 1 &&
      gain.g == 1 &&
      gain.b == 1 &&
      saturation == 1;

  Map<String, dynamic> toJson() => {
    'lift': rgbToJson(lift),
    'gamma': rgbToJson(gamma),
    'gain': rgbToJson(gain),
    'saturation': saturation,
    'parameterClamped': parameterClamped,
    'sampleGamutClamped': sampleGamutClamped,
    'clamped': clamped,
    'gamutWarning': gamutWarning,
  };

  factory ColorMatchGradeParams.fromJson(Map<String, dynamic> json) {
    final params = ColorMatchGradeParams(
      lift: rgbFromJson(json['lift'], 'lift', code: shotColorMatchInvalid),
      gamma: rgbFromJson(json['gamma'], 'gamma', code: shotColorMatchInvalid),
      gain: rgbFromJson(json['gain'], 'gain', code: shotColorMatchInvalid),
      saturation: requireFinite(
        json['saturation'],
        'saturation',
        code: shotColorMatchInvalid,
      ),
      parameterClamped: json['parameterClamped'] == true,
      sampleGamutClamped: json['sampleGamutClamped'] == true,
      gamutWarning: json['gamutWarning'] == true,
    );
    if (json.containsKey('clamped') && json['clamped'] is bool) {
      if (json['clamped'] != params.clamped) {
        throwInvalid(shotColorMatchInvalid, 'clamped');
      }
    }
    return params;
  }

  @override
  bool operator ==(Object other) =>
      other is ColorMatchGradeParams &&
      rgbEquals(other.lift, lift) &&
      rgbEquals(other.gamma, gamma) &&
      rgbEquals(other.gain, gain) &&
      other.saturation == saturation &&
      other.parameterClamped == parameterClamped &&
      other.sampleGamutClamped == sampleGamutClamped &&
      other.gamutWarning == gamutWarning;

  @override
  int get hashCode => Object.hash(
    rgbHash(lift),
    rgbHash(gamma),
    rgbHash(gain),
    saturation,
    parameterClamped,
    sampleGamutClamped,
    gamutWarning,
  );
}

/// Result of applying [ColorMatchGradeParams] to a single RGB sample.
final class ColorMatchSampleApplication {
  const ColorMatchSampleApplication({
    required this.input,
    required this.unclamped,
    required this.rgb,
    required this.gamutClamped,
  });

  final Rgb input;
  final Rgb unclamped;
  final Rgb rgb;
  final bool gamutClamped;
}

/// Deterministic reference-shot color match: source statistics are
/// mapped toward a reference shot by solving Lift / Gamma / Gain /
/// Saturation, then interpolating by [strength] and clamping to a
/// legal working gamut (default Rec.709 `[0, 1]`).
final class ShotColorMatchResult {
  factory ShotColorMatchResult({
    required ShotColorStats source,
    required ShotColorStats reference,
    required double strength,
    required ColorSpaceTransformSpec targetSpec,
    required ColorMatchGradeParams params,
  }) {
    requireFiniteNumber(strength, 'strength', code: shotColorMatchInvalid);
    if (strength < 0.0 || strength > 1.0) {
      throwInvalid(shotColorMatchInvalid, 'strength');
    }
    return ShotColorMatchResult._(
      source: source,
      reference: reference,
      strength: strength,
      targetSpec: targetSpec,
      params: params,
    );
  }

  const ShotColorMatchResult._({
    required this.source,
    required this.reference,
    required this.strength,
    required this.targetSpec,
    required this.params,
  });

  final ShotColorStats source;
  final ShotColorStats reference;
  final double strength;
  final ColorSpaceTransformSpec targetSpec;
  final ColorMatchGradeParams params;

  bool get clamped => params.clamped;
  bool get gamutWarning => params.gamutWarning;
  bool get isIdentity => params.isIdentity;

  /// Apply the solved grade, then force the result into the legal
  /// `[0, 1]` working gamut.
  Rgb applyToRgb(double r, double g, double b) =>
      applyToRgbSample(Rgb(r, g, b)).rgb;

  ColorMatchSampleApplication applyToRgbSample(Rgb input) {
    requireFiniteNumber(input.r, 'r', code: shotColorMatchInvalid);
    requireFiniteNumber(input.g, 'g', code: shotColorMatchInvalid);
    requireFiniteNumber(input.b, 'b', code: shotColorMatchInvalid);
    final unclamped = ColorWheelsNode(
      lift: params.lift,
      gamma: params.gamma,
      gain: params.gain,
      saturation: params.saturation,
    ).evaluate(input);
    final legal = Rgb(
      unclamped.r.clamp(
        ColorMatchClampLimits.legalMin,
        ColorMatchClampLimits.legalMax,
      ),
      unclamped.g.clamp(
        ColorMatchClampLimits.legalMin,
        ColorMatchClampLimits.legalMax,
      ),
      unclamped.b.clamp(
        ColorMatchClampLimits.legalMin,
        ColorMatchClampLimits.legalMax,
      ),
    );
    return ColorMatchSampleApplication(
      input: input,
      unclamped: unclamped,
      rgb: legal,
      gamutClamped: !unclamped.inUnitGamut,
    );
  }

  Map<String, dynamic> toJson() => {
    'source': source.toJson(),
    'reference': reference.toJson(),
    'strength': strength,
    'targetSpec': targetSpec.toJson(),
    'params': params.toJson(),
  };

  factory ShotColorMatchResult.fromJson(Map<String, dynamic> json) =>
      ShotColorMatchResult(
        source: ShotColorStats.fromJson(
          requireObject(json['source'], 'source', code: shotColorMatchInvalid),
        ),
        reference: ShotColorStats.fromJson(
          requireObject(
            json['reference'],
            'reference',
            code: shotColorMatchInvalid,
          ),
        ),
        strength: requireFinite(
          json['strength'],
          'strength',
          code: shotColorMatchInvalid,
        ),
        targetSpec: ColorSpaceTransformSpec.fromJson(
          requireObject(
            json['targetSpec'],
            'targetSpec',
            code: shotColorMatchInvalid,
          ),
        ),
        params: ColorMatchGradeParams.fromJson(
          requireObject(json['params'], 'params', code: shotColorMatchInvalid),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is ShotColorMatchResult &&
      other.source == source &&
      other.reference == reference &&
      other.strength == strength &&
      other.targetSpec == targetSpec &&
      other.params == params;

  @override
  int get hashCode =>
      Object.hash(source, reference, strength, targetSpec, params);
}

/// Solves a deterministic Lift / Gamma / Gain / Saturation match
/// between two [ShotColorStats] snapshots.
final class ShotColorMatcher {
  const ShotColorMatcher();

  ShotColorMatchResult match({
    required ShotColorStats source,
    required ShotColorStats reference,
    double strength = 1.0,
    ColorSpaceTransformSpec? targetSpec,
  }) {
    requireFiniteNumber(strength, 'strength', code: shotColorMatchInvalid);
    if (strength < 0.0 || strength > 1.0) {
      throwInvalid(shotColorMatchInvalid, 'strength');
    }
    final spec = targetSpec ?? ColorSpaceTransformSpec.rec709;
    if (strength == 0.0) {
      return ShotColorMatchResult(
        source: source,
        reference: reference,
        strength: strength,
        targetSpec: spec,
        params: ColorMatchGradeParams(
          lift: const Rgb(0, 0, 0),
          gamma: const Rgb(1, 1, 1),
          gain: const Rgb(1, 1, 1),
          saturation: 1,
          parameterClamped: false,
          sampleGamutClamped: false,
          gamutWarning:
              spec.gamutCompressionRequired || spec.hdrToneMappingRequired,
        ),
      );
    }

    final fullLift = Rgb(
      _solveLift(source.shadows.meanR, reference.shadows.meanR),
      _solveLift(source.shadows.meanG, reference.shadows.meanG),
      _solveLift(source.shadows.meanB, reference.shadows.meanB),
    );
    final fullGain = Rgb(
      _solveGain(
        sourceMean: source.highlights.meanR,
        referenceMean: reference.highlights.meanR,
        sourceStd: source.highlights.stdR,
        referenceStd: reference.highlights.stdR,
      ),
      _solveGain(
        sourceMean: source.highlights.meanG,
        referenceMean: reference.highlights.meanG,
        sourceStd: source.highlights.stdG,
        referenceStd: reference.highlights.stdG,
      ),
      _solveGain(
        sourceMean: source.highlights.meanB,
        referenceMean: reference.highlights.meanB,
        sourceStd: source.highlights.stdB,
        referenceStd: reference.highlights.stdB,
      ),
    );
    final fullGamma = Rgb(
      _solveGamma(
        sourceMid: source.midtones.meanR,
        referenceMid: reference.midtones.meanR,
        lift: fullLift.r,
        gain: fullGain.r,
      ),
      _solveGamma(
        sourceMid: source.midtones.meanG,
        referenceMid: reference.midtones.meanG,
        lift: fullLift.g,
        gain: fullGain.g,
      ),
      _solveGamma(
        sourceMid: source.midtones.meanB,
        referenceMid: reference.midtones.meanB,
        lift: fullLift.b,
        gain: fullGain.b,
      ),
    );
    final fullSaturation = _solveSaturation(source, reference);

    var parameterClamped = false;
    final lift = _interpClampRgb(
      identity: 0,
      full: fullLift,
      strength: strength,
      min: ColorMatchClampLimits.liftMin,
      max: ColorMatchClampLimits.liftMax,
      onClamp: () => parameterClamped = true,
    );
    final gain = _interpClampRgb(
      identity: 1,
      full: fullGain,
      strength: strength,
      min: ColorMatchClampLimits.gainMin,
      max: ColorMatchClampLimits.gainMax,
      onClamp: () => parameterClamped = true,
    );
    final gamma = _interpClampRgb(
      identity: 1,
      full: fullGamma,
      strength: strength,
      min: ColorMatchClampLimits.gammaMin,
      max: ColorMatchClampLimits.gammaMax,
      onClamp: () => parameterClamped = true,
    );
    final saturation = _interpClamp(
      1,
      fullSaturation,
      strength,
      ColorMatchClampLimits.saturationMin,
      ColorMatchClampLimits.saturationMax,
    );
    if (saturation != _lerp(1, fullSaturation, strength)) {
      parameterClamped = true;
    }

    final draft = ColorMatchGradeParams(
      lift: lift,
      gamma: gamma,
      gain: gain,
      saturation: saturation,
      parameterClamped: parameterClamped,
      sampleGamutClamped: false,
      gamutWarning: false,
    );
    final draftResult = ShotColorMatchResult(
      source: source,
      reference: reference,
      strength: strength,
      targetSpec: spec,
      params: draft,
    );
    final sampleGamutClamped = _representativeOutOfGamut(draftResult, source);
    final gamutWarning =
        sampleGamutClamped ||
        spec.gamutCompressionRequired ||
        spec.hdrToneMappingRequired;
    return ShotColorMatchResult(
      source: source,
      reference: reference,
      strength: strength,
      targetSpec: spec,
      params: ColorMatchGradeParams(
        lift: lift,
        gamma: gamma,
        gain: gain,
        saturation: saturation,
        parameterClamped: parameterClamped,
        sampleGamutClamped: sampleGamutClamped,
        gamutWarning: gamutWarning,
      ),
    );
  }
}

double _solveLift(double sourceMean, double referenceMean) {
  final denom = 1.0 - sourceMean;
  if (denom.abs() < ColorMatchClampLimits.ratioEpsilon) {
    return 0;
  }
  return (referenceMean - sourceMean) / denom;
}

double _solveGain({
  required double sourceMean,
  required double referenceMean,
  required double sourceStd,
  required double referenceStd,
}) {
  const eps = ColorMatchClampLimits.ratioEpsilon;
  if (sourceMean <= eps && referenceMean <= eps) {
    if (sourceStd <= eps && referenceStd <= eps) return 1;
    return referenceStd / math.max(sourceStd, eps);
  }
  final meanRatio = referenceMean / math.max(sourceMean, eps);
  if (sourceStd <= eps && referenceStd <= eps) return meanRatio;
  final stdRatio = referenceStd / math.max(sourceStd, eps);
  return meanRatio * (0.75 + 0.25 * stdRatio);
}

double _solveGamma({
  required double sourceMid,
  required double referenceMid,
  required double lift,
  required double gain,
}) {
  const eps = ColorMatchClampLimits.ratioEpsilon;
  final y0 = lift + (gain - lift) * sourceMid;
  if (y0 <= eps || referenceMid <= eps) return 1;
  if ((y0 - 1).abs() < eps || (referenceMid - 1).abs() < eps) return 1;
  final gamma = math.log(y0) / math.log(referenceMid);
  if (!gamma.isFinite || gamma <= 0) return 1;
  return gamma;
}

double _solveSaturation(ShotColorStats source, ShotColorStats reference) {
  const eps = ColorMatchClampLimits.ratioEpsilon;
  final sourceChroma = _shotChroma(source);
  final referenceChroma = _shotChroma(reference);
  if (sourceChroma <= eps && referenceChroma <= eps) return 1;
  if (sourceChroma <= eps) return ColorMatchClampLimits.saturationMax;
  return referenceChroma / sourceChroma;
}

double _shotChroma(ShotColorStats stats) =>
    (stats.shadows.chromaDispersion +
        stats.midtones.chromaDispersion +
        stats.highlights.chromaDispersion) /
    3.0;

Rgb _interpClampRgb({
  required double identity,
  required Rgb full,
  required double strength,
  required double min,
  required double max,
  required void Function() onClamp,
}) {
  return Rgb(
    _interpClampChannel(
      identity,
      full.r,
      strength,
      min,
      max,
      onClamp: onClamp,
    ),
    _interpClampChannel(
      identity,
      full.g,
      strength,
      min,
      max,
      onClamp: onClamp,
    ),
    _interpClampChannel(
      identity,
      full.b,
      strength,
      min,
      max,
      onClamp: onClamp,
    ),
  );
}

double _interpClampChannel(
  double identity,
  double full,
  double strength,
  double min,
  double max, {
  required void Function() onClamp,
}) {
  final mixed = _lerp(identity, full, strength);
  final clamped = mixed.clamp(min, max).toDouble();
  if (clamped != mixed) onClamp();
  return clamped;
}

double _interpClamp(
  double identity,
  double full,
  double strength,
  double min,
  double max,
) => _lerp(identity, full, strength).clamp(min, max).toDouble();

double _lerp(double a, double b, double t) => a + (b - a) * t;

bool _representativeOutOfGamut(
  ShotColorMatchResult result,
  ShotColorStats source,
) {
  for (final zone in TonalZone.values) {
    final applied = result.applyToRgbSample(source.zone(zone).mean);
    if (applied.gamutClamped) return true;
  }
  return false;
}
