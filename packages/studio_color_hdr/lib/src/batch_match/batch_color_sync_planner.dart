import 'dart:math' as math;

import 'batch_color_sync_report.dart';
import 'batch_match_codes.dart';
import 'batch_match_validate.dart';
import 'shot_exposure_white_balance_stats.dart';

/// Planner configuration: per-shot correction clamps, skin-tone
/// protection and extreme-shot warning thresholds. All values are
/// finite and strictly validated. Web-safe: no `dart:io`.
final class BatchColorSyncConfig {
  factory BatchColorSyncConfig({
    double maxExposureEvDelta = defaultMaxExposureEvDelta,
    double maxTemperatureKelvinDelta = defaultMaxTemperatureKelvinDelta,
    double maxTintDelta = defaultMaxTintDelta,
    double minContrastGain = defaultMinContrastGain,
    double maxContrastGain = defaultMaxContrastGain,
    bool skinProtectionEnabled = defaultSkinProtectionEnabled,
    double skinToneHighRatioThreshold = defaultSkinToneHighRatioThreshold,
    double skinProtectionStrength = defaultSkinProtectionStrength,
    double skinProtectionTemperatureKelvinTrigger =
        defaultSkinProtectionTemperatureKelvinTrigger,
    double skinProtectionTintTrigger = defaultSkinProtectionTintTrigger,
    double extremeExposureEvThreshold = defaultExtremeExposureEvThreshold,
    double extremeTemperatureKelvinThreshold =
        defaultExtremeTemperatureKelvinThreshold,
    double extremeTintThreshold = defaultExtremeTintThreshold,
    double lowDynamicRangeThreshold = defaultLowDynamicRangeThreshold,
    double clippingShadowThreshold = defaultClippingShadowThreshold,
    double clippingHighlightThreshold = defaultClippingHighlightThreshold,
  }) {
    final maxEv = _requirePositive(maxExposureEvDelta, 'maxExposureEvDelta');
    final maxTemp = _requirePositive(
      maxTemperatureKelvinDelta,
      'maxTemperatureKelvinDelta',
    );
    final maxTint = _requirePositive(maxTintDelta, 'maxTintDelta');
    final minGain = _requirePositive(minContrastGain, 'minContrastGain');
    final maxGain = _requirePositive(maxContrastGain, 'maxContrastGain');
    if (minGain > maxGain) {
      throwInvalid(batchColorSyncInvalid, 'contrastGainRange');
    }
    final skinThreshold = canonicalizeFinite(
      skinToneHighRatioThreshold,
      'skinToneHighRatioThreshold',
      code: batchColorSyncInvalid,
    );
    requireUnitRange(
      skinThreshold,
      'skinToneHighRatioThreshold',
      code: batchColorSyncInvalid,
    );
    final skinStrength = canonicalizeFinite(
      skinProtectionStrength,
      'skinProtectionStrength',
      code: batchColorSyncInvalid,
    );
    requireUnitRange(
      skinStrength,
      'skinProtectionStrength',
      code: batchColorSyncInvalid,
    );
    final skinTempTrigger = _requirePositive(
      skinProtectionTemperatureKelvinTrigger,
      'skinProtectionTemperatureKelvinTrigger',
    );
    final skinTintTrigger = _requirePositive(
      skinProtectionTintTrigger,
      'skinProtectionTintTrigger',
    );
    final extremeEv = _requirePositive(
      extremeExposureEvThreshold,
      'extremeExposureEvThreshold',
    );
    final extremeTemp = _requirePositive(
      extremeTemperatureKelvinThreshold,
      'extremeTemperatureKelvinThreshold',
    );
    final extremeTint = _requirePositive(
      extremeTintThreshold,
      'extremeTintThreshold',
    );
    final lowDr = canonicalizeFinite(
      lowDynamicRangeThreshold,
      'lowDynamicRangeThreshold',
      code: batchColorSyncInvalid,
    );
    if (lowDr <= 0.0 || lowDr > 1.0) {
      throwInvalid(batchColorSyncInvalid, 'lowDynamicRangeThreshold');
    }
    final clipShadow = canonicalizeFinite(
      clippingShadowThreshold,
      'clippingShadowThreshold',
      code: batchColorSyncInvalid,
    );
    final clipHighlight = canonicalizeFinite(
      clippingHighlightThreshold,
      'clippingHighlightThreshold',
      code: batchColorSyncInvalid,
    );
    requireUnitRange(
      clipShadow,
      'clippingShadowThreshold',
      code: batchColorSyncInvalid,
    );
    requireUnitRange(
      clipHighlight,
      'clippingHighlightThreshold',
      code: batchColorSyncInvalid,
    );
    if (!(clipShadow < clipHighlight)) {
      throwInvalid(batchColorSyncInvalid, 'clippingRange');
    }
    return BatchColorSyncConfig._(
      maxExposureEvDelta: maxEv,
      maxTemperatureKelvinDelta: maxTemp,
      maxTintDelta: maxTint,
      minContrastGain: minGain,
      maxContrastGain: maxGain,
      skinProtectionEnabled: skinProtectionEnabled,
      skinToneHighRatioThreshold: skinThreshold,
      skinProtectionStrength: skinStrength,
      skinProtectionTemperatureKelvinTrigger: skinTempTrigger,
      skinProtectionTintTrigger: skinTintTrigger,
      extremeExposureEvThreshold: extremeEv,
      extremeTemperatureKelvinThreshold: extremeTemp,
      extremeTintThreshold: extremeTint,
      lowDynamicRangeThreshold: lowDr,
      clippingShadowThreshold: clipShadow,
      clippingHighlightThreshold: clipHighlight,
    );
  }

  const BatchColorSyncConfig._({
    required this.maxExposureEvDelta,
    required this.maxTemperatureKelvinDelta,
    required this.maxTintDelta,
    required this.minContrastGain,
    required this.maxContrastGain,
    required this.skinProtectionEnabled,
    required this.skinToneHighRatioThreshold,
    required this.skinProtectionStrength,
    required this.skinProtectionTemperatureKelvinTrigger,
    required this.skinProtectionTintTrigger,
    required this.extremeExposureEvThreshold,
    required this.extremeTemperatureKelvinThreshold,
    required this.extremeTintThreshold,
    required this.lowDynamicRangeThreshold,
    required this.clippingShadowThreshold,
    required this.clippingHighlightThreshold,
  });

  /// Built-in defaults used when the planner is constructed without
  /// an explicit config.
  static final defaults = BatchColorSyncConfig();

  final double maxExposureEvDelta;
  final double maxTemperatureKelvinDelta;
  final double maxTintDelta;
  final double minContrastGain;
  final double maxContrastGain;
  final bool skinProtectionEnabled;
  final double skinToneHighRatioThreshold;
  final double skinProtectionStrength;
  final double skinProtectionTemperatureKelvinTrigger;
  final double skinProtectionTintTrigger;
  final double extremeExposureEvThreshold;
  final double extremeTemperatureKelvinThreshold;
  final double extremeTintThreshold;
  final double lowDynamicRangeThreshold;
  final double clippingShadowThreshold;
  final double clippingHighlightThreshold;

  Map<String, dynamic> toJson() => {
    'clippingHighlightThreshold': clippingHighlightThreshold,
    'clippingShadowThreshold': clippingShadowThreshold,
    'extremeExposureEvThreshold': extremeExposureEvThreshold,
    'extremeTemperatureKelvinThreshold': extremeTemperatureKelvinThreshold,
    'extremeTintThreshold': extremeTintThreshold,
    'lowDynamicRangeThreshold': lowDynamicRangeThreshold,
    'maxContrastGain': maxContrastGain,
    'maxExposureEvDelta': maxExposureEvDelta,
    'maxTemperatureKelvinDelta': maxTemperatureKelvinDelta,
    'maxTintDelta': maxTintDelta,
    'minContrastGain': minContrastGain,
    'skinProtectionEnabled': skinProtectionEnabled,
    'skinProtectionStrength': skinProtectionStrength,
    'skinProtectionTemperatureKelvinTrigger':
        skinProtectionTemperatureKelvinTrigger,
    'skinProtectionTintTrigger': skinProtectionTintTrigger,
    'skinToneHighRatioThreshold': skinToneHighRatioThreshold,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory BatchColorSyncConfig.fromJson(Map<String, dynamic> json) {
    return BatchColorSyncConfig(
      maxExposureEvDelta: requireFinite(
        json['maxExposureEvDelta'],
        'maxExposureEvDelta',
        code: batchColorSyncInvalid,
      ),
      maxTemperatureKelvinDelta: requireFinite(
        json['maxTemperatureKelvinDelta'],
        'maxTemperatureKelvinDelta',
        code: batchColorSyncInvalid,
      ),
      maxTintDelta: requireFinite(
        json['maxTintDelta'],
        'maxTintDelta',
        code: batchColorSyncInvalid,
      ),
      minContrastGain: requireFinite(
        json['minContrastGain'],
        'minContrastGain',
        code: batchColorSyncInvalid,
      ),
      maxContrastGain: requireFinite(
        json['maxContrastGain'],
        'maxContrastGain',
        code: batchColorSyncInvalid,
      ),
      skinProtectionEnabled: requireBool(
        json['skinProtectionEnabled'],
        'skinProtectionEnabled',
        code: batchColorSyncInvalid,
      ),
      skinToneHighRatioThreshold: requireFinite(
        json['skinToneHighRatioThreshold'],
        'skinToneHighRatioThreshold',
        code: batchColorSyncInvalid,
      ),
      skinProtectionStrength: requireFinite(
        json['skinProtectionStrength'],
        'skinProtectionStrength',
        code: batchColorSyncInvalid,
      ),
      skinProtectionTemperatureKelvinTrigger: requireFinite(
        json['skinProtectionTemperatureKelvinTrigger'],
        'skinProtectionTemperatureKelvinTrigger',
        code: batchColorSyncInvalid,
      ),
      skinProtectionTintTrigger: requireFinite(
        json['skinProtectionTintTrigger'],
        'skinProtectionTintTrigger',
        code: batchColorSyncInvalid,
      ),
      extremeExposureEvThreshold: requireFinite(
        json['extremeExposureEvThreshold'],
        'extremeExposureEvThreshold',
        code: batchColorSyncInvalid,
      ),
      extremeTemperatureKelvinThreshold: requireFinite(
        json['extremeTemperatureKelvinThreshold'],
        'extremeTemperatureKelvinThreshold',
        code: batchColorSyncInvalid,
      ),
      extremeTintThreshold: requireFinite(
        json['extremeTintThreshold'],
        'extremeTintThreshold',
        code: batchColorSyncInvalid,
      ),
      lowDynamicRangeThreshold: requireFinite(
        json['lowDynamicRangeThreshold'],
        'lowDynamicRangeThreshold',
        code: batchColorSyncInvalid,
      ),
      clippingShadowThreshold: requireFinite(
        json['clippingShadowThreshold'],
        'clippingShadowThreshold',
        code: batchColorSyncInvalid,
      ),
      clippingHighlightThreshold: requireFinite(
        json['clippingHighlightThreshold'],
        'clippingHighlightThreshold',
        code: batchColorSyncInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BatchColorSyncConfig &&
      other.maxExposureEvDelta == maxExposureEvDelta &&
      other.maxTemperatureKelvinDelta == maxTemperatureKelvinDelta &&
      other.maxTintDelta == maxTintDelta &&
      other.minContrastGain == minContrastGain &&
      other.maxContrastGain == maxContrastGain &&
      other.skinProtectionEnabled == skinProtectionEnabled &&
      other.skinToneHighRatioThreshold == skinToneHighRatioThreshold &&
      other.skinProtectionStrength == skinProtectionStrength &&
      other.skinProtectionTemperatureKelvinTrigger ==
          skinProtectionTemperatureKelvinTrigger &&
      other.skinProtectionTintTrigger == skinProtectionTintTrigger &&
      other.extremeExposureEvThreshold == extremeExposureEvThreshold &&
      other.extremeTemperatureKelvinThreshold ==
          extremeTemperatureKelvinThreshold &&
      other.extremeTintThreshold == extremeTintThreshold &&
      other.lowDynamicRangeThreshold == lowDynamicRangeThreshold &&
      other.clippingShadowThreshold == clippingShadowThreshold &&
      other.clippingHighlightThreshold == clippingHighlightThreshold;

  @override
  int get hashCode => Object.hash(
    maxExposureEvDelta,
    maxTemperatureKelvinDelta,
    maxTintDelta,
    minContrastGain,
    maxContrastGain,
    skinProtectionEnabled,
    skinToneHighRatioThreshold,
    skinProtectionStrength,
    skinProtectionTemperatureKelvinTrigger,
    skinProtectionTintTrigger,
    extremeExposureEvThreshold,
    extremeTemperatureKelvinThreshold,
    extremeTintThreshold,
    lowDynamicRangeThreshold,
    clippingShadowThreshold,
    clippingHighlightThreshold,
  );
}

double _requirePositive(double value, String path) {
  final parsed = canonicalizeFinite(value, path, code: batchColorSyncInvalid);
  if (parsed <= 0.0) {
    throwInvalid(batchColorSyncInvalid, path);
  }
  return parsed;
}

/// Structured bilingual warning attached to a per-shot correction.
final class BatchColorSyncWarning {
  factory BatchColorSyncWarning({
    required String code,
    required String messageEn,
    required String messageZh,
  }) {
    return BatchColorSyncWarning._(
      code: requireNonEmptyString(code, 'code', code: batchColorSyncInvalid),
      messageEn: messageEn,
      messageZh: messageZh,
    );
  }

  const BatchColorSyncWarning._({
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

  factory BatchColorSyncWarning.fromJson(Map<String, dynamic> json) {
    return BatchColorSyncWarning(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: batchColorSyncInvalid,
      ),
      messageEn: _requireString(json['messageEn'], 'messageEn'),
      messageZh: _requireString(json['messageZh'], 'messageZh'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BatchColorSyncWarning &&
      other.code == code &&
      other.messageEn == messageEn &&
      other.messageZh == messageZh;

  @override
  int get hashCode => Object.hash(code, messageEn, messageZh);
}

String _requireString(Object? value, String path) {
  if (value is! String) {
    throwInvalid(batchColorSyncInvalid, path);
  }
  return value;
}

/// Planned per-shot exposure, white-balance and contrast correction
/// that moves a target shot toward the hero shot.
final class ShotColorSyncCorrection {
  factory ShotColorSyncCorrection({
    required String shotId,
    required double temperatureDeltaKelvin,
    required double tintDelta,
    required double exposureDeltaEv,
    required double contrastGain,
    required bool skinProtectionApplied,
    String skinProtectionNote = '',
    required List<String> clampedDimensions,
    required double confidenceScore,
    required List<BatchColorSyncWarning> warnings,
    required double colorDeltaBefore,
    required double colorDeltaAfter,
  }) {
    final id = requireNonEmptyString(
      shotId,
      'shotId',
      code: batchColorSyncInvalid,
    );
    final dTemp = canonicalizeFinite(
      temperatureDeltaKelvin,
      'temperatureDeltaKelvin',
      code: batchColorSyncInvalid,
    );
    final dTint = canonicalizeFinite(
      tintDelta,
      'tintDelta',
      code: batchColorSyncInvalid,
    );
    final dEv = canonicalizeFinite(
      exposureDeltaEv,
      'exposureDeltaEv',
      code: batchColorSyncInvalid,
    );
    final gain = canonicalizeFinite(
      contrastGain,
      'contrastGain',
      code: batchColorSyncInvalid,
    );
    if (gain <= 0.0) {
      throwInvalid(batchColorSyncInvalid, 'contrastGain');
    }
    final confidence = canonicalizeFinite(
      confidenceScore,
      'confidenceScore',
      code: batchColorSyncInvalid,
    );
    requireUnitRange(
      confidence,
      'confidenceScore',
      code: batchColorSyncInvalid,
    );
    final before = canonicalizeFinite(
      colorDeltaBefore,
      'colorDeltaBefore',
      code: batchColorSyncInvalid,
    );
    requireNonNegative(before, 'colorDeltaBefore', code: batchColorSyncInvalid);
    final after = canonicalizeFinite(
      colorDeltaAfter,
      'colorDeltaAfter',
      code: batchColorSyncInvalid,
    );
    requireNonNegative(after, 'colorDeltaAfter', code: batchColorSyncInvalid);

    final dimensions = [...clampedDimensions]..sort();
    for (final name in dimensions) {
      if (name.isEmpty) {
        throwInvalid(batchColorSyncInvalid, 'clampedDimensions');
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
        return a.messageEn.compareTo(b.messageEn);
      });

    return ShotColorSyncCorrection._(
      shotId: id,
      temperatureDeltaKelvin: dTemp,
      tintDelta: dTint,
      exposureDeltaEv: dEv,
      contrastGain: gain,
      skinProtectionApplied: skinProtectionApplied,
      skinProtectionNote: skinProtectionNote,
      clampedDimensions: List<String>.unmodifiable(unique),
      confidenceScore: confidence,
      warnings: List<BatchColorSyncWarning>.unmodifiable(sortedWarnings),
      colorDeltaBefore: before,
      colorDeltaAfter: after,
    );
  }

  const ShotColorSyncCorrection._({
    required this.shotId,
    required this.temperatureDeltaKelvin,
    required this.tintDelta,
    required this.exposureDeltaEv,
    required this.contrastGain,
    required this.skinProtectionApplied,
    required this.skinProtectionNote,
    required this.clampedDimensions,
    required this.confidenceScore,
    required this.warnings,
    required this.colorDeltaBefore,
    required this.colorDeltaAfter,
  });

  final String shotId;
  final double temperatureDeltaKelvin;
  final double tintDelta;
  final double exposureDeltaEv;
  final double contrastGain;
  final bool skinProtectionApplied;
  final String skinProtectionNote;
  final List<String> clampedDimensions;
  final double confidenceScore;
  final List<BatchColorSyncWarning> warnings;
  final double colorDeltaBefore;
  final double colorDeltaAfter;

  /// Alias of [colorDeltaBefore] (composite ΔE-like metric).
  double get deltaEBefore => colorDeltaBefore;

  /// Alias of [colorDeltaAfter] (composite ΔE-like metric).
  double get deltaEAfter => colorDeltaAfter;

  /// `(before - after) / before`, or `1` when the shots already match.
  double get convergenceRatio {
    if (colorDeltaBefore <= 0.0) {
      return 1.0;
    }
    final ratio = (colorDeltaBefore - colorDeltaAfter) / colorDeltaBefore;
    return canonicalizeFinite(
      ratio.clamp(0.0, 1.0).toDouble(),
      'convergenceRatio',
      code: batchColorSyncInvalid,
    );
  }

  bool get wasClamped => clampedDimensions.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'clampedDimensions': List<String>.from(clampedDimensions),
    'colorDeltaAfter': colorDeltaAfter,
    'colorDeltaBefore': colorDeltaBefore,
    'confidenceScore': confidenceScore,
    'contrastGain': contrastGain,
    'convergenceRatio': convergenceRatio,
    'deltaEAfter': deltaEAfter,
    'deltaEBefore': deltaEBefore,
    'exposureDeltaEv': exposureDeltaEv,
    'shotId': shotId,
    'skinProtectionApplied': skinProtectionApplied,
    'skinProtectionNote': skinProtectionNote,
    'temperatureDeltaKelvin': temperatureDeltaKelvin,
    'tintDelta': tintDelta,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory ShotColorSyncCorrection.fromJson(Map<String, dynamic> json) {
    final warningsRaw = json['warnings'];
    if (warningsRaw is! List) {
      throwInvalid(batchColorSyncInvalid, 'warnings');
    }
    final colorBefore = json.containsKey('colorDeltaBefore')
        ? requireFinite(
            json['colorDeltaBefore'],
            'colorDeltaBefore',
            code: batchColorSyncInvalid,
          )
        : requireFinite(
            json['deltaEBefore'],
            'deltaEBefore',
            code: batchColorSyncInvalid,
          );
    final colorAfter = json.containsKey('colorDeltaAfter')
        ? requireFinite(
            json['colorDeltaAfter'],
            'colorDeltaAfter',
            code: batchColorSyncInvalid,
          )
        : requireFinite(
            json['deltaEAfter'],
            'deltaEAfter',
            code: batchColorSyncInvalid,
          );
    return ShotColorSyncCorrection(
      shotId: requireNonEmptyString(
        json['shotId'],
        'shotId',
        code: batchColorSyncInvalid,
      ),
      temperatureDeltaKelvin: requireFinite(
        json['temperatureDeltaKelvin'],
        'temperatureDeltaKelvin',
        code: batchColorSyncInvalid,
      ),
      tintDelta: requireFinite(
        json['tintDelta'],
        'tintDelta',
        code: batchColorSyncInvalid,
      ),
      exposureDeltaEv: requireFinite(
        json['exposureDeltaEv'],
        'exposureDeltaEv',
        code: batchColorSyncInvalid,
      ),
      contrastGain: requireFinite(
        json['contrastGain'],
        'contrastGain',
        code: batchColorSyncInvalid,
      ),
      skinProtectionApplied: requireBool(
        json['skinProtectionApplied'],
        'skinProtectionApplied',
        code: batchColorSyncInvalid,
      ),
      skinProtectionNote: json['skinProtectionNote'] is String
          ? json['skinProtectionNote'] as String
          : json.containsKey('skinProtectionNote')
          ? throwInvalid(batchColorSyncInvalid, 'skinProtectionNote')
          : '',
      clampedDimensions: requireStringList(
        json['clampedDimensions'],
        'clampedDimensions',
        code: batchColorSyncInvalid,
      ),
      confidenceScore: requireFinite(
        json['confidenceScore'],
        'confidenceScore',
        code: batchColorSyncInvalid,
      ),
      warnings: [
        for (var i = 0; i < warningsRaw.length; i++)
          BatchColorSyncWarning.fromJson(
            requireObject(
              warningsRaw[i],
              'warnings[$i]',
              code: batchColorSyncInvalid,
            ),
          ),
      ],
      colorDeltaBefore: colorBefore,
      colorDeltaAfter: colorAfter,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShotColorSyncCorrection &&
      other.shotId == shotId &&
      other.temperatureDeltaKelvin == temperatureDeltaKelvin &&
      other.tintDelta == tintDelta &&
      other.exposureDeltaEv == exposureDeltaEv &&
      other.contrastGain == contrastGain &&
      other.skinProtectionApplied == skinProtectionApplied &&
      other.skinProtectionNote == skinProtectionNote &&
      listEquals(other.clampedDimensions, clampedDimensions) &&
      other.confidenceScore == confidenceScore &&
      listEquals(other.warnings, warnings) &&
      other.colorDeltaBefore == colorDeltaBefore &&
      other.colorDeltaAfter == colorDeltaAfter;

  @override
  int get hashCode => Object.hash(
    shotId,
    temperatureDeltaKelvin,
    tintDelta,
    exposureDeltaEv,
    contrastGain,
    skinProtectionApplied,
    skinProtectionNote,
    Object.hashAll(clampedDimensions),
    confidenceScore,
    Object.hashAll(warnings),
    colorDeltaBefore,
    colorDeltaAfter,
  );
}

/// Deterministic batch color-sync planner: one hero shot, N targets.
///
/// The same inputs always produce the same [BatchColorSyncReport],
/// including lexicographic `shotId` ordering so a shuffled target
/// list is byte-identical in canonical JSON. Web-safe: no `dart:io`.
final class BatchColorSyncPlanner {
  BatchColorSyncPlanner({BatchColorSyncConfig? config})
    : config = config ?? BatchColorSyncConfig.defaults;

  final BatchColorSyncConfig config;

  /// Plan a correction for every target shot. Duplicate `shotId`
  /// values in [targetShots] are rejected. A target may reuse the
  /// hero `shotId` (identity / self-match is then computed from the
  /// provided statistics). An empty target list yields an empty
  /// report.
  BatchColorSyncReport plan({
    required ShotExposureWhiteBalanceStats heroShot,
    required List<ShotExposureWhiteBalanceStats> targetShots,
  }) {
    final seen = <String>{};
    for (final shot in targetShots) {
      if (!seen.add(shot.shotId)) {
        throwInvalid(batchColorSyncInvalid, 'targetShots.shotId');
      }
    }
    final corrections = [
      for (final shot in targetShots) _correct(heroShot, shot),
    ]..sort((a, b) => a.shotId.compareTo(b.shotId));
    return BatchColorSyncReport(
      heroShotId: heroShot.shotId,
      config: config,
      corrections: corrections,
    );
  }

  ShotColorSyncCorrection _correct(
    ShotExposureWhiteBalanceStats hero,
    ShotExposureWhiteBalanceStats target,
  ) {
    final rawTemp = hero.temperatureKelvin - target.temperatureKelvin;
    final rawTint = hero.tint - target.tint;
    final rawEv = hero.exposureEv - target.exposureEv;
    final rawGain = _contrastGain(hero.tonalRange, target.tonalRange);

    var temperatureDelta = rawTemp;
    var tintDelta = rawTint;
    var skinProtectionApplied = false;
    var skinProtectionNote = '';

    if (config.skinProtectionEnabled) {
      final skinRatio = math.max(
        hero.skinTonePixelRatio,
        target.skinTonePixelRatio,
      );
      final significantSkin = skinRatio >= config.skinToneHighRatioThreshold;
      final extremeWb =
          temperatureDelta.abs() >=
              config.skinProtectionTemperatureKelvinTrigger ||
          tintDelta.abs() >= config.skinProtectionTintTrigger;
      if (significantSkin && extremeWb) {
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
        temperatureDelta *= keep;
        tintDelta *= keep;
        skinProtectionApplied = true;
        skinProtectionNote =
            'Skin-tone protection reduced the white-balance '
            'correction to avoid green, cyan or over-red skin shifts. / '
            '已启用肤色保护，衰减白平衡校正幅度，避免肤色发绿、发青或过红。';
      }
    }

    final clamped = <String>[];
    final exposureDelta = _clampSigned(
      rawEv,
      config.maxExposureEvDelta,
      'exposureDeltaEv',
      clamped,
    );
    temperatureDelta = _clampSigned(
      temperatureDelta,
      config.maxTemperatureKelvinDelta,
      'temperatureDeltaKelvin',
      clamped,
    );
    tintDelta = _clampSigned(
      tintDelta,
      config.maxTintDelta,
      'tintDelta',
      clamped,
    );
    final contrastGain = _clampRange(
      rawGain,
      config.minContrastGain,
      config.maxContrastGain,
      'contrastGain',
      clamped,
    );

    final before = compositeColorDelta(
      temperatureDeltaKelvin: rawTemp,
      tintDelta: rawTint,
      exposureDeltaEv: rawEv,
      contrastGain: rawGain,
    );
    final after = compositeColorDelta(
      temperatureDeltaKelvin: rawTemp - temperatureDelta,
      tintDelta: rawTint - tintDelta,
      exposureDeltaEv: rawEv - exposureDelta,
      contrastGain: contrastGain == 0.0 ? rawGain : rawGain / contrastGain,
    );

    final warnings = _warnings(
      target: target,
      rawTemp: rawTemp,
      rawTint: rawTint,
      rawEv: rawEv,
      exposureDelta: exposureDelta,
      contrastGain: contrastGain,
      skinProtectionApplied: skinProtectionApplied,
      clamped: clamped,
    );
    final confidence = _confidence(
      before: before,
      after: after,
      rawTemp: rawTemp,
      rawTint: rawTint,
      rawEv: rawEv,
      target: target,
      clampedCount: clamped.length,
      skinProtectionApplied: skinProtectionApplied,
    );

    return ShotColorSyncCorrection(
      shotId: target.shotId,
      temperatureDeltaKelvin: temperatureDelta,
      tintDelta: tintDelta,
      exposureDeltaEv: exposureDelta,
      contrastGain: contrastGain,
      skinProtectionApplied: skinProtectionApplied,
      skinProtectionNote: skinProtectionNote,
      clampedDimensions: clamped,
      confidenceScore: confidence,
      warnings: warnings,
      colorDeltaBefore: before,
      colorDeltaAfter: after,
    );
  }

  List<BatchColorSyncWarning> _warnings({
    required ShotExposureWhiteBalanceStats target,
    required double rawTemp,
    required double rawTint,
    required double rawEv,
    required double exposureDelta,
    required double contrastGain,
    required bool skinProtectionApplied,
    required List<String> clamped,
  }) {
    final items = <BatchColorSyncWarning>[];
    if (rawEv.abs() >= config.extremeExposureEvThreshold) {
      items.add(
        BatchColorSyncWarning(
          code: extremeExposureDeltaCode,
          messageEn:
              'Exposure difference of ${rawEv.toStringAsFixed(3)} EV exceeds '
              'the extreme threshold of ${config.extremeExposureEvThreshold} EV.',
          messageZh:
              '曝光差 ${rawEv.toStringAsFixed(3)} EV 超过极端阈值 '
              '${config.extremeExposureEvThreshold} EV。',
        ),
      );
    }
    if (rawTemp.abs() >= config.extremeTemperatureKelvinThreshold) {
      items.add(
        BatchColorSyncWarning(
          code: extremeTemperatureDeltaCode,
          messageEn:
              'Color-temperature difference of ${rawTemp.toStringAsFixed(1)} K '
              'exceeds the extreme threshold of '
              '${config.extremeTemperatureKelvinThreshold} K.',
          messageZh:
              '色温差 ${rawTemp.toStringAsFixed(1)} K 超过极端阈值 '
              '${config.extremeTemperatureKelvinThreshold} K。',
        ),
      );
    }
    if (rawTint.abs() >= config.extremeTintThreshold) {
      items.add(
        BatchColorSyncWarning(
          code: extremeTintDeltaCode,
          messageEn:
              'Tint difference of ${rawTint.toStringAsFixed(2)} exceeds the '
              'extreme threshold of ${config.extremeTintThreshold}.',
          messageZh:
              '色调差 ${rawTint.toStringAsFixed(2)} 超过极端阈值 '
              '${config.extremeTintThreshold}。',
        ),
      );
    }
    if (skinProtectionApplied) {
      items.add(
        const BatchColorSyncWarning._(
          code: skinProtectionLimitedCode,
          messageEn:
              'Skin-tone protection limited the white-balance correction '
              'to avoid green, cyan or over-red skin shifts.',
          messageZh: '肤色保护已限制白平衡校正幅度，避免肤色发绿、发青或过红。',
        ),
      );
    }
    if (target.tonalRange <= config.lowDynamicRangeThreshold) {
      items.add(
        BatchColorSyncWarning(
          code: lowDynamicRangeCode,
          messageEn:
              'Shot dynamic range ${target.tonalRange.toStringAsFixed(4)} is '
              'at or below the low-range threshold of '
              '${config.lowDynamicRangeThreshold}.',
          messageZh:
              '镜头动态范围 ${target.tonalRange.toStringAsFixed(4)} 不高于低动态范围阈值 '
              '${config.lowDynamicRangeThreshold}。',
        ),
      );
    }
    final highlightRisk =
        target.highlightPercentile >= config.clippingHighlightThreshold &&
        (exposureDelta > 0.0 || contrastGain > 1.0);
    final shadowRisk =
        target.shadowPercentile <= config.clippingShadowThreshold &&
        (exposureDelta < 0.0 || contrastGain > 1.0);
    if (highlightRisk || shadowRisk) {
      items.add(
        const BatchColorSyncWarning._(
          code: clippingRiskCode,
          messageEn:
              'Applying the planned exposure or contrast correction risks '
              'super-white or super-black clipping.',
          messageZh: '按计划施加曝光或对比度校正存在超白或死黑削波风险。',
        ),
      );
    }
    if (clamped.isNotEmpty) {
      final joined = clamped.join(', ');
      items.add(
        BatchColorSyncWarning(
          code: correctionClampedCode,
          messageEn: 'Correction clamped to the per-shot maximum in: $joined.',
          messageZh: '以下维度已按单次校正上限钳制：$joined。',
        ),
      );
    }
    return items;
  }

  double _confidence({
    required double before,
    required double after,
    required double rawTemp,
    required double rawTint,
    required double rawEv,
    required ShotExposureWhiteBalanceStats target,
    required int clampedCount,
    required bool skinProtectionApplied,
  }) {
    var score = 1.0;
    score -= 0.12 * clampedCount;
    if (skinProtectionApplied) {
      score -= 0.08;
    }
    if (rawEv.abs() >= config.extremeExposureEvThreshold) {
      score -= 0.15;
    }
    if (rawTemp.abs() >= config.extremeTemperatureKelvinThreshold) {
      score -= 0.12;
    }
    if (rawTint.abs() >= config.extremeTintThreshold) {
      score -= 0.08;
    }
    if (target.tonalRange <= config.lowDynamicRangeThreshold) {
      score -= 0.10;
    }
    if (target.highlightPercentile >= config.clippingHighlightThreshold ||
        target.shadowPercentile <= config.clippingShadowThreshold) {
      score -= 0.08;
    }
    if (before > 0.0) {
      final residual = (after / before).clamp(0.0, 1.0);
      score *= 0.55 + 0.45 * (1.0 - residual);
    }
    return canonicalizeFinite(
      score.clamp(0.0, 1.0).toDouble(),
      'confidenceScore',
      code: batchColorSyncInvalid,
    );
  }
}

/// Composite ΔE-like distance from residual temperature, tint,
/// exposure and contrast-gain terms. A perfect match is 0.
double compositeColorDelta({
  required double temperatureDeltaKelvin,
  required double tintDelta,
  required double exposureDeltaEv,
  required double contrastGain,
}) {
  final dTemp = temperatureDeltaKelvin / colorDeltaTemperatureScale;
  final dTint = tintDelta / colorDeltaTintScale;
  final dEv = exposureDeltaEv / colorDeltaExposureScale;
  final dContrast = (contrastGain - 1.0) / colorDeltaContrastScale;
  final value = math.sqrt(
    dTemp * dTemp + dTint * dTint + dEv * dEv + dContrast * dContrast,
  );
  if (!value.isFinite) {
    throwInvalid(batchColorSyncInvalid, 'colorDelta');
  }
  return value == 0.0 ? 0.0 : value;
}

double _contrastGain(double heroRange, double targetRange) {
  final hero = math.max(heroRange, contrastRangeEpsilon);
  final target = math.max(targetRange, contrastRangeEpsilon);
  final gain = hero / target;
  if (!gain.isFinite || gain <= 0.0) {
    throwInvalid(batchColorSyncInvalid, 'contrastGain');
  }
  return gain;
}

double _clampSigned(
  double value,
  double limit,
  String name,
  List<String> clamped,
) {
  final lo = -limit;
  final hi = limit;
  final folded = value == 0.0 ? 0.0 : value;
  final next = folded.clamp(lo, hi).toDouble();
  if (next != folded) {
    clamped.add(name);
  }
  return next == 0.0 ? 0.0 : next;
}

double _clampRange(
  double value,
  double min,
  double max,
  String name,
  List<String> clamped,
) {
  final next = value.clamp(min, max).toDouble();
  if (next != value) {
    clamped.add(name);
  }
  return next == 0.0 ? 0.0 : next;
}
