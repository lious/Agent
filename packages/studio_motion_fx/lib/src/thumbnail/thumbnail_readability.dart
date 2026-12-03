/// WCAG 2.1 readability diagnosis and contrast-enhancement recommendations.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'thumbnail_color.dart';
import 'thumbnail_exceptions.dart';
import 'thumbnail_json.dart';

/// WCAG 2.1 contrast band for typography on a solid plate.
enum ThumbnailWcagLevel {
  /// Contrast ≥ 7.0 (AAA for normal text).
  aaa,

  /// Contrast ≥ 4.5 and < 7.0 (AA for normal text).
  aaNormal,

  /// Contrast ≥ 3.0 and < 4.5 (AA for large text only).
  aaLarge,

  /// Contrast < 3.0 (fails even the large-text AA floor).
  fail,
}

/// Stable wire id for [level].
String thumbnailWcagLevelId(ThumbnailWcagLevel level) => level.name;

/// Parses a [ThumbnailWcagLevel] wire id.
ThumbnailWcagLevel parseThumbnailWcagLevel(String id) {
  switch (id) {
    case 'aaa':
      return ThumbnailWcagLevel.aaa;
    case 'aaNormal':
      return ThumbnailWcagLevel.aaNormal;
    case 'aaLarge':
      return ThumbnailWcagLevel.aaLarge;
    case 'fail':
      return ThumbnailWcagLevel.fail;
    default:
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'Unknown WCAG level: $id',
      );
  }
}

/// Recommended stroke and backdrop used when contrast is below AA normal.
final class ThumbnailReadabilityRecommendation {
  /// Creates a recommendation after validating numeric guard-rails.
  factory ThumbnailReadabilityRecommendation({
    required ThumbnailRgbColor strokeColor,
    required double strokeWidthPx,
    required ThumbnailRgbColor backdropColor,
    required double backdropOpacity,
    required bool recommendedScrimNeeded,
  }) {
    return ThumbnailReadabilityRecommendation._(
      strokeColor: strokeColor,
      strokeWidthPx: requireRange(strokeWidthPx, 'strokeWidthPx', 0.0, 32.0),
      backdropColor: backdropColor,
      backdropOpacity: requireRange(
        backdropOpacity,
        'backdropOpacity',
        0.0,
        1.0,
      ),
      recommendedScrimNeeded: recommendedScrimNeeded,
    );
  }

  const ThumbnailReadabilityRecommendation._({
    required this.strokeColor,
    required this.strokeWidthPx,
    required this.backdropColor,
    required this.backdropOpacity,
    required this.recommendedScrimNeeded,
  });

  /// Outline color (typically black or white, whichever contrasts more
  /// with the foreground).
  final ThumbnailRgbColor strokeColor;

  /// Suggested outline width, in pixels. `0` when no stroke is needed.
  final double strokeWidthPx;

  /// Solid plate color to composite under the type.
  final ThumbnailRgbColor backdropColor;

  /// Opacity of [backdropColor] over the original background, in
  /// `[0.0, 1.0]`. `0` when no scrim is needed.
  final double backdropOpacity;

  /// Whether a stroke and/or backdrop should be applied to reach AA.
  final bool recommendedScrimNeeded;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'backdropColor': backdropColor.toJson(),
    'backdropOpacity': backdropOpacity,
    'recommendedScrimNeeded': recommendedScrimNeeded,
    'strokeColor': strokeColor.toJson(),
    'strokeWidthPx': strokeWidthPx,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versionless recommendation object.
  factory ThumbnailReadabilityRecommendation.fromJson(Object? json) {
    final map = requireObject(json, 'recommendation');
    return ThumbnailReadabilityRecommendation(
      strokeColor: ThumbnailRgbColor.fromJson(requireField(map, 'strokeColor')),
      strokeWidthPx: requireFinite(
        requireField(map, 'strokeWidthPx'),
        'strokeWidthPx',
      ),
      backdropColor: ThumbnailRgbColor.fromJson(
        requireField(map, 'backdropColor'),
      ),
      backdropOpacity: requireFinite(
        requireField(map, 'backdropOpacity'),
        'backdropOpacity',
      ),
      recommendedScrimNeeded: requireBool(
        requireField(map, 'recommendedScrimNeeded'),
        'recommendedScrimNeeded',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailReadabilityRecommendation &&
      other.strokeColor == strokeColor &&
      other.strokeWidthPx == strokeWidthPx &&
      other.backdropColor == backdropColor &&
      other.backdropOpacity == backdropOpacity &&
      other.recommendedScrimNeeded == recommendedScrimNeeded;

  @override
  int get hashCode => Object.hash(
    strokeColor,
    strokeWidthPx,
    backdropColor,
    backdropOpacity,
    recommendedScrimNeeded,
  );
}

/// Immutable WCAG contrast diagnosis for a foreground / background pair.
final class ThumbnailReadabilityReport {
  /// Creates a report. Prefer [ThumbnailReadabilityReport.evaluate] so
  /// the level, flags, diagnosis, and recommendation stay consistent.
  factory ThumbnailReadabilityReport({
    required double contrastRatio,
    required ThumbnailWcagLevel wcagLevel,
    required bool passesAaLarge,
    required bool passesAaNormal,
    required bool passesAaa,
    required ThumbnailReadabilityRecommendation recommendation,
    required String diagnosisCode,
    required String diagnosisEn,
    required String diagnosisZh,
  }) {
    final ratio = clampRange(contrastRatio, 'contrastRatio', 1.0, 21.0);
    final code = diagnosisCode.trim();
    final en = diagnosisEn.trim();
    final zh = diagnosisZh.trim();
    if (code.isEmpty || en.isEmpty || zh.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'diagnosis code and bilingual text must be non-empty',
      );
    }
    return ThumbnailReadabilityReport._(
      contrastRatio: ratio,
      wcagLevel: wcagLevel,
      passesAaLarge: passesAaLarge,
      passesAaNormal: passesAaNormal,
      passesAaa: passesAaa,
      recommendation: recommendation,
      diagnosisCode: code,
      diagnosisEn: en,
      diagnosisZh: zh,
    );
  }

  const ThumbnailReadabilityReport._({
    required this.contrastRatio,
    required this.wcagLevel,
    required this.passesAaLarge,
    required this.passesAaNormal,
    required this.passesAaa,
    required this.recommendation,
    required this.diagnosisCode,
    required this.diagnosisEn,
    required this.diagnosisZh,
  });

  /// WCAG 2.1 AAA threshold for normal text.
  static const aaaMin = 7.0;

  /// WCAG 2.1 AA threshold for normal text.
  static const aaNormalMin = 4.5;

  /// WCAG 2.1 AA threshold for large text.
  static const aaLargeMin = 3.0;

  /// Contrast ratio in `[1.0, 21.0]`.
  final double contrastRatio;

  /// Contrast band implied by [contrastRatio].
  final ThumbnailWcagLevel wcagLevel;

  /// `true` when [contrastRatio] ≥ 3.0.
  final bool passesAaLarge;

  /// `true` when [contrastRatio] ≥ 4.5.
  final bool passesAaNormal;

  /// `true` when [contrastRatio] ≥ 7.0.
  final bool passesAaa;

  /// Stroke / backdrop suggestion (zeroed when AA normal already holds).
  final ThumbnailReadabilityRecommendation recommendation;

  /// Stable diagnosis code, for example `wcag_aaa`.
  final String diagnosisCode;

  /// English diagnosis.
  final String diagnosisEn;

  /// Chinese diagnosis.
  final String diagnosisZh;

  /// Evaluates [foreground] against [background] and, when contrast is
  /// below AA normal, recommends a high-contrast stroke and backdrop
  /// that lift the effective contrast to at least 4.5:1.
  factory ThumbnailReadabilityReport.evaluate({
    required ThumbnailRgbColor foreground,
    required ThumbnailRgbColor background,
  }) {
    final ratio = foreground.contrastRatio(background);
    final passesAaa = ratio + _levelEpsilon >= aaaMin;
    final passesAaNormal = ratio + _levelEpsilon >= aaNormalMin;
    final passesAaLarge = ratio + _levelEpsilon >= aaLargeMin;
    final level = passesAaa
        ? ThumbnailWcagLevel.aaa
        : passesAaNormal
        ? ThumbnailWcagLevel.aaNormal
        : passesAaLarge
        ? ThumbnailWcagLevel.aaLarge
        : ThumbnailWcagLevel.fail;
    final recommendation = _recommend(
      foreground: foreground,
      background: background,
      ratio: ratio,
      level: level,
    );
    final formatted = _formatRatio(ratio);
    final diagnosis = _diagnosis(level, formatted);
    return ThumbnailReadabilityReport(
      contrastRatio: ratio,
      wcagLevel: level,
      passesAaLarge: passesAaLarge,
      passesAaNormal: passesAaNormal,
      passesAaa: passesAaa,
      recommendation: recommendation,
      diagnosisCode: diagnosis.code,
      diagnosisEn: diagnosis.en,
      diagnosisZh: diagnosis.zh,
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'contrastRatio': contrastRatio,
    'diagnosisCode': diagnosisCode,
    'diagnosisEn': diagnosisEn,
    'diagnosisZh': diagnosisZh,
    'passesAaa': passesAaa,
    'passesAaLarge': passesAaLarge,
    'passesAaNormal': passesAaNormal,
    'recommendation': recommendation.toJson(),
    'wcagLevel': thumbnailWcagLevelId(wcagLevel),
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versionless readability report.
  factory ThumbnailReadabilityReport.fromJson(Object? json) {
    final map = requireObject(json, 'readability');
    return ThumbnailReadabilityReport(
      contrastRatio: requireFinite(
        requireField(map, 'contrastRatio'),
        'contrastRatio',
      ),
      wcagLevel: parseThumbnailWcagLevel(
        requireString(requireField(map, 'wcagLevel'), 'wcagLevel'),
      ),
      passesAaLarge: requireBool(
        requireField(map, 'passesAaLarge'),
        'passesAaLarge',
      ),
      passesAaNormal: requireBool(
        requireField(map, 'passesAaNormal'),
        'passesAaNormal',
      ),
      passesAaa: requireBool(requireField(map, 'passesAaa'), 'passesAaa'),
      recommendation: ThumbnailReadabilityRecommendation.fromJson(
        requireField(map, 'recommendation'),
      ),
      diagnosisCode: requireString(
        requireField(map, 'diagnosisCode'),
        'diagnosisCode',
      ),
      diagnosisEn: requireString(
        requireField(map, 'diagnosisEn'),
        'diagnosisEn',
      ),
      diagnosisZh: requireString(
        requireField(map, 'diagnosisZh'),
        'diagnosisZh',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailReadabilityReport &&
      other.contrastRatio == contrastRatio &&
      other.wcagLevel == wcagLevel &&
      other.passesAaLarge == passesAaLarge &&
      other.passesAaNormal == passesAaNormal &&
      other.passesAaa == passesAaa &&
      other.recommendation == recommendation &&
      other.diagnosisCode == diagnosisCode &&
      other.diagnosisEn == diagnosisEn &&
      other.diagnosisZh == diagnosisZh;

  @override
  int get hashCode => Object.hash(
    contrastRatio,
    wcagLevel,
    passesAaLarge,
    passesAaNormal,
    passesAaa,
    recommendation,
    diagnosisCode,
    diagnosisEn,
    diagnosisZh,
  );
}

const _levelEpsilon = 1e-12;

class _Diagnosis {
  const _Diagnosis(this.code, this.en, this.zh);
  final String code;
  final String en;
  final String zh;
}

_Diagnosis _diagnosis(ThumbnailWcagLevel level, String formatted) {
  switch (level) {
    case ThumbnailWcagLevel.aaa:
      return _Diagnosis(
        'wcag_aaa',
        'Contrast $formatted:1 meets WCAG 2.1 AAA (≥7:1); no extra stroke or backdrop is required.',
        '对比度 $formatted:1，达到 WCAG 2.1 AAA（≥7:1），无需额外描边或底框。',
      );
    case ThumbnailWcagLevel.aaNormal:
      return _Diagnosis(
        'wcag_aa_normal',
        'Contrast $formatted:1 meets WCAG 2.1 AA for normal text (≥4.5:1). No extra stroke or backdrop is required.',
        '对比度 $formatted:1，达到 WCAG 2.1 正常文本 AA（≥4.5:1），无需额外描边或底框。',
      );
    case ThumbnailWcagLevel.aaLarge:
      return _Diagnosis(
        'wcag_aa_large',
        'Contrast $formatted:1 meets WCAG 2.1 AA for large text only (≥3:1) and falls short of AA for normal text (≥4.5:1). A high-contrast stroke and backdrop are recommended.',
        '对比度 $formatted:1，仅达到大号文本 AA（≥3:1），未达到正常文本 AA（≥4.5:1）。建议增加高对比描边与底框。',
      );
    case ThumbnailWcagLevel.fail:
      return _Diagnosis(
        'wcag_fail',
        'Contrast $formatted:1 fails the WCAG 2.1 large-text AA floor (≥3:1). A high-contrast stroke and backdrop are required to reach a readable standard.',
        '对比度 $formatted:1，未达到 WCAG 2.1 最低大号文本标准（≥3:1）。必须使用高对比描边与底框。',
      );
  }
}

String _formatRatio(double ratio) {
  final rounded = (ratio * 100.0).round();
  final whole = rounded ~/ 100;
  final frac = rounded % 100;
  final fracText = frac.toString().padLeft(2, '0');
  return '$whole.$fracText';
}

ThumbnailReadabilityRecommendation _recommend({
  required ThumbnailRgbColor foreground,
  required ThumbnailRgbColor background,
  required double ratio,
  required ThumbnailWcagLevel level,
}) {
  final preferred = _preferredPlate(foreground);
  if (level == ThumbnailWcagLevel.aaa || level == ThumbnailWcagLevel.aaNormal) {
    return ThumbnailReadabilityRecommendation(
      strokeColor: preferred,
      strokeWidthPx: 0.0,
      backdropColor: preferred,
      backdropOpacity: 0.0,
      recommendedScrimNeeded: false,
    );
  }
  final opacity = _minBackdropOpacity(
    foreground: foreground,
    background: background,
    backdrop: preferred,
    target: ThumbnailReadabilityReport.aaNormalMin,
  );
  final strokeWidth = level == ThumbnailWcagLevel.fail ? 4.0 : 2.0;
  return ThumbnailReadabilityRecommendation(
    strokeColor: preferred,
    strokeWidthPx: strokeWidth,
    backdropColor: preferred,
    backdropOpacity: opacity,
    recommendedScrimNeeded: true,
  );
}

ThumbnailRgbColor _preferredPlate(ThumbnailRgbColor foreground) {
  final vsBlack = foreground.contrastRatio(ThumbnailRgbColor.black);
  final vsWhite = foreground.contrastRatio(ThumbnailRgbColor.white);
  return vsBlack >= vsWhite ? ThumbnailRgbColor.black : ThumbnailRgbColor.white;
}

double _minBackdropOpacity({
  required ThumbnailRgbColor foreground,
  required ThumbnailRgbColor background,
  required ThumbnailRgbColor backdrop,
  required double target,
}) {
  if (foreground.contrastRatio(background) + _levelEpsilon >= target) {
    return 0.0;
  }
  // 20 deterministic steps of 0.05. Always succeeds against black or
  // white because every sRGB color contrasts at least ~4.5:1 with one
  // of the two extremes once the plate is fully opaque (or very close
  // to it). We still fall back to 1.0 if numeric dust demands it.
  for (var step = 1; step <= 20; step++) {
    final opacity = step / 20.0;
    final plate = _blendSrgb(background, backdrop, opacity);
    if (foreground.contrastRatio(plate) + _levelEpsilon >= target) {
      return canonicalDouble(opacity, 'backdropOpacity');
    }
  }
  return 1.0;
}

ThumbnailRgbColor _blendSrgb(
  ThumbnailRgbColor background,
  ThumbnailRgbColor backdrop,
  double opacity,
) {
  int mix(int under, int over) {
    final value = (1.0 - opacity) * under + opacity * over;
    final rounded = value.round();
    if (rounded < 0) {
      return 0;
    }
    if (rounded > 255) {
      return 255;
    }
    return rounded;
  }

  return ThumbnailRgbColor(
    r: mix(background.r, backdrop.r),
    g: mix(background.g, backdrop.g),
    b: mix(background.b, backdrop.b),
  );
}
