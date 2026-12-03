import 'dart:math' as math;

import '../color_math.dart';
import '../matrix.dart';
import 'color_match_codes.dart';
import 'color_match_validate.dart';

/// Shadows / midtones / highlights partition of a shot's working RGB.
enum TonalZone { shadows, midtones, highlights }

/// Per-zone RGB mean and standard deviation in a normalized [0, 1]
/// working domain.
final class TonalZoneStats {
  factory TonalZoneStats({
    required double meanR,
    required double meanG,
    required double meanB,
    required double stdR,
    required double stdG,
    required double stdB,
  }) {
    _validateMean(meanR, 'meanR');
    _validateMean(meanG, 'meanG');
    _validateMean(meanB, 'meanB');
    _validateStd(stdR, 'stdR');
    _validateStd(stdG, 'stdG');
    _validateStd(stdB, 'stdB');
    return TonalZoneStats._(
      meanR: meanR,
      meanG: meanG,
      meanB: meanB,
      stdR: stdR,
      stdG: stdG,
      stdB: stdB,
    );
  }

  const TonalZoneStats._({
    required this.meanR,
    required this.meanG,
    required this.meanB,
    required this.stdR,
    required this.stdG,
    required this.stdB,
  });

  final double meanR;
  final double meanG;
  final double meanB;
  final double stdR;
  final double stdG;
  final double stdB;

  Rgb get mean => Rgb(meanR, meanG, meanB);

  double get meanLuma => rec709Luma(meanR, meanG, meanB);

  /// Mean absolute deviation from Rec.709 luma (chrominance of the mean).
  double get meanChroma {
    final y = meanLuma;
    return ((meanR - y).abs() + (meanG - y).abs() + (meanB - y).abs()) / 3.0;
  }

  /// Channel standard-deviation spread, used as a chroma-dispersion term.
  double get stdSpread => (stdR + stdG + stdB) / 3.0;

  /// Combined chrominance + channel-dispersion measure used by matching.
  double get chromaDispersion => meanChroma + stdSpread;

  Map<String, dynamic> toJson() => {
    'meanR': meanR,
    'meanG': meanG,
    'meanB': meanB,
    'stdR': stdR,
    'stdG': stdG,
    'stdB': stdB,
  };

  factory TonalZoneStats.fromJson(Map<String, dynamic> json) => TonalZoneStats(
    meanR: requireFinite(json['meanR'], 'meanR', code: shotColorStatsInvalid),
    meanG: requireFinite(json['meanG'], 'meanG', code: shotColorStatsInvalid),
    meanB: requireFinite(json['meanB'], 'meanB', code: shotColorStatsInvalid),
    stdR: requireFinite(json['stdR'], 'stdR', code: shotColorStatsInvalid),
    stdG: requireFinite(json['stdG'], 'stdG', code: shotColorStatsInvalid),
    stdB: requireFinite(json['stdB'], 'stdB', code: shotColorStatsInvalid),
  );

  @override
  bool operator ==(Object other) =>
      other is TonalZoneStats &&
      other.meanR == meanR &&
      other.meanG == meanG &&
      other.meanB == meanB &&
      other.stdR == stdR &&
      other.stdG == stdG &&
      other.stdB == stdB;

  @override
  int get hashCode => Object.hash(meanR, meanG, meanB, stdR, stdG, stdB);
}

void _validateMean(double value, String path) {
  requireUnitRange(value, path, code: shotColorStatsInvalid);
}

void _validateStd(double value, String path) {
  requireNonNegative(value, path, code: shotColorStatsInvalid);
}

/// Per-shot shadows / midtones / highlights color statistics.
///
/// Means are normalized working-domain values in `[0, 1]`. Standard
/// deviations are finite and `>= 0`. Optional overall luma / saturation
/// means are stored explicitly, or derived from the three zones when
/// omitted.
final class ShotColorStats {
  factory ShotColorStats({
    required TonalZoneStats shadows,
    required TonalZoneStats midtones,
    required TonalZoneStats highlights,
    double? meanLuma,
    double? meanSaturation,
  }) {
    final luma = meanLuma ?? _derivedLuma(shadows, midtones, highlights);
    final saturation =
        meanSaturation ?? _derivedSaturation(shadows, midtones, highlights);
    requireUnitRange(luma, 'meanLuma', code: shotColorStatsInvalid);
    requireUnitRange(saturation, 'meanSaturation', code: shotColorStatsInvalid);
    return ShotColorStats._(
      shadows: shadows,
      midtones: midtones,
      highlights: highlights,
      meanLuma: luma,
      meanSaturation: saturation,
    );
  }

  const ShotColorStats._({
    required this.shadows,
    required this.midtones,
    required this.highlights,
    required this.meanLuma,
    required this.meanSaturation,
  });

  /// Luma strictly below this value is classified as shadows.
  static const defaultShadowMaxLuma = 1 / 3;

  /// Luma at or above this value is classified as highlights.
  static const defaultHighlightMinLuma = 2 / 3;

  final TonalZoneStats shadows;
  final TonalZoneStats midtones;
  final TonalZoneStats highlights;
  final double meanLuma;
  final double meanSaturation;

  TonalZoneStats zone(TonalZone zone) => switch (zone) {
    TonalZone.shadows => shadows,
    TonalZone.midtones => midtones,
    TonalZone.highlights => highlights,
  };

  /// Deterministic population statistics from working-domain RGB samples.
  ///
  /// Samples must be finite and inside `[0, 1]`. Zones are partitioned by
  /// Rec.709 luma with [shadowMaxLuma] / [highlightMinLuma]. An empty
  /// zone is filled from the overall sample mean with a zero standard
  /// deviation so the result remains well-defined.
  factory ShotColorStats.fromRgbSamples(
    Iterable<Rgb> samples, {
    double shadowMaxLuma = defaultShadowMaxLuma,
    double highlightMinLuma = defaultHighlightMinLuma,
  }) {
    requireUnitRange(
      shadowMaxLuma,
      'shadowMaxLuma',
      code: shotColorStatsInvalid,
    );
    requireUnitRange(
      highlightMinLuma,
      'highlightMinLuma',
      code: shotColorStatsInvalid,
    );
    if (shadowMaxLuma > highlightMinLuma) {
      throwInvalid(shotColorStatsInvalid, 'shadowMaxLuma');
    }
    final list = samples.toList(growable: false);
    if (list.isEmpty) {
      throwInvalid(shotColorStatsInvalid, 'samples');
    }
    final shadows = <Rgb>[];
    final midtones = <Rgb>[];
    final highlights = <Rgb>[];
    var lumaSum = 0.0;
    var satSum = 0.0;
    for (var i = 0; i < list.length; i++) {
      final sample = list[i];
      _requireWorkingSample(sample, 'samples[$i]');
      final luma = rec709Luma(sample.r, sample.g, sample.b);
      lumaSum += luma;
      satSum += rgbToHsl(sample).$2;
      if (luma < shadowMaxLuma) {
        shadows.add(sample);
      } else if (luma >= highlightMinLuma) {
        highlights.add(sample);
      } else {
        midtones.add(sample);
      }
    }
    final overall = _zoneFromSamples(list);
    return ShotColorStats(
      shadows: shadows.isEmpty ? _zeroStdCopy(overall) : _zoneFromSamples(shadows),
      midtones: midtones.isEmpty
          ? _zeroStdCopy(overall)
          : _zoneFromSamples(midtones),
      highlights: highlights.isEmpty
          ? _zeroStdCopy(overall)
          : _zoneFromSamples(highlights),
      meanLuma: lumaSum / list.length,
      meanSaturation: satSum / list.length,
    );
  }

  Map<String, dynamic> toJson() => {
    'shadows': shadows.toJson(),
    'midtones': midtones.toJson(),
    'highlights': highlights.toJson(),
    'meanLuma': meanLuma,
    'meanSaturation': meanSaturation,
  };

  factory ShotColorStats.fromJson(Map<String, dynamic> json) => ShotColorStats(
    shadows: TonalZoneStats.fromJson(
      requireObject(json['shadows'], 'shadows', code: shotColorStatsInvalid),
    ),
    midtones: TonalZoneStats.fromJson(
      requireObject(json['midtones'], 'midtones', code: shotColorStatsInvalid),
    ),
    highlights: TonalZoneStats.fromJson(
      requireObject(
        json['highlights'],
        'highlights',
        code: shotColorStatsInvalid,
      ),
    ),
    meanLuma: json.containsKey('meanLuma')
        ? requireFinite(json['meanLuma'], 'meanLuma', code: shotColorStatsInvalid)
        : null,
    meanSaturation: json.containsKey('meanSaturation')
        ? requireFinite(
            json['meanSaturation'],
            'meanSaturation',
            code: shotColorStatsInvalid,
          )
        : null,
  );

  @override
  bool operator ==(Object other) =>
      other is ShotColorStats &&
      other.shadows == shadows &&
      other.midtones == midtones &&
      other.highlights == highlights &&
      other.meanLuma == meanLuma &&
      other.meanSaturation == meanSaturation;

  @override
  int get hashCode =>
      Object.hash(shadows, midtones, highlights, meanLuma, meanSaturation);
}

void _requireWorkingSample(Rgb sample, String path) {
  requireUnitRange(sample.r, '$path.r', code: shotColorStatsInvalid);
  requireUnitRange(sample.g, '$path.g', code: shotColorStatsInvalid);
  requireUnitRange(sample.b, '$path.b', code: shotColorStatsInvalid);
}

TonalZoneStats _zoneFromSamples(List<Rgb> samples) {
  final n = samples.length.toDouble();
  var sumR = 0.0, sumG = 0.0, sumB = 0.0;
  for (final sample in samples) {
    sumR += sample.r;
    sumG += sample.g;
    sumB += sample.b;
  }
  final meanR = sumR / n;
  final meanG = sumG / n;
  final meanB = sumB / n;
  var varR = 0.0, varG = 0.0, varB = 0.0;
  for (final sample in samples) {
    final dR = sample.r - meanR;
    final dG = sample.g - meanG;
    final dB = sample.b - meanB;
    varR += dR * dR;
    varG += dG * dG;
    varB += dB * dB;
  }
  return TonalZoneStats(
    meanR: meanR,
    meanG: meanG,
    meanB: meanB,
    stdR: math.sqrt(varR / n),
    stdG: math.sqrt(varG / n),
    stdB: math.sqrt(varB / n),
  );
}

TonalZoneStats _zeroStdCopy(TonalZoneStats stats) => TonalZoneStats(
  meanR: stats.meanR,
  meanG: stats.meanG,
  meanB: stats.meanB,
  stdR: 0,
  stdG: 0,
  stdB: 0,
);

double _derivedLuma(
  TonalZoneStats shadows,
  TonalZoneStats midtones,
  TonalZoneStats highlights,
) => (shadows.meanLuma + midtones.meanLuma + highlights.meanLuma) / 3.0;

double _derivedSaturation(
  TonalZoneStats shadows,
  TonalZoneStats midtones,
  TonalZoneStats highlights,
) =>
    (rgbToHsl(shadows.mean).$2 +
        rgbToHsl(midtones.mean).$2 +
        rgbToHsl(highlights.mean).$2) /
    3.0;
