import '../batch_match/shot_exposure_white_balance_stats.dart';
import 'grade_recipe.dart';
import 'look_match_codes.dart';
import 'look_match_validate.dart';

/// Lightweight observed shot statistics used for look-match warnings
/// and skin-tone protection. This is a read-only companion to
/// Increment 17.02 [ShotExposureWhiteBalanceStats] and does not
/// modify that module. Web-safe: no `dart:io`.
final class LookMatchShotStats {
  factory LookMatchShotStats({
    required String shotId,
    double meanR = 0.18,
    double meanG = 0.18,
    double meanB = 0.18,
    double exposureEv = 0.0,
    double temperatureKelvin = identityTemperatureKelvin,
    double tint = 0.0,
    double skinTonePixelRatio = 0.0,
  }) {
    final id = requireNonEmptyString(shotId, 'shotId', code: lookMatchInvalid);
    final cMeanR = canonicalizeFinite(meanR, 'meanR', code: lookMatchInvalid);
    final cMeanG = canonicalizeFinite(meanG, 'meanG', code: lookMatchInvalid);
    final cMeanB = canonicalizeFinite(meanB, 'meanB', code: lookMatchInvalid);
    final ev = canonicalizeFinite(
      exposureEv,
      'exposureEv',
      code: lookMatchInvalid,
    );
    // Observed exposure may exceed the recipe compensation rail; keep
    // a conservative ±20 EV window so 17.02 stats can be adapted
    // without clamping away the measurement.
    requireRange(
      ev,
      'exposureEv',
      code: lookMatchInvalid,
      min: -20.0,
      max: 20.0,
    );
    final cct = canonicalizeFinite(
      temperatureKelvin,
      'temperatureKelvin',
      code: lookMatchInvalid,
    );
    requireRange(
      cct,
      'temperatureKelvin',
      code: lookMatchInvalid,
      min: gradeMinTemperatureKelvin,
      max: gradeMaxTemperatureKelvin,
    );
    final cTint = canonicalizeFinite(tint, 'tint', code: lookMatchInvalid);
    requireRange(
      cTint,
      'tint',
      code: lookMatchInvalid,
      min: gradeMinTint,
      max: gradeMaxTint,
    );
    final skin = canonicalizeFinite(
      skinTonePixelRatio,
      'skinTonePixelRatio',
      code: lookMatchInvalid,
    );
    requireUnitRange(skin, 'skinTonePixelRatio', code: lookMatchInvalid);
    return LookMatchShotStats._(
      shotId: id,
      meanR: cMeanR,
      meanG: cMeanG,
      meanB: cMeanB,
      exposureEv: ev,
      temperatureKelvin: cct,
      tint: cTint,
      skinTonePixelRatio: skin,
    );
  }

  /// Adapt Increment 17.02 statistics without modifying that type.
  factory LookMatchShotStats.fromExposureWhiteBalanceStats(
    ShotExposureWhiteBalanceStats stats,
  ) {
    return LookMatchShotStats(
      shotId: stats.shotId,
      meanR: stats.meanR,
      meanG: stats.meanG,
      meanB: stats.meanB,
      exposureEv: stats.exposureEv,
      temperatureKelvin: stats.temperatureKelvin,
      tint: stats.tint,
      skinTonePixelRatio: stats.skinTonePixelRatio,
    );
  }

  const LookMatchShotStats._({
    required this.shotId,
    required this.meanR,
    required this.meanG,
    required this.meanB,
    required this.exposureEv,
    required this.temperatureKelvin,
    required this.tint,
    required this.skinTonePixelRatio,
  });

  final String shotId;
  final double meanR;
  final double meanG;
  final double meanB;
  final double exposureEv;
  final double temperatureKelvin;
  final double tint;
  final double skinTonePixelRatio;

  Map<String, dynamic> toJson() => {
    'exposureEv': exposureEv,
    'meanB': meanB,
    'meanG': meanG,
    'meanR': meanR,
    'shotId': shotId,
    'skinTonePixelRatio': skinTonePixelRatio,
    'temperatureKelvin': temperatureKelvin,
    'tint': tint,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory LookMatchShotStats.fromJson(Map<String, dynamic> json) {
    return LookMatchShotStats(
      shotId: requireNonEmptyString(
        json['shotId'],
        'shotId',
        code: lookMatchInvalid,
      ),
      meanR: requireFinite(json['meanR'], 'meanR', code: lookMatchInvalid),
      meanG: requireFinite(json['meanG'], 'meanG', code: lookMatchInvalid),
      meanB: requireFinite(json['meanB'], 'meanB', code: lookMatchInvalid),
      exposureEv: requireFinite(
        json['exposureEv'],
        'exposureEv',
        code: lookMatchInvalid,
      ),
      temperatureKelvin: requireFinite(
        json['temperatureKelvin'],
        'temperatureKelvin',
        code: lookMatchInvalid,
      ),
      tint: requireFinite(json['tint'], 'tint', code: lookMatchInvalid),
      skinTonePixelRatio: requireFinite(
        json['skinTonePixelRatio'],
        'skinTonePixelRatio',
        code: lookMatchInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LookMatchShotStats &&
      other.shotId == shotId &&
      other.meanR == meanR &&
      other.meanG == meanG &&
      other.meanB == meanB &&
      other.exposureEv == exposureEv &&
      other.temperatureKelvin == temperatureKelvin &&
      other.tint == tint &&
      other.skinTonePixelRatio == skinTonePixelRatio;

  @override
  int get hashCode => Object.hash(
    shotId,
    meanR,
    meanG,
    meanB,
    exposureEv,
    temperatureKelvin,
    tint,
    skinTonePixelRatio,
  );
}

/// One target shot for [LookMatchPlanner]: identifier, optional
/// current recipe and optional observed statistics. Web-safe: no
/// `dart:io`.
final class LookMatchTargetShot {
  factory LookMatchTargetShot({
    required String shotId,
    GradeRecipe? currentRecipe,
    LookMatchShotStats? stats,
  }) {
    final id = requireNonEmptyString(shotId, 'shotId', code: lookMatchInvalid);
    if (currentRecipe != null && currentRecipe.shotId != id) {
      throwInvalid(lookMatchInvalid, 'currentRecipe.shotId');
    }
    if (stats != null && stats.shotId != id) {
      throwInvalid(lookMatchInvalid, 'stats.shotId');
    }
    return LookMatchTargetShot._(
      shotId: id,
      currentRecipe: currentRecipe,
      stats: stats,
    );
  }

  const LookMatchTargetShot._({
    required this.shotId,
    required this.currentRecipe,
    required this.stats,
  });

  final String shotId;
  final GradeRecipe? currentRecipe;
  final LookMatchShotStats? stats;

  /// Current recipe, or a neutral identity for [shotId] when absent.
  GradeRecipe get resolvedRecipe =>
      currentRecipe ?? GradeRecipe.identity(shotId: shotId);

  Map<String, dynamic> toJson() => {
    'currentRecipe': currentRecipe?.toJson(),
    'shotId': shotId,
    'stats': stats?.toJson(),
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory LookMatchTargetShot.fromJson(Map<String, dynamic> json) {
    return LookMatchTargetShot(
      shotId: requireNonEmptyString(
        json['shotId'],
        'shotId',
        code: lookMatchInvalid,
      ),
      currentRecipe: json['currentRecipe'] == null
          ? null
          : GradeRecipe.fromJson(
              requireObject(
                json['currentRecipe'],
                'currentRecipe',
                code: lookMatchInvalid,
              ),
            ),
      stats: json['stats'] == null
          ? null
          : LookMatchShotStats.fromJson(
              requireObject(json['stats'], 'stats', code: lookMatchInvalid),
            ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LookMatchTargetShot &&
      other.shotId == shotId &&
      other.currentRecipe == currentRecipe &&
      other.stats == stats;

  @override
  int get hashCode => Object.hash(shotId, currentRecipe, stats);
}
