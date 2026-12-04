import 'dart:math' as math;

import 'grade_recipe.dart';
import 'look_match_codes.dart';
import 'look_match_plan.dart';
import 'look_match_stats.dart';
import 'look_match_validate.dart';

/// Planner configuration: per-parameter transfer clamps, skin-tone
/// protection, extreme-delta warning thresholds and LUT migration.
/// All values are finite and strictly validated. Web-safe: no
/// `dart:io`.
final class LookMatchConfig {
  factory LookMatchConfig({
    double gradeMaxExposureEvDelta = lookMatchDefaultMaxExposureEvDelta,
    double gradeMaxTemperatureKelvinDelta =
        lookMatchDefaultMaxTemperatureKelvinDelta,
    double gradeMaxTintDelta = lookMatchDefaultMaxTintDelta,
    double gradeMaxContrastDelta = lookMatchDefaultMaxContrastDelta,
    double gradeMaxSaturationDelta = lookMatchDefaultMaxSaturationDelta,
    double gradeMaxHighlightShadowDelta =
        lookMatchDefaultMaxHighlightShadowDelta,
    double gradeMaxLiftDelta = lookMatchDefaultMaxLiftDelta,
    double gradeMaxGammaDelta = lookMatchDefaultMaxGammaDelta,
    double gradeMaxGainDelta = lookMatchDefaultMaxGainDelta,
    double maxLutMixDelta = lookMatchDefaultMaxLutMixDelta,
    bool skinProtectionEnabled = lookMatchDefaultSkinProtectionEnabled,
    double skinToneHighRatioThreshold =
        lookMatchDefaultSkinToneHighRatioThreshold,
    double skinProtectionStrength = lookMatchDefaultSkinProtectionStrength,
    double skinProtectionTemperatureKelvinTrigger =
        lookMatchDefaultSkinProtectionTemperatureKelvinTrigger,
    double skinProtectionTintTrigger =
        lookMatchDefaultSkinProtectionTintTrigger,
    double skinProtectionSaturationTrigger =
        lookMatchDefaultSkinProtectionSaturationTrigger,
    double extremeExposureEvThreshold =
        lookMatchDefaultExtremeExposureEvThreshold,
    double extremeSaturationThreshold =
        lookMatchDefaultExtremeSaturationThreshold,
    double extremeContrastThreshold = lookMatchDefaultExtremeContrastThreshold,
    double extremeTemperatureKelvinThreshold =
        lookMatchDefaultExtremeTemperatureKelvinThreshold,
    double extremeTintThreshold = lookMatchDefaultExtremeTintThreshold,
    bool transferReferenceLut = lookMatchDefaultTransferReferenceLut,
  }) {
    return LookMatchConfig._(
      gradeMaxExposureEvDelta: _requirePositive(
        gradeMaxExposureEvDelta,
        'gradeMaxExposureEvDelta',
      ),
      gradeMaxTemperatureKelvinDelta: _requirePositive(
        gradeMaxTemperatureKelvinDelta,
        'gradeMaxTemperatureKelvinDelta',
      ),
      gradeMaxTintDelta: _requirePositive(
        gradeMaxTintDelta,
        'gradeMaxTintDelta',
      ),
      gradeMaxContrastDelta: _requirePositive(
        gradeMaxContrastDelta,
        'gradeMaxContrastDelta',
      ),
      gradeMaxSaturationDelta: _requirePositive(
        gradeMaxSaturationDelta,
        'gradeMaxSaturationDelta',
      ),
      gradeMaxHighlightShadowDelta: _requirePositive(
        gradeMaxHighlightShadowDelta,
        'gradeMaxHighlightShadowDelta',
      ),
      gradeMaxLiftDelta: _requirePositive(
        gradeMaxLiftDelta,
        'gradeMaxLiftDelta',
      ),
      gradeMaxGammaDelta: _requirePositive(
        gradeMaxGammaDelta,
        'gradeMaxGammaDelta',
      ),
      gradeMaxGainDelta: _requirePositive(
        gradeMaxGainDelta,
        'gradeMaxGainDelta',
      ),
      maxLutMixDelta: _requirePositive(maxLutMixDelta, 'maxLutMixDelta'),
      skinProtectionEnabled: skinProtectionEnabled,
      skinToneHighRatioThreshold: _requireUnit(
        skinToneHighRatioThreshold,
        'skinToneHighRatioThreshold',
      ),
      skinProtectionStrength: _requireUnit(
        skinProtectionStrength,
        'skinProtectionStrength',
      ),
      skinProtectionTemperatureKelvinTrigger: _requirePositive(
        skinProtectionTemperatureKelvinTrigger,
        'skinProtectionTemperatureKelvinTrigger',
      ),
      skinProtectionTintTrigger: _requirePositive(
        skinProtectionTintTrigger,
        'skinProtectionTintTrigger',
      ),
      skinProtectionSaturationTrigger: _requirePositive(
        skinProtectionSaturationTrigger,
        'skinProtectionSaturationTrigger',
      ),
      extremeExposureEvThreshold: _requirePositive(
        extremeExposureEvThreshold,
        'extremeExposureEvThreshold',
      ),
      extremeSaturationThreshold: _requirePositive(
        extremeSaturationThreshold,
        'extremeSaturationThreshold',
      ),
      extremeContrastThreshold: _requirePositive(
        extremeContrastThreshold,
        'extremeContrastThreshold',
      ),
      extremeTemperatureKelvinThreshold: _requirePositive(
        extremeTemperatureKelvinThreshold,
        'extremeTemperatureKelvinThreshold',
      ),
      extremeTintThreshold: _requirePositive(
        extremeTintThreshold,
        'extremeTintThreshold',
      ),
      transferReferenceLut: transferReferenceLut,
    );
  }

  const LookMatchConfig._({
    required this.gradeMaxExposureEvDelta,
    required this.gradeMaxTemperatureKelvinDelta,
    required this.gradeMaxTintDelta,
    required this.gradeMaxContrastDelta,
    required this.gradeMaxSaturationDelta,
    required this.gradeMaxHighlightShadowDelta,
    required this.gradeMaxLiftDelta,
    required this.gradeMaxGammaDelta,
    required this.gradeMaxGainDelta,
    required this.maxLutMixDelta,
    required this.skinProtectionEnabled,
    required this.skinToneHighRatioThreshold,
    required this.skinProtectionStrength,
    required this.skinProtectionTemperatureKelvinTrigger,
    required this.skinProtectionTintTrigger,
    required this.skinProtectionSaturationTrigger,
    required this.extremeExposureEvThreshold,
    required this.extremeSaturationThreshold,
    required this.extremeContrastThreshold,
    required this.extremeTemperatureKelvinThreshold,
    required this.extremeTintThreshold,
    required this.transferReferenceLut,
  });

  /// Built-in defaults used when the planner is constructed without
  /// an explicit config.
  static final defaults = LookMatchConfig();

  final double gradeMaxExposureEvDelta;
  final double gradeMaxTemperatureKelvinDelta;
  final double gradeMaxTintDelta;
  final double gradeMaxContrastDelta;
  final double gradeMaxSaturationDelta;
  final double gradeMaxHighlightShadowDelta;
  final double gradeMaxLiftDelta;
  final double gradeMaxGammaDelta;
  final double gradeMaxGainDelta;
  final double maxLutMixDelta;
  final bool skinProtectionEnabled;
  final double skinToneHighRatioThreshold;
  final double skinProtectionStrength;
  final double skinProtectionTemperatureKelvinTrigger;
  final double skinProtectionTintTrigger;
  final double skinProtectionSaturationTrigger;
  final double extremeExposureEvThreshold;
  final double extremeSaturationThreshold;
  final double extremeContrastThreshold;
  final double extremeTemperatureKelvinThreshold;
  final double extremeTintThreshold;
  final bool transferReferenceLut;

  Map<String, dynamic> toJson() => {
    'extremeContrastThreshold': extremeContrastThreshold,
    'extremeExposureEvThreshold': extremeExposureEvThreshold,
    'extremeSaturationThreshold': extremeSaturationThreshold,
    'extremeTemperatureKelvinThreshold': extremeTemperatureKelvinThreshold,
    'extremeTintThreshold': extremeTintThreshold,
    'gradeMaxContrastDelta': gradeMaxContrastDelta,
    'gradeMaxExposureEvDelta': gradeMaxExposureEvDelta,
    'gradeMaxGainDelta': gradeMaxGainDelta,
    'gradeMaxGammaDelta': gradeMaxGammaDelta,
    'gradeMaxHighlightShadowDelta': gradeMaxHighlightShadowDelta,
    'gradeMaxLiftDelta': gradeMaxLiftDelta,
    'maxLutMixDelta': maxLutMixDelta,
    'gradeMaxSaturationDelta': gradeMaxSaturationDelta,
    'gradeMaxTemperatureKelvinDelta': gradeMaxTemperatureKelvinDelta,
    'gradeMaxTintDelta': gradeMaxTintDelta,
    'skinProtectionEnabled': skinProtectionEnabled,
    'skinProtectionSaturationTrigger': skinProtectionSaturationTrigger,
    'skinProtectionStrength': skinProtectionStrength,
    'skinProtectionTemperatureKelvinTrigger':
        skinProtectionTemperatureKelvinTrigger,
    'skinProtectionTintTrigger': skinProtectionTintTrigger,
    'skinToneHighRatioThreshold': skinToneHighRatioThreshold,
    'transferReferenceLut': transferReferenceLut,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory LookMatchConfig.fromJson(Map<String, dynamic> json) {
    return LookMatchConfig(
      gradeMaxExposureEvDelta: requireFinite(
        json['gradeMaxExposureEvDelta'],
        'gradeMaxExposureEvDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxTemperatureKelvinDelta: requireFinite(
        json['gradeMaxTemperatureKelvinDelta'],
        'gradeMaxTemperatureKelvinDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxTintDelta: requireFinite(
        json['gradeMaxTintDelta'],
        'gradeMaxTintDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxContrastDelta: requireFinite(
        json['gradeMaxContrastDelta'],
        'gradeMaxContrastDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxSaturationDelta: requireFinite(
        json['gradeMaxSaturationDelta'],
        'gradeMaxSaturationDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxHighlightShadowDelta: requireFinite(
        json['gradeMaxHighlightShadowDelta'],
        'gradeMaxHighlightShadowDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxLiftDelta: requireFinite(
        json['gradeMaxLiftDelta'],
        'gradeMaxLiftDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxGammaDelta: requireFinite(
        json['gradeMaxGammaDelta'],
        'gradeMaxGammaDelta',
        code: lookMatchInvalid,
      ),
      gradeMaxGainDelta: requireFinite(
        json['gradeMaxGainDelta'],
        'gradeMaxGainDelta',
        code: lookMatchInvalid,
      ),
      maxLutMixDelta: requireFinite(
        json['maxLutMixDelta'],
        'maxLutMixDelta',
        code: lookMatchInvalid,
      ),
      skinProtectionEnabled: requireBool(
        json['skinProtectionEnabled'],
        'skinProtectionEnabled',
        code: lookMatchInvalid,
      ),
      skinToneHighRatioThreshold: requireFinite(
        json['skinToneHighRatioThreshold'],
        'skinToneHighRatioThreshold',
        code: lookMatchInvalid,
      ),
      skinProtectionStrength: requireFinite(
        json['skinProtectionStrength'],
        'skinProtectionStrength',
        code: lookMatchInvalid,
      ),
      skinProtectionTemperatureKelvinTrigger: requireFinite(
        json['skinProtectionTemperatureKelvinTrigger'],
        'skinProtectionTemperatureKelvinTrigger',
        code: lookMatchInvalid,
      ),
      skinProtectionTintTrigger: requireFinite(
        json['skinProtectionTintTrigger'],
        'skinProtectionTintTrigger',
        code: lookMatchInvalid,
      ),
      skinProtectionSaturationTrigger: requireFinite(
        json['skinProtectionSaturationTrigger'],
        'skinProtectionSaturationTrigger',
        code: lookMatchInvalid,
      ),
      extremeExposureEvThreshold: requireFinite(
        json['extremeExposureEvThreshold'],
        'extremeExposureEvThreshold',
        code: lookMatchInvalid,
      ),
      extremeSaturationThreshold: requireFinite(
        json['extremeSaturationThreshold'],
        'extremeSaturationThreshold',
        code: lookMatchInvalid,
      ),
      extremeContrastThreshold: requireFinite(
        json['extremeContrastThreshold'],
        'extremeContrastThreshold',
        code: lookMatchInvalid,
      ),
      extremeTemperatureKelvinThreshold: requireFinite(
        json['extremeTemperatureKelvinThreshold'],
        'extremeTemperatureKelvinThreshold',
        code: lookMatchInvalid,
      ),
      extremeTintThreshold: requireFinite(
        json['extremeTintThreshold'],
        'extremeTintThreshold',
        code: lookMatchInvalid,
      ),
      transferReferenceLut: requireBool(
        json['transferReferenceLut'],
        'transferReferenceLut',
        code: lookMatchInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LookMatchConfig &&
      other.gradeMaxExposureEvDelta == gradeMaxExposureEvDelta &&
      other.gradeMaxTemperatureKelvinDelta == gradeMaxTemperatureKelvinDelta &&
      other.gradeMaxTintDelta == gradeMaxTintDelta &&
      other.gradeMaxContrastDelta == gradeMaxContrastDelta &&
      other.gradeMaxSaturationDelta == gradeMaxSaturationDelta &&
      other.gradeMaxHighlightShadowDelta == gradeMaxHighlightShadowDelta &&
      other.gradeMaxLiftDelta == gradeMaxLiftDelta &&
      other.gradeMaxGammaDelta == gradeMaxGammaDelta &&
      other.gradeMaxGainDelta == gradeMaxGainDelta &&
      other.maxLutMixDelta == maxLutMixDelta &&
      other.skinProtectionEnabled == skinProtectionEnabled &&
      other.skinToneHighRatioThreshold == skinToneHighRatioThreshold &&
      other.skinProtectionStrength == skinProtectionStrength &&
      other.skinProtectionTemperatureKelvinTrigger ==
          skinProtectionTemperatureKelvinTrigger &&
      other.skinProtectionTintTrigger == skinProtectionTintTrigger &&
      other.skinProtectionSaturationTrigger ==
          skinProtectionSaturationTrigger &&
      other.extremeExposureEvThreshold == extremeExposureEvThreshold &&
      other.extremeSaturationThreshold == extremeSaturationThreshold &&
      other.extremeContrastThreshold == extremeContrastThreshold &&
      other.extremeTemperatureKelvinThreshold ==
          extremeTemperatureKelvinThreshold &&
      other.extremeTintThreshold == extremeTintThreshold &&
      other.transferReferenceLut == transferReferenceLut;

  @override
  int get hashCode => Object.hash(
    Object.hash(
      gradeMaxExposureEvDelta,
      gradeMaxTemperatureKelvinDelta,
      gradeMaxTintDelta,
      gradeMaxContrastDelta,
      gradeMaxSaturationDelta,
      gradeMaxHighlightShadowDelta,
      gradeMaxLiftDelta,
      gradeMaxGammaDelta,
      gradeMaxGainDelta,
      maxLutMixDelta,
    ),
    Object.hash(
      skinProtectionEnabled,
      skinToneHighRatioThreshold,
      skinProtectionStrength,
      skinProtectionTemperatureKelvinTrigger,
      skinProtectionTintTrigger,
      skinProtectionSaturationTrigger,
      extremeExposureEvThreshold,
      extremeSaturationThreshold,
      extremeContrastThreshold,
      extremeTemperatureKelvinThreshold,
      extremeTintThreshold,
      transferReferenceLut,
    ),
  );
}

double _requirePositive(double value, String path) {
  final parsed = canonicalizeFinite(value, path, code: lookMatchInvalid);
  if (parsed <= 0.0) {
    throwInvalid(lookMatchInvalid, path);
  }
  return parsed;
}

double _requireUnit(double value, String path) {
  final parsed = canonicalizeFinite(value, path, code: lookMatchInvalid);
  requireUnitRange(parsed, path, code: lookMatchInvalid);
  return parsed;
}

/// Structured bilingual warning attached to a per-shot transfer.
final class LookMatchWarning {
  factory LookMatchWarning({
    required String code,
    required String messageEn,
    required String messageZh,
  }) {
    return LookMatchWarning._(
      code: requireNonEmptyString(code, 'code', code: lookMatchInvalid),
      messageEn: messageEn,
      messageZh: messageZh,
    );
  }

  const LookMatchWarning._({
    required this.code,
    required this.messageEn,
    required this.messageZh,
  });

  final String code;
  final String messageEn;
  final String messageZh;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory LookMatchWarning.fromJson(Map<String, dynamic> json) {
    return LookMatchWarning(
      code: requireNonEmptyString(json['code'], 'code', code: lookMatchInvalid),
      messageEn: requireString(
        json['messageEn'],
        'messageEn',
        code: lookMatchInvalid,
      ),
      messageZh: requireString(
        json['messageZh'],
        'messageZh',
        code: lookMatchInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LookMatchWarning &&
      other.code == code &&
      other.messageEn == messageEn &&
      other.messageZh == messageZh;

  @override
  int get hashCode => Object.hash(code, messageEn, messageZh);
}

/// Planned per-shot grade-recipe transfer toward the hero recipe.
final class LookMatchTransfer {
  factory LookMatchTransfer({
    required String shotId,
    required GradeRecipe sourceRecipe,
    required GradeRecipe transferredRecipe,
    required GradeRecipeDelta deltaVsCurrent,
    required GradeRecipeDelta deltaVsReference,
    required List<LookMatchWarning> warnings,
    required double confidenceScore,
    required bool skinProtectionApplied,
    required List<String> clampedDimensions,
  }) {
    final id = requireNonEmptyString(shotId, 'shotId', code: lookMatchInvalid);
    if (sourceRecipe.shotId != id) {
      throwInvalid(lookMatchInvalid, 'sourceRecipe.shotId');
    }
    if (transferredRecipe.shotId != id) {
      throwInvalid(lookMatchInvalid, 'transferredRecipe.shotId');
    }
    final confidence = canonicalizeFinite(
      confidenceScore,
      'confidenceScore',
      code: lookMatchInvalid,
    );
    requireUnitRange(confidence, 'confidenceScore', code: lookMatchInvalid);

    final dimensions = [...clampedDimensions]..sort();
    for (final name in dimensions) {
      if (name.isEmpty) {
        throwInvalid(lookMatchInvalid, 'clampedDimensions');
      }
    }
    final unique = <String>[];
    for (final name in dimensions) {
      if (unique.isEmpty || unique.last != name) {
        unique.add(name);
      }
    }

    final sortedWarnings = [...warnings]
      ..sort((a, b) {
        final byCode = a.code.compareTo(b.code);
        if (byCode != 0) return byCode;
        final byEn = a.messageEn.compareTo(b.messageEn);
        if (byEn != 0) return byEn;
        return a.messageZh.compareTo(b.messageZh);
      });

    return LookMatchTransfer._(
      shotId: id,
      sourceRecipe: sourceRecipe,
      transferredRecipe: transferredRecipe,
      deltaVsCurrent: deltaVsCurrent,
      deltaVsReference: deltaVsReference,
      warnings: List<LookMatchWarning>.unmodifiable(sortedWarnings),
      confidenceScore: confidence,
      skinProtectionApplied: skinProtectionApplied,
      clampedDimensions: List<String>.unmodifiable(unique),
    );
  }

  const LookMatchTransfer._({
    required this.shotId,
    required this.sourceRecipe,
    required this.transferredRecipe,
    required this.deltaVsCurrent,
    required this.deltaVsReference,
    required this.warnings,
    required this.confidenceScore,
    required this.skinProtectionApplied,
    required this.clampedDimensions,
  });

  final String shotId;
  final GradeRecipe sourceRecipe;
  final GradeRecipe transferredRecipe;
  final GradeRecipeDelta deltaVsCurrent;
  final GradeRecipeDelta deltaVsReference;
  final List<LookMatchWarning> warnings;
  final double confidenceScore;
  final bool skinProtectionApplied;
  final List<String> clampedDimensions;

  bool get wasClamped => clampedDimensions.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'clampedDimensions': List<String>.from(clampedDimensions),
    'confidenceScore': confidenceScore,
    'deltaVsCurrent': deltaVsCurrent.toJson(),
    'deltaVsReference': deltaVsReference.toJson(),
    'shotId': shotId,
    'skinProtectionApplied': skinProtectionApplied,
    'sourceRecipe': sourceRecipe.toJson(),
    'transferredRecipe': transferredRecipe.toJson(),
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory LookMatchTransfer.fromJson(Map<String, dynamic> json) {
    final warningsRaw = json['warnings'];
    if (warningsRaw is! List) {
      throwInvalid(lookMatchInvalid, 'warnings');
    }
    return LookMatchTransfer(
      shotId: requireNonEmptyString(
        json['shotId'],
        'shotId',
        code: lookMatchInvalid,
      ),
      sourceRecipe: GradeRecipe.fromJson(
        requireObject(
          json['sourceRecipe'],
          'sourceRecipe',
          code: lookMatchInvalid,
        ),
      ),
      transferredRecipe: GradeRecipe.fromJson(
        requireObject(
          json['transferredRecipe'],
          'transferredRecipe',
          code: lookMatchInvalid,
        ),
      ),
      deltaVsCurrent: GradeRecipeDelta.fromJson(
        requireObject(
          json['deltaVsCurrent'],
          'deltaVsCurrent',
          code: lookMatchInvalid,
        ),
      ),
      deltaVsReference: GradeRecipeDelta.fromJson(
        requireObject(
          json['deltaVsReference'],
          'deltaVsReference',
          code: lookMatchInvalid,
        ),
      ),
      warnings: [
        for (var i = 0; i < warningsRaw.length; i++)
          LookMatchWarning.fromJson(
            requireObject(
              warningsRaw[i],
              'warnings[$i]',
              code: lookMatchInvalid,
            ),
          ),
      ],
      confidenceScore: requireFinite(
        json['confidenceScore'],
        'confidenceScore',
        code: lookMatchInvalid,
      ),
      skinProtectionApplied: requireBool(
        json['skinProtectionApplied'],
        'skinProtectionApplied',
        code: lookMatchInvalid,
      ),
      clampedDimensions: requireStringList(
        json['clampedDimensions'],
        'clampedDimensions',
        code: lookMatchInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LookMatchTransfer &&
      other.shotId == shotId &&
      other.sourceRecipe == sourceRecipe &&
      other.transferredRecipe == transferredRecipe &&
      other.deltaVsCurrent == deltaVsCurrent &&
      other.deltaVsReference == deltaVsReference &&
      listEquals(other.warnings, warnings) &&
      other.confidenceScore == confidenceScore &&
      other.skinProtectionApplied == skinProtectionApplied &&
      listEquals(other.clampedDimensions, clampedDimensions);

  @override
  int get hashCode => Object.hash(
    shotId,
    sourceRecipe,
    transferredRecipe,
    deltaVsCurrent,
    deltaVsReference,
    Object.hashAll(warnings),
    confidenceScore,
    skinProtectionApplied,
    Object.hashAll(clampedDimensions),
  );
}

/// Deterministic look-match planner: one hero [GradeRecipe], N
/// target shots and a transfer strength in `0..=1`.
///
/// Strength `0` keeps each target's current recipe (or identity).
/// Strength `1` with no clamp and no skin-tone protection aligns
/// every transferable parameter with the hero recipe (`shotId` /
/// `recipeId` excluded). Intermediate strengths lerp linearly, so
/// `0.5` is the exact midpoint of exposure, saturation and the other
/// continuous parameters. A shuffled target list always yields the
/// same [LookMatchPlan] (lexicographic `shotId` order). Web-safe: no
/// `dart:io`.
final class LookMatchPlanner {
  LookMatchPlanner({LookMatchConfig? config})
    : config = config ?? LookMatchConfig.defaults;

  final LookMatchConfig config;

  /// Plan a transfer for every target shot. Duplicate `shotId`
  /// values in [targets] are rejected. An empty target list yields
  /// an empty plan. [transferStrength] must be a finite value in
  /// `0..=1`.
  LookMatchPlan plan({
    required GradeRecipe referenceRecipe,
    LookMatchShotStats? referenceStats,
    required List<LookMatchTargetShot> targets,
    required double transferStrength,
  }) {
    final strength = canonicalizeFinite(
      transferStrength,
      'transferStrength',
      code: lookMatchInvalid,
    );
    requireUnitRange(strength, 'transferStrength', code: lookMatchInvalid);
    if (referenceStats != null &&
        referenceStats.shotId != referenceRecipe.shotId) {
      throwInvalid(lookMatchInvalid, 'referenceStats.shotId');
    }
    final seen = <String>{};
    for (final shot in targets) {
      if (!seen.add(shot.shotId)) {
        throwInvalid(lookMatchInvalid, 'targets.shotId');
      }
    }
    final transfers = [
      for (final shot in targets)
        _transfer(
          reference: referenceRecipe,
          referenceStats: referenceStats,
          target: shot,
          strength: strength,
        ),
    ]..sort((a, b) => a.shotId.compareTo(b.shotId));
    return LookMatchPlan(
      referenceRecipe: referenceRecipe,
      referenceStats: referenceStats,
      transferStrength: strength,
      config: config,
      transfers: transfers,
    );
  }

  LookMatchTransfer _transfer({
    required GradeRecipe reference,
    required LookMatchShotStats? referenceStats,
    required LookMatchTargetShot target,
    required double strength,
  }) {
    final current = target.resolvedRecipe;
    var proposed = current.lerpToward(
      reference,
      strength,
      shotId: target.shotId,
      recipeId: current.recipeId,
      transferReferenceLut: config.transferReferenceLut,
    );

    var skinProtectionApplied = false;
    if (config.skinProtectionEnabled) {
      final skinRatio = math.max(
        target.stats?.skinTonePixelRatio ?? 0.0,
        referenceStats?.skinTonePixelRatio ?? 0.0,
      );
      if (skinRatio >= config.skinToneHighRatioThreshold) {
        final dTemp = (proposed.temperatureKelvin - current.temperatureKelvin)
            .abs();
        final dTint = (proposed.tint - current.tint).abs();
        final dSat = (proposed.saturation - current.saturation).abs();
        final extreme =
            dTemp >= config.skinProtectionTemperatureKelvinTrigger ||
            dTint >= config.skinProtectionTintTrigger ||
            dSat >= config.skinProtectionSaturationTrigger;
        if (extreme) {
          final span = 1.0 - config.skinToneHighRatioThreshold;
          final excess = span <= 0.0
              ? 1.0
              : ((skinRatio - config.skinToneHighRatioThreshold) / span).clamp(
                  0.0,
                  1.0,
                );
          final weight = 0.35 + 0.65 * excess;
          final keep = (1.0 - config.skinProtectionStrength * weight)
              .clamp(0.0, 1.0)
              .toDouble();
          proposed = GradeRecipe(
            recipeId: proposed.recipeId,
            shotId: proposed.shotId,
            exposureEv: proposed.exposureEv,
            temperatureKelvin:
                current.temperatureKelvin +
                (proposed.temperatureKelvin - current.temperatureKelvin) * keep,
            tint: current.tint + (proposed.tint - current.tint) * keep,
            contrast: proposed.contrast,
            saturation:
                current.saturation +
                (proposed.saturation - current.saturation) * keep,
            highlights: proposed.highlights,
            shadows: proposed.shadows,
            colorBalance: proposed.colorBalance,
            lutId: proposed.lutId,
            lutMix: proposed.lutMix,
          );
          skinProtectionApplied = true;
        }
      }
    }

    final clamped = <String>[];
    final exposureEv = _clampDelta(
      proposed.exposureEv,
      current.exposureEv,
      config.gradeMaxExposureEvDelta,
      gradeMinExposureEv,
      gradeMaxExposureEv,
      'exposureEv',
      clamped,
    );
    final temperatureKelvin = _clampDelta(
      proposed.temperatureKelvin,
      current.temperatureKelvin,
      config.gradeMaxTemperatureKelvinDelta,
      gradeMinTemperatureKelvin,
      gradeMaxTemperatureKelvin,
      'temperatureKelvin',
      clamped,
    );
    final tint = _clampDelta(
      proposed.tint,
      current.tint,
      config.gradeMaxTintDelta,
      gradeMinTint,
      gradeMaxTint,
      'tint',
      clamped,
    );
    final contrast = _clampDelta(
      proposed.contrast,
      current.contrast,
      config.gradeMaxContrastDelta,
      gradeMinContrast,
      gradeMaxContrast,
      'contrast',
      clamped,
    );
    final saturation = _clampDelta(
      proposed.saturation,
      current.saturation,
      config.gradeMaxSaturationDelta,
      gradeMinSaturation,
      gradeMaxSaturation,
      'saturation',
      clamped,
    );
    final highlights = _clampDelta(
      proposed.highlights,
      current.highlights,
      config.gradeMaxHighlightShadowDelta,
      gradeMinHighlightShadow,
      gradeMaxHighlightShadow,
      'highlights',
      clamped,
    );
    final shadows = _clampDelta(
      proposed.shadows,
      current.shadows,
      config.gradeMaxHighlightShadowDelta,
      gradeMinHighlightShadow,
      gradeMaxHighlightShadow,
      'shadows',
      clamped,
    );
    final lift = _clampRgb(
      proposed.colorBalance.lift,
      current.colorBalance.lift,
      config.gradeMaxLiftDelta,
      gradeMinLift,
      gradeMaxLift,
      'lift',
      clamped,
    );
    final gamma = _clampRgb(
      proposed.colorBalance.gamma,
      current.colorBalance.gamma,
      config.gradeMaxGammaDelta,
      gradeMinGamma,
      gradeMaxGamma,
      'gamma',
      clamped,
    );
    final gain = _clampRgb(
      proposed.colorBalance.gain,
      current.colorBalance.gain,
      config.gradeMaxGainDelta,
      gradeMinGain,
      gradeMaxGain,
      'gain',
      clamped,
    );
    var lutMix = _clampDelta(
      proposed.lutMix,
      current.lutMix,
      config.maxLutMixDelta,
      0.0,
      1.0,
      'lutMix',
      clamped,
    );
    var lutId = proposed.lutId;
    if (lutId == null) {
      lutMix = 0.0;
    } else if (lutMix == 0.0 && current.lutId != lutId) {
      // A zero mix with a newly introduced LUT is equivalent to no LUT.
      lutId = null;
    }

    final transferred = GradeRecipe(
      recipeId: current.recipeId,
      shotId: target.shotId,
      exposureEv: exposureEv,
      temperatureKelvin: temperatureKelvin,
      tint: tint,
      contrast: contrast,
      saturation: saturation,
      highlights: highlights,
      shadows: shadows,
      colorBalance: ColorBalanceTriple(lift: lift, gamma: gamma, gain: gain),
      lutId: lutId,
      lutMix: lutMix,
    );

    final rawDelta = GradeRecipeDelta.between(
      current,
      current.lerpToward(
        reference,
        strength,
        shotId: target.shotId,
        recipeId: current.recipeId,
        transferReferenceLut: config.transferReferenceLut,
      ),
    );
    final warnings = _warnings(
      raw: rawDelta,
      current: current,
      transferred: transferred,
      reference: reference,
      skinProtectionApplied: skinProtectionApplied,
      clamped: clamped,
    );
    final confidence = _confidence(
      raw: rawDelta,
      current: current,
      intended: current.lerpToward(
        reference,
        strength,
        shotId: target.shotId,
        recipeId: current.recipeId,
        transferReferenceLut: config.transferReferenceLut,
      ),
      transferred: transferred,
      clampedCount: clamped.length,
      skinProtectionApplied: skinProtectionApplied,
    );

    return LookMatchTransfer(
      shotId: target.shotId,
      sourceRecipe: current,
      transferredRecipe: transferred,
      deltaVsCurrent: GradeRecipeDelta.between(current, transferred),
      deltaVsReference: GradeRecipeDelta.between(reference, transferred),
      warnings: warnings,
      confidenceScore: confidence,
      skinProtectionApplied: skinProtectionApplied,
      clampedDimensions: clamped,
    );
  }

  List<LookMatchWarning> _warnings({
    required GradeRecipeDelta raw,
    required GradeRecipe current,
    required GradeRecipe transferred,
    required GradeRecipe reference,
    required bool skinProtectionApplied,
    required List<String> clamped,
  }) {
    final items = <LookMatchWarning>[];
    if (raw.exposureEv.abs() >= config.extremeExposureEvThreshold) {
      items.add(
        LookMatchWarning(
          code: lookMatchExtremeExposureCode,
          messageEn:
              'Exposure transfer of ${raw.exposureEv.toStringAsFixed(3)} EV '
              'exceeds the extreme threshold of '
              '${config.extremeExposureEvThreshold} EV.',
          messageZh:
              '曝光迁移 ${raw.exposureEv.toStringAsFixed(3)} EV 超过极端阈值 '
              '${config.extremeExposureEvThreshold} EV。',
        ),
      );
    }
    if (raw.saturation.abs() >= config.extremeSaturationThreshold) {
      items.add(
        LookMatchWarning(
          code: lookMatchExtremeSaturationCode,
          messageEn:
              'Saturation transfer of ${raw.saturation.toStringAsFixed(3)} '
              'exceeds the extreme threshold of '
              '${config.extremeSaturationThreshold}.',
          messageZh:
              '饱和度迁移 ${raw.saturation.toStringAsFixed(3)} 超过极端阈值 '
              '${config.extremeSaturationThreshold}。',
        ),
      );
    }
    if (raw.contrast.abs() >= config.extremeContrastThreshold) {
      items.add(
        LookMatchWarning(
          code: lookMatchExtremeContrastCode,
          messageEn:
              'Contrast transfer of ${raw.contrast.toStringAsFixed(3)} '
              'exceeds the extreme threshold of '
              '${config.extremeContrastThreshold}.',
          messageZh:
              '对比度迁移 ${raw.contrast.toStringAsFixed(3)} 超过极端阈值 '
              '${config.extremeContrastThreshold}。',
        ),
      );
    }
    if (raw.temperatureKelvin.abs() >=
        config.extremeTemperatureKelvinThreshold) {
      items.add(
        LookMatchWarning(
          code: lookMatchExtremeTemperatureCode,
          messageEn:
              'Color-temperature transfer of '
              '${raw.temperatureKelvin.toStringAsFixed(1)} K exceeds the '
              'extreme threshold of '
              '${config.extremeTemperatureKelvinThreshold} K.',
          messageZh:
              '色温迁移 ${raw.temperatureKelvin.toStringAsFixed(1)} K 超过极端阈值 '
              '${config.extremeTemperatureKelvinThreshold} K。',
        ),
      );
    }
    if (raw.tint.abs() >= config.extremeTintThreshold) {
      items.add(
        LookMatchWarning(
          code: lookMatchExtremeTintCode,
          messageEn:
              'Tint transfer of ${raw.tint.toStringAsFixed(2)} exceeds the '
              'extreme threshold of ${config.extremeTintThreshold}.',
          messageZh:
              '色调迁移 ${raw.tint.toStringAsFixed(2)} 超过极端阈值 '
              '${config.extremeTintThreshold}。',
        ),
      );
    }
    if (transferred.lutId != current.lutId) {
      items.add(
        LookMatchWarning(
          code: lookMatchLutIdChangedCode,
          messageEn:
              'LUT identifier changed from ${current.lutId ?? '(none)'} '
              'to ${transferred.lutId ?? '(none)'} '
              '(reference ${reference.lutId ?? '(none)'}).',
          messageZh:
              'LUT 标识由 ${current.lutId ?? '（无）'} 变更为 '
              '${transferred.lutId ?? '（无）'}（参考 '
              '${reference.lutId ?? '（无）'}）。',
        ),
      );
    }
    if (skinProtectionApplied) {
      items.add(
        const LookMatchWarning._(
          code: lookMatchSkinProtectionLimitedCode,
          messageEn:
              'Skin-tone protection reduced the saturation and '
              'white-balance transfer to avoid green, cyan or over-red '
              'skin shifts.',
          messageZh: '肤色保护已衰减饱和度与白平衡迁移幅度，避免肤色发绿、发青或过红。',
        ),
      );
    }
    if (clamped.isNotEmpty) {
      final joined = clamped.join(', ');
      items.add(
        LookMatchWarning(
          code: lookMatchTransferClampedCode,
          messageEn: 'Transfer clamped to the per-shot maximum in: $joined.',
          messageZh: '以下维度已按单次迁移上限钳制：$joined。',
        ),
      );
    }
    return items;
  }

  double _confidence({
    required GradeRecipeDelta raw,
    required GradeRecipe current,
    required GradeRecipe intended,
    required GradeRecipe transferred,
    required int clampedCount,
    required bool skinProtectionApplied,
  }) {
    var score = 1.0;
    score -= 0.08 * clampedCount;
    if (skinProtectionApplied) {
      score -= 0.08;
    }
    if (raw.exposureEv.abs() >= config.extremeExposureEvThreshold) {
      score -= 0.15;
    }
    if (raw.saturation.abs() >= config.extremeSaturationThreshold) {
      score -= 0.12;
    }
    if (raw.contrast.abs() >= config.extremeContrastThreshold) {
      score -= 0.10;
    }
    if (raw.temperatureKelvin.abs() >=
        config.extremeTemperatureKelvinThreshold) {
      score -= 0.12;
    }
    if (raw.tint.abs() >= config.extremeTintThreshold) {
      score -= 0.08;
    }
    if (transferred.lutId != current.lutId) {
      score -= 0.04;
    }
    final intendedDistance = _paramDistance(current, intended);
    if (intendedDistance > 0.0) {
      final residual = _paramDistance(transferred, intended);
      final ratio = (residual / intendedDistance).clamp(0.0, 1.0);
      score *= 0.55 + 0.45 * (1.0 - ratio);
    }
    return canonicalizeFinite(
      score.clamp(0.0, 1.0).toDouble(),
      'confidenceScore',
      code: lookMatchInvalid,
    );
  }
}

double _clampDelta(
  double proposed,
  double current,
  double maxDelta,
  double absMin,
  double absMax,
  String name,
  List<String> clamped,
) {
  var next = proposed == 0.0 ? 0.0 : proposed;
  final lo = current - maxDelta;
  final hi = current + maxDelta;
  var didClamp = false;
  if (next < lo || next > hi) {
    next = next.clamp(lo, hi).toDouble();
    didClamp = true;
  }
  if (next < absMin || next > absMax) {
    next = next.clamp(absMin, absMax).toDouble();
    didClamp = true;
  }
  if (didClamp) {
    clamped.add(name);
  }
  return next == 0.0 ? 0.0 : next;
}

BalanceRgb _clampRgb(
  BalanceRgb proposed,
  BalanceRgb current,
  double maxDelta,
  double absMin,
  double absMax,
  String prefix,
  List<String> clamped,
) {
  return BalanceRgb(
    r: _clampDelta(
      proposed.r,
      current.r,
      maxDelta,
      absMin,
      absMax,
      '$prefix.r',
      clamped,
    ),
    g: _clampDelta(
      proposed.g,
      current.g,
      maxDelta,
      absMin,
      absMax,
      '$prefix.g',
      clamped,
    ),
    b: _clampDelta(
      proposed.b,
      current.b,
      maxDelta,
      absMin,
      absMax,
      '$prefix.b',
      clamped,
    ),
    path: prefix,
    code: lookMatchInvalid,
  );
}

/// Scale-free distance between two recipes used by the confidence
/// residual term. Units are chosen so a 1 EV, 400 K, 0.5 saturation
/// or unit contrast step contributes on the order of 1.
double _paramDistance(GradeRecipe a, GradeRecipe b) {
  final dEv = a.exposureEv - b.exposureEv;
  final dTemp = (a.temperatureKelvin - b.temperatureKelvin) / 400.0;
  final dTint = (a.tint - b.tint) / 15.0;
  final dContrast = a.contrast - b.contrast;
  final dSat = a.saturation - b.saturation;
  final dHi = a.highlights - b.highlights;
  final dSh = a.shadows - b.shadows;
  final dLiftR = a.colorBalance.lift.r - b.colorBalance.lift.r;
  final dLiftG = a.colorBalance.lift.g - b.colorBalance.lift.g;
  final dLiftB = a.colorBalance.lift.b - b.colorBalance.lift.b;
  final dGammaR = a.colorBalance.gamma.r - b.colorBalance.gamma.r;
  final dGammaG = a.colorBalance.gamma.g - b.colorBalance.gamma.g;
  final dGammaB = a.colorBalance.gamma.b - b.colorBalance.gamma.b;
  final dGainR = a.colorBalance.gain.r - b.colorBalance.gain.r;
  final dGainG = a.colorBalance.gain.g - b.colorBalance.gain.g;
  final dGainB = a.colorBalance.gain.b - b.colorBalance.gain.b;
  final dMix = a.lutMix - b.lutMix;
  final dLut = a.lutId == b.lutId ? 0.0 : 1.0;
  final value = math.sqrt(
    dEv * dEv +
        dTemp * dTemp +
        dTint * dTint +
        dContrast * dContrast +
        dSat * dSat +
        dHi * dHi +
        dSh * dSh +
        dLiftR * dLiftR +
        dLiftG * dLiftG +
        dLiftB * dLiftB +
        dGammaR * dGammaR +
        dGammaG * dGammaG +
        dGammaB * dGammaB +
        dGainR * dGainR +
        dGainG * dGainG +
        dGainB * dGainB +
        dMix * dMix +
        dLut * dLut,
  );
  if (!value.isFinite) {
    throwInvalid(lookMatchInvalid, 'paramDistance');
  }
  return value == 0.0 ? 0.0 : value;
}
