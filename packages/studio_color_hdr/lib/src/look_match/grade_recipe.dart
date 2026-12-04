import 'look_match_codes.dart';
import 'look_match_validate.dart';

/// A single RGB triple used by [ColorBalanceTriple] (lift, gamma or
/// gain) and by [GradeRecipeDelta] channel-wise residuals.
///
/// JSON keys are `b`, `g`, `r` in lexicographic order. Values are
/// finite; `-0.0` is folded to `0.0`. Range checks are applied by the
/// enclosing [ColorBalanceTriple], because a residual delta may leave
/// the recipe guardrail. Web-safe: no `dart:io`.
final class BalanceRgb {
  factory BalanceRgb({
    required double r,
    required double g,
    required double b,
    String path = 'rgb',
    String code = gradeRecipeInvalid,
  }) {
    return BalanceRgb._(
      r: canonicalizeFinite(r, '$path.r', code: code),
      g: canonicalizeFinite(g, '$path.g', code: code),
      b: canonicalizeFinite(b, '$path.b', code: code),
    );
  }

  const BalanceRgb._({required this.r, required this.g, required this.b});

  /// Neutral lift: no shadow offset.
  static const zeros = BalanceRgb._(r: 0.0, g: 0.0, b: 0.0);

  /// Neutral gamma / gain: unit scale.
  static const ones = BalanceRgb._(r: 1.0, g: 1.0, b: 1.0);

  final double r;
  final double g;
  final double b;

  /// Channel-wise `this + (other - this) * t`.
  BalanceRgb lerp(BalanceRgb other, double t, {String path = 'rgb'}) {
    return BalanceRgb(
      r: lerpDouble(r, other.r, t),
      g: lerpDouble(g, other.g, t),
      b: lerpDouble(b, other.b, t),
      path: path,
    );
  }

  /// Channel-wise `this - other`.
  BalanceRgb minus(BalanceRgb other, {String path = 'rgb'}) {
    return BalanceRgb(
      r: r - other.r,
      g: g - other.g,
      b: b - other.b,
      path: path,
    );
  }

  Map<String, dynamic> toJson() => {'b': b, 'g': g, 'r': r};

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory BalanceRgb.fromJson(
    Map<String, dynamic> json, {
    String path = 'rgb',
    String code = gradeRecipeInvalid,
  }) {
    return BalanceRgb(
      r: requireFinite(json['r'], '$path.r', code: code),
      g: requireFinite(json['g'], '$path.g', code: code),
      b: requireFinite(json['b'], '$path.b', code: code),
      path: path,
      code: code,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BalanceRgb && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);
}

/// Three-way color balance: lift (shadow offset), gamma (midtone
/// power) and gain (highlight scale).
///
/// Neutral identity:
///   lift = (0, 0, 0), gamma = (1, 1, 1), gain = (1, 1, 1).
///
/// Guardrails (inclusive):
///   lift  ∈ [-1, +1] per channel,
///   gamma ∈ [0.1, 4.0] per channel (strictly positive),
///   gain  ∈ [0.1, 4.0] per channel (strictly positive).
/// Web-safe: no `dart:io`.
final class ColorBalanceTriple {
  factory ColorBalanceTriple({
    BalanceRgb lift = BalanceRgb.zeros,
    BalanceRgb gamma = BalanceRgb.ones,
    BalanceRgb gain = BalanceRgb.ones,
  }) {
    _requireLift(lift);
    _requireGamma(gamma);
    _requireGain(gain);
    return ColorBalanceTriple._(lift: lift, gamma: gamma, gain: gain);
  }

  const ColorBalanceTriple._({
    required this.lift,
    required this.gamma,
    required this.gain,
  });

  static const identity = ColorBalanceTriple._(
    lift: BalanceRgb.zeros,
    gamma: BalanceRgb.ones,
    gain: BalanceRgb.ones,
  );

  final BalanceRgb lift;
  final BalanceRgb gamma;
  final BalanceRgb gain;

  bool get isIdentity =>
      lift == BalanceRgb.zeros &&
      gamma == BalanceRgb.ones &&
      gain == BalanceRgb.ones;

  ColorBalanceTriple lerp(ColorBalanceTriple other, double t) {
    return ColorBalanceTriple(
      lift: lift.lerp(other.lift, t, path: 'lift'),
      gamma: gamma.lerp(other.gamma, t, path: 'gamma'),
      gain: gain.lerp(other.gain, t, path: 'gain'),
    );
  }

  Map<String, dynamic> toJson() => {
    'gain': gain.toJson(),
    'gamma': gamma.toJson(),
    'lift': lift.toJson(),
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory ColorBalanceTriple.fromJson(Map<String, dynamic> json) {
    return ColorBalanceTriple(
      lift: BalanceRgb.fromJson(
        requireObject(json['lift'], 'lift', code: gradeRecipeInvalid),
        path: 'lift',
      ),
      gamma: BalanceRgb.fromJson(
        requireObject(json['gamma'], 'gamma', code: gradeRecipeInvalid),
        path: 'gamma',
      ),
      gain: BalanceRgb.fromJson(
        requireObject(json['gain'], 'gain', code: gradeRecipeInvalid),
        path: 'gain',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColorBalanceTriple &&
      other.lift == lift &&
      other.gamma == gamma &&
      other.gain == gain;

  @override
  int get hashCode => Object.hash(lift, gamma, gain);
}

void _requireLift(BalanceRgb lift) {
  _requireChannelRange(lift.r, 'lift.r', gradeMinLift, gradeMaxLift);
  _requireChannelRange(lift.g, 'lift.g', gradeMinLift, gradeMaxLift);
  _requireChannelRange(lift.b, 'lift.b', gradeMinLift, gradeMaxLift);
}

void _requireGamma(BalanceRgb gamma) {
  _requireChannelRange(gamma.r, 'gamma.r', gradeMinGamma, gradeMaxGamma);
  _requireChannelRange(gamma.g, 'gamma.g', gradeMinGamma, gradeMaxGamma);
  _requireChannelRange(gamma.b, 'gamma.b', gradeMinGamma, gradeMaxGamma);
}

void _requireGain(BalanceRgb gain) {
  _requireChannelRange(gain.r, 'gain.r', gradeMinGain, gradeMaxGain);
  _requireChannelRange(gain.g, 'gain.g', gradeMinGain, gradeMaxGain);
  _requireChannelRange(gain.b, 'gain.b', gradeMinGain, gradeMaxGain);
}

void _requireChannelRange(double value, String path, double min, double max) {
  requireRange(value, path, code: gradeRecipeInvalid, min: min, max: max);
}

/// Serializable per-shot grade recipe: exposure, white balance,
/// contrast, saturation, highlight / shadow, three-way color balance
/// and an optional LUT reference.
///
/// [GradeRecipe.identity] is the neutral / uncorrected recipe:
/// exposure 0 EV, D65 (6504 K), tint 0, contrast 1, saturation 1,
/// highlights / shadows 0, lift 0 / gamma 1 / gain 1, no LUT.
/// `lutId == null` requires `lutMix == 0`. Web-safe: no `dart:io`.
final class GradeRecipe {
  factory GradeRecipe({
    String? recipeId,
    required String shotId,
    double exposureEv = 0.0,
    double temperatureKelvin = identityTemperatureKelvin,
    double tint = 0.0,
    double contrast = 1.0,
    double saturation = 1.0,
    double highlights = 0.0,
    double shadows = 0.0,
    ColorBalanceTriple colorBalance = ColorBalanceTriple.identity,
    String? lutId,
    double lutMix = 0.0,
  }) {
    final id = requireNonEmptyString(
      shotId,
      'shotId',
      code: gradeRecipeInvalid,
    );
    final rid = optionalNonEmptyString(
      recipeId,
      'recipeId',
      code: gradeRecipeInvalid,
    );
    final ev = canonicalizeFinite(
      exposureEv,
      'exposureEv',
      code: gradeRecipeInvalid,
    );
    requireRange(
      ev,
      'exposureEv',
      code: gradeRecipeInvalid,
      min: gradeMinExposureEv,
      max: gradeMaxExposureEv,
    );
    final cct = canonicalizeFinite(
      temperatureKelvin,
      'temperatureKelvin',
      code: gradeRecipeInvalid,
    );
    requireRange(
      cct,
      'temperatureKelvin',
      code: gradeRecipeInvalid,
      min: gradeMinTemperatureKelvin,
      max: gradeMaxTemperatureKelvin,
    );
    final cTint = canonicalizeFinite(tint, 'tint', code: gradeRecipeInvalid);
    requireRange(
      cTint,
      'tint',
      code: gradeRecipeInvalid,
      min: gradeMinTint,
      max: gradeMaxTint,
    );
    final cContrast = canonicalizeFinite(
      contrast,
      'contrast',
      code: gradeRecipeInvalid,
    );
    requireRange(
      cContrast,
      'contrast',
      code: gradeRecipeInvalid,
      min: gradeMinContrast,
      max: gradeMaxContrast,
    );
    final cSat = canonicalizeFinite(
      saturation,
      'saturation',
      code: gradeRecipeInvalid,
    );
    requireRange(
      cSat,
      'saturation',
      code: gradeRecipeInvalid,
      min: gradeMinSaturation,
      max: gradeMaxSaturation,
    );
    final cHighlights = canonicalizeFinite(
      highlights,
      'highlights',
      code: gradeRecipeInvalid,
    );
    requireRange(
      cHighlights,
      'highlights',
      code: gradeRecipeInvalid,
      min: gradeMinHighlightShadow,
      max: gradeMaxHighlightShadow,
    );
    final cShadows = canonicalizeFinite(
      shadows,
      'shadows',
      code: gradeRecipeInvalid,
    );
    requireRange(
      cShadows,
      'shadows',
      code: gradeRecipeInvalid,
      min: gradeMinHighlightShadow,
      max: gradeMaxHighlightShadow,
    );
    final resolvedLutId = optionalNonEmptyString(
      lutId,
      'lutId',
      code: gradeRecipeInvalid,
    );
    final cMix = canonicalizeFinite(lutMix, 'lutMix', code: gradeRecipeInvalid);
    requireUnitRange(cMix, 'lutMix', code: gradeRecipeInvalid);
    if (resolvedLutId == null && cMix != 0.0) {
      throwInvalid(gradeRecipeInvalid, 'lutMix');
    }
    return GradeRecipe._(
      recipeId: rid,
      shotId: id,
      exposureEv: ev,
      temperatureKelvin: cct,
      tint: cTint,
      contrast: cContrast,
      saturation: cSat,
      highlights: cHighlights,
      shadows: cShadows,
      colorBalance: colorBalance,
      lutId: resolvedLutId,
      lutMix: cMix,
    );
  }

  /// Neutral identity recipe for [shotId].
  factory GradeRecipe.identity({required String shotId, String? recipeId}) {
    return GradeRecipe(shotId: shotId, recipeId: recipeId);
  }

  const GradeRecipe._({
    required this.recipeId,
    required this.shotId,
    required this.exposureEv,
    required this.temperatureKelvin,
    required this.tint,
    required this.contrast,
    required this.saturation,
    required this.highlights,
    required this.shadows,
    required this.colorBalance,
    required this.lutId,
    required this.lutMix,
  });

  final String? recipeId;
  final String shotId;
  final double exposureEv;
  final double temperatureKelvin;
  final double tint;
  final double contrast;
  final double saturation;
  final double highlights;
  final double shadows;
  final ColorBalanceTriple colorBalance;
  final String? lutId;
  final double lutMix;

  /// True when every transferable parameter is exactly the identity
  /// (ignoring [shotId] and [recipeId]).
  bool get isIdentity =>
      exposureEv == 0.0 &&
      temperatureKelvin == identityTemperatureKelvin &&
      tint == 0.0 &&
      contrast == 1.0 &&
      saturation == 1.0 &&
      highlights == 0.0 &&
      shadows == 0.0 &&
      colorBalance.isIdentity &&
      lutId == null &&
      lutMix == 0.0;

  /// Copy this recipe onto a different shot, optionally replacing
  /// [recipeId]. Transferable parameters are unchanged.
  GradeRecipe retarget({required String shotId, String? recipeId}) {
    return GradeRecipe(
      recipeId: recipeId,
      shotId: shotId,
      exposureEv: exposureEv,
      temperatureKelvin: temperatureKelvin,
      tint: tint,
      contrast: contrast,
      saturation: saturation,
      highlights: highlights,
      shadows: shadows,
      colorBalance: colorBalance,
      lutId: lutId,
      lutMix: lutMix,
    );
  }

  /// True when every transferable parameter equals [other]
  /// (`shotId` / `recipeId` are ignored).
  bool sameTransferableParams(GradeRecipe other) {
    return exposureEv == other.exposureEv &&
        temperatureKelvin == other.temperatureKelvin &&
        tint == other.tint &&
        contrast == other.contrast &&
        saturation == other.saturation &&
        highlights == other.highlights &&
        shadows == other.shadows &&
        colorBalance == other.colorBalance &&
        lutId == other.lutId &&
        lutMix == other.lutMix;
  }

  /// Linear interpolation of every transferable parameter toward
  /// [other] by [t] in `0..=1`. LUT identifiers follow the rules
  /// documented on [LookMatchPlanner].
  GradeRecipe lerpToward(
    GradeRecipe other,
    double t, {
    required String shotId,
    String? recipeId,
    bool transferReferenceLut = true,
  }) {
    final strength = canonicalizeFinite(
      t,
      'transferStrength',
      code: lookMatchInvalid,
    );
    requireUnitRange(strength, 'transferStrength', code: lookMatchInvalid);
    final (resolvedLutId, resolvedLutMix) = lerpLut(
      currentLutId: lutId,
      currentLutMix: lutMix,
      referenceLutId: other.lutId,
      referenceLutMix: other.lutMix,
      strength: strength,
      transferReferenceLut: transferReferenceLut,
    );
    return GradeRecipe(
      recipeId: recipeId,
      shotId: shotId,
      exposureEv: lerpDouble(exposureEv, other.exposureEv, strength),
      temperatureKelvin: lerpDouble(
        temperatureKelvin,
        other.temperatureKelvin,
        strength,
      ),
      tint: lerpDouble(tint, other.tint, strength),
      contrast: lerpDouble(contrast, other.contrast, strength),
      saturation: lerpDouble(saturation, other.saturation, strength),
      highlights: lerpDouble(highlights, other.highlights, strength),
      shadows: lerpDouble(shadows, other.shadows, strength),
      colorBalance: colorBalance.lerp(other.colorBalance, strength),
      lutId: resolvedLutId,
      lutMix: resolvedLutMix,
    );
  }

  Map<String, dynamic> toJson() => {
    'colorBalance': colorBalance.toJson(),
    'contrast': contrast,
    'exposureEv': exposureEv,
    'highlights': highlights,
    'lutId': lutId,
    'lutMix': lutMix,
    'recipeId': recipeId,
    'saturation': saturation,
    'shadows': shadows,
    'shotId': shotId,
    'temperatureKelvin': temperatureKelvin,
    'tint': tint,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory GradeRecipe.fromJson(Map<String, dynamic> json) {
    return GradeRecipe(
      recipeId: optionalNonEmptyString(
        json['recipeId'],
        'recipeId',
        code: gradeRecipeInvalid,
      ),
      shotId: requireNonEmptyString(
        json['shotId'],
        'shotId',
        code: gradeRecipeInvalid,
      ),
      exposureEv: requireFinite(
        json['exposureEv'],
        'exposureEv',
        code: gradeRecipeInvalid,
      ),
      temperatureKelvin: requireFinite(
        json['temperatureKelvin'],
        'temperatureKelvin',
        code: gradeRecipeInvalid,
      ),
      tint: requireFinite(json['tint'], 'tint', code: gradeRecipeInvalid),
      contrast: requireFinite(
        json['contrast'],
        'contrast',
        code: gradeRecipeInvalid,
      ),
      saturation: requireFinite(
        json['saturation'],
        'saturation',
        code: gradeRecipeInvalid,
      ),
      highlights: requireFinite(
        json['highlights'],
        'highlights',
        code: gradeRecipeInvalid,
      ),
      shadows: requireFinite(
        json['shadows'],
        'shadows',
        code: gradeRecipeInvalid,
      ),
      colorBalance: ColorBalanceTriple.fromJson(
        requireObject(
          json['colorBalance'],
          'colorBalance',
          code: gradeRecipeInvalid,
        ),
      ),
      lutId: optionalNonEmptyString(
        json['lutId'],
        'lutId',
        code: gradeRecipeInvalid,
      ),
      lutMix: requireFinite(json['lutMix'], 'lutMix', code: gradeRecipeInvalid),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GradeRecipe &&
      other.recipeId == recipeId &&
      other.shotId == shotId &&
      other.exposureEv == exposureEv &&
      other.temperatureKelvin == temperatureKelvin &&
      other.tint == tint &&
      other.contrast == contrast &&
      other.saturation == saturation &&
      other.highlights == highlights &&
      other.shadows == shadows &&
      other.colorBalance == colorBalance &&
      other.lutId == lutId &&
      other.lutMix == lutMix;

  @override
  int get hashCode => Object.hash(
    recipeId,
    shotId,
    exposureEv,
    temperatureKelvin,
    tint,
    contrast,
    saturation,
    highlights,
    shadows,
    colorBalance,
    lutId,
    lutMix,
  );
}

/// Signed parameter residuals of one recipe versus another (current
/// or reference). LUT identifier changes are recorded separately
/// from the numeric [lutMix] residual. Web-safe: no `dart:io`.
final class GradeRecipeDelta {
  factory GradeRecipeDelta({
    required double exposureEv,
    required double temperatureKelvin,
    required double tint,
    required double contrast,
    required double saturation,
    required double highlights,
    required double shadows,
    required BalanceRgb lift,
    required BalanceRgb gamma,
    required BalanceRgb gain,
    required double lutMix,
    required bool lutIdChanged,
  }) {
    return GradeRecipeDelta._(
      exposureEv: canonicalizeFinite(
        exposureEv,
        'exposureEv',
        code: gradeRecipeInvalid,
      ),
      temperatureKelvin: canonicalizeFinite(
        temperatureKelvin,
        'temperatureKelvin',
        code: gradeRecipeInvalid,
      ),
      tint: canonicalizeFinite(tint, 'tint', code: gradeRecipeInvalid),
      contrast: canonicalizeFinite(
        contrast,
        'contrast',
        code: gradeRecipeInvalid,
      ),
      saturation: canonicalizeFinite(
        saturation,
        'saturation',
        code: gradeRecipeInvalid,
      ),
      highlights: canonicalizeFinite(
        highlights,
        'highlights',
        code: gradeRecipeInvalid,
      ),
      shadows: canonicalizeFinite(shadows, 'shadows', code: gradeRecipeInvalid),
      lift: lift,
      gamma: gamma,
      gain: gain,
      lutMix: canonicalizeFinite(lutMix, 'lutMix', code: gradeRecipeInvalid),
      lutIdChanged: lutIdChanged,
    );
  }

  /// [towards] minus [from] for every transferable numeric field.
  factory GradeRecipeDelta.between(GradeRecipe from, GradeRecipe towards) {
    return GradeRecipeDelta(
      exposureEv: towards.exposureEv - from.exposureEv,
      temperatureKelvin: towards.temperatureKelvin - from.temperatureKelvin,
      tint: towards.tint - from.tint,
      contrast: towards.contrast - from.contrast,
      saturation: towards.saturation - from.saturation,
      highlights: towards.highlights - from.highlights,
      shadows: towards.shadows - from.shadows,
      lift: towards.colorBalance.lift.minus(
        from.colorBalance.lift,
        path: 'lift',
      ),
      gamma: towards.colorBalance.gamma.minus(
        from.colorBalance.gamma,
        path: 'gamma',
      ),
      gain: towards.colorBalance.gain.minus(
        from.colorBalance.gain,
        path: 'gain',
      ),
      lutMix: towards.lutMix - from.lutMix,
      lutIdChanged: towards.lutId != from.lutId,
    );
  }

  const GradeRecipeDelta._({
    required this.exposureEv,
    required this.temperatureKelvin,
    required this.tint,
    required this.contrast,
    required this.saturation,
    required this.highlights,
    required this.shadows,
    required this.lift,
    required this.gamma,
    required this.gain,
    required this.lutMix,
    required this.lutIdChanged,
  });

  final double exposureEv;
  final double temperatureKelvin;
  final double tint;
  final double contrast;
  final double saturation;
  final double highlights;
  final double shadows;
  final BalanceRgb lift;
  final BalanceRgb gamma;
  final BalanceRgb gain;
  final double lutMix;
  final bool lutIdChanged;

  /// True when every numeric residual is 0 and the LUT id is unchanged.
  bool get isZero =>
      exposureEv == 0.0 &&
      temperatureKelvin == 0.0 &&
      tint == 0.0 &&
      contrast == 0.0 &&
      saturation == 0.0 &&
      highlights == 0.0 &&
      shadows == 0.0 &&
      lift == BalanceRgb.zeros &&
      gamma == BalanceRgb.zeros &&
      gain == BalanceRgb.zeros &&
      lutMix == 0.0 &&
      !lutIdChanged;

  Map<String, dynamic> toJson() => {
    'contrast': contrast,
    'exposureEv': exposureEv,
    'gain': gain.toJson(),
    'gamma': gamma.toJson(),
    'highlights': highlights,
    'lift': lift.toJson(),
    'lutIdChanged': lutIdChanged,
    'lutMix': lutMix,
    'saturation': saturation,
    'shadows': shadows,
    'temperatureKelvin': temperatureKelvin,
    'tint': tint,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory GradeRecipeDelta.fromJson(Map<String, dynamic> json) {
    return GradeRecipeDelta(
      exposureEv: requireFinite(
        json['exposureEv'],
        'exposureEv',
        code: gradeRecipeInvalid,
      ),
      temperatureKelvin: requireFinite(
        json['temperatureKelvin'],
        'temperatureKelvin',
        code: gradeRecipeInvalid,
      ),
      tint: requireFinite(json['tint'], 'tint', code: gradeRecipeInvalid),
      contrast: requireFinite(
        json['contrast'],
        'contrast',
        code: gradeRecipeInvalid,
      ),
      saturation: requireFinite(
        json['saturation'],
        'saturation',
        code: gradeRecipeInvalid,
      ),
      highlights: requireFinite(
        json['highlights'],
        'highlights',
        code: gradeRecipeInvalid,
      ),
      shadows: requireFinite(
        json['shadows'],
        'shadows',
        code: gradeRecipeInvalid,
      ),
      lift: BalanceRgb.fromJson(
        requireObject(json['lift'], 'lift', code: gradeRecipeInvalid),
        path: 'lift',
      ),
      gamma: BalanceRgb.fromJson(
        requireObject(json['gamma'], 'gamma', code: gradeRecipeInvalid),
        path: 'gamma',
      ),
      gain: BalanceRgb.fromJson(
        requireObject(json['gain'], 'gain', code: gradeRecipeInvalid),
        path: 'gain',
      ),
      lutMix: requireFinite(json['lutMix'], 'lutMix', code: gradeRecipeInvalid),
      lutIdChanged: requireBool(
        json['lutIdChanged'],
        'lutIdChanged',
        code: gradeRecipeInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GradeRecipeDelta &&
      other.exposureEv == exposureEv &&
      other.temperatureKelvin == temperatureKelvin &&
      other.tint == tint &&
      other.contrast == contrast &&
      other.saturation == saturation &&
      other.highlights == highlights &&
      other.shadows == shadows &&
      other.lift == lift &&
      other.gamma == gamma &&
      other.gain == gain &&
      other.lutMix == lutMix &&
      other.lutIdChanged == lutIdChanged;

  @override
  int get hashCode => Object.hash(
    exposureEv,
    temperatureKelvin,
    tint,
    contrast,
    saturation,
    highlights,
    shadows,
    lift,
    gamma,
    gain,
    lutMix,
    lutIdChanged,
  );
}

/// LUT identifier / mix interpolation used by [GradeRecipe.lerpToward]
/// and [LookMatchPlanner].
///
/// Strength `0` never introduces the reference LUT. When
/// [transferReferenceLut] is true and strength is positive, a
/// reference LUT id is adopted and [lutMix] is lerped from `0` (or
/// from the current mix if the identifiers already match) toward the
/// reference mix. When the reference has no LUT, the current mix is
/// faded toward `0` and the identifier is cleared once the mix hits
/// `0`.
(String?, double) lerpLut({
  required String? currentLutId,
  required double currentLutMix,
  required String? referenceLutId,
  required double referenceLutMix,
  required double strength,
  required bool transferReferenceLut,
}) {
  if (strength == 0.0 || !transferReferenceLut) {
    return (
      currentLutId,
      canonicalizeFinite(currentLutMix, 'lutMix', code: gradeRecipeInvalid),
    );
  }
  if (referenceLutId != null) {
    final startMix = currentLutId == referenceLutId ? currentLutMix : 0.0;
    final mixed = canonicalizeFinite(
      lerpDouble(startMix, referenceLutMix, strength),
      'lutMix',
      code: gradeRecipeInvalid,
    );
    return (referenceLutId, mixed);
  }
  final mixed = canonicalizeFinite(
    lerpDouble(currentLutMix, 0.0, strength),
    'lutMix',
    code: gradeRecipeInvalid,
  );
  if (mixed == 0.0) {
    return (null, 0.0);
  }
  return (currentLutId, mixed);
}
