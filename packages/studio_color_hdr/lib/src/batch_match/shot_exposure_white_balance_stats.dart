import 'dart:math' as math;

import '../color_math.dart';
import '../scopes/scope_rgb_buffer.dart';
import '../scopes/scopes_codes.dart';
import '../scopes/video_scope_analyzer.dart';
import 'batch_match_codes.dart';
import 'batch_match_validate.dart';

/// Per-shot exposure, white-balance and tonal-percentile statistics.
///
/// Means and standard deviations are computed in the working RGB
/// domain. Correlated color temperature uses McCamy's approximation
/// on Rec.709 linear chromaticity; tint is the signed CIE 1960 Duv
/// offset from D65, scaled into `[-100, +100]` (positive is green).
/// Exposure EV is `log2(luma / 0.18)` with a luma floor so a black
/// frame stays finite. Percentiles are Rec.709 luma P10 / P50 / P90
/// clamped to `[0, 1]`. Web-safe: no `dart:io`.
final class ShotExposureWhiteBalanceStats {
  factory ShotExposureWhiteBalanceStats({
    required String shotId,
    required double meanR,
    required double meanG,
    required double meanB,
    required double stdR,
    required double stdG,
    required double stdB,
    required double temperatureKelvin,
    required double tint,
    required double exposureEv,
    required double shadowPercentile,
    required double midtonePercentile,
    required double highlightPercentile,
    required double skinTonePixelRatio,
  }) {
    final id = requireNonEmptyString(
      shotId,
      'shotId',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final cMeanR = canonicalizeFinite(
      meanR,
      'meanR',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final cMeanG = canonicalizeFinite(
      meanG,
      'meanG',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final cMeanB = canonicalizeFinite(
      meanB,
      'meanB',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final cStdR = canonicalizeFinite(
      stdR,
      'stdR',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final cStdG = canonicalizeFinite(
      stdG,
      'stdG',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final cStdB = canonicalizeFinite(
      stdB,
      'stdB',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    requireNonNegative(
      cStdR,
      'stdR',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    requireNonNegative(
      cStdG,
      'stdG',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    requireNonNegative(
      cStdB,
      'stdB',
      code: shotExposureWhiteBalanceStatsInvalid,
    );

    final cct = canonicalizeFinite(
      temperatureKelvin,
      'temperatureKelvin',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    if (cct < minTemperatureKelvin || cct > maxTemperatureKelvin) {
      throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'temperatureKelvin');
    }
    final cTint = canonicalizeFinite(
      tint,
      'tint',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    if (cTint < minTint || cTint > maxTint) {
      throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'tint');
    }
    final ev = canonicalizeFinite(
      exposureEv,
      'exposureEv',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    if (ev < minExposureEv || ev > maxExposureEv) {
      throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'exposureEv');
    }

    final shadow = canonicalizeFinite(
      shadowPercentile,
      'shadowPercentile',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final midtone = canonicalizeFinite(
      midtonePercentile,
      'midtonePercentile',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    final highlight = canonicalizeFinite(
      highlightPercentile,
      'highlightPercentile',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    requireUnitRange(
      shadow,
      'shadowPercentile',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    requireUnitRange(
      midtone,
      'midtonePercentile',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    requireUnitRange(
      highlight,
      'highlightPercentile',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    if (shadow > midtone || midtone > highlight) {
      throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'percentiles');
    }

    final skin = canonicalizeFinite(
      skinTonePixelRatio,
      'skinTonePixelRatio',
      code: shotExposureWhiteBalanceStatsInvalid,
    );
    requireUnitRange(
      skin,
      'skinTonePixelRatio',
      code: shotExposureWhiteBalanceStatsInvalid,
    );

    return ShotExposureWhiteBalanceStats._(
      shotId: id,
      meanR: cMeanR,
      meanG: cMeanG,
      meanB: cMeanB,
      stdR: cStdR,
      stdG: cStdG,
      stdB: cStdB,
      temperatureKelvin: cct,
      tint: cTint,
      exposureEv: ev,
      shadowPercentile: shadow,
      midtonePercentile: midtone,
      highlightPercentile: highlight,
      skinTonePixelRatio: skin,
    );
  }

  const ShotExposureWhiteBalanceStats._({
    required this.shotId,
    required this.meanR,
    required this.meanG,
    required this.meanB,
    required this.stdR,
    required this.stdG,
    required this.stdB,
    required this.temperatureKelvin,
    required this.tint,
    required this.exposureEv,
    required this.shadowPercentile,
    required this.midtonePercentile,
    required this.highlightPercentile,
    required this.skinTonePixelRatio,
  });

  final String shotId;
  final double meanR;
  final double meanG;
  final double meanB;
  final double stdR;
  final double stdG;
  final double stdB;
  final double temperatureKelvin;
  final double tint;
  final double exposureEv;
  final double shadowPercentile;
  final double midtonePercentile;
  final double highlightPercentile;
  final double skinTonePixelRatio;

  /// Rec.709 luma of the per-channel mean.
  double get meanLuma => rec709Luma(meanR, meanG, meanB);

  /// Highlight minus shadow percentile; used as a contrast proxy.
  double get tonalRange => highlightPercentile - shadowPercentile;

  /// Population statistics from a packed [ScopeRgbBuffer].
  factory ShotExposureWhiteBalanceStats.fromRgbBuffer(
    String shotId,
    ScopeRgbBuffer buffer,
  ) {
    return ShotExposureWhiteBalanceStats.fromRgbSamples(
      shotId,
      _samplesFromBuffer(buffer),
    );
  }

  /// Population statistics from packed normalized RGB (`width * height * 3`).
  factory ShotExposureWhiteBalanceStats.fromNormalizedRgb(
    String shotId,
    int width,
    int height,
    List<double> rgb,
  ) {
    return ShotExposureWhiteBalanceStats.fromRgbBuffer(
      shotId,
      ScopeRgbBuffer.fromNormalizedRgb(width, height, rgb),
    );
  }

  /// Population statistics from packed 8-bit RGB (`v / 255`).
  factory ShotExposureWhiteBalanceStats.fromRgb8(
    String shotId,
    int width,
    int height,
    List<int> rgb8,
  ) {
    return ShotExposureWhiteBalanceStats.fromRgbBuffer(
      shotId,
      ScopeRgbBuffer.fromRgb8(width, height, rgb8),
    );
  }

  /// Population statistics from working-domain RGB samples.
  ///
  /// Samples must be finite (values may leave `[0, 1]` so super-range
  /// frames remain measurable). An empty iterable is rejected.
  factory ShotExposureWhiteBalanceStats.fromRgbSamples(
    String shotId,
    Iterable<(double, double, double)> samples,
  ) {
    final list = samples.toList(growable: false);
    if (list.isEmpty) {
      throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'samples');
    }
    final n = list.length;
    var sumR = 0.0, sumG = 0.0, sumB = 0.0;
    var skinCount = 0;
    final luma = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final (r, g, b) = list[i];
      if (!r.isFinite) {
        throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'samples[$i].r');
      }
      if (!g.isFinite) {
        throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'samples[$i].g');
      }
      if (!b.isFinite) {
        throwInvalid(shotExposureWhiteBalanceStatsInvalid, 'samples[$i].b');
      }
      sumR += r;
      sumG += g;
      sumB += b;
      luma[i] = rec709Luma(r, g, b);
      if (_isSkinTonePixel(r, g, b)) {
        skinCount += 1;
      }
    }
    final inv = 1.0 / n;
    final meanR = sumR * inv;
    final meanG = sumG * inv;
    final meanB = sumB * inv;
    var varR = 0.0, varG = 0.0, varB = 0.0;
    for (var i = 0; i < n; i++) {
      final (r, g, b) = list[i];
      final dR = r - meanR;
      final dG = g - meanG;
      final dB = b - meanB;
      varR += dR * dR;
      varG += dG * dG;
      varB += dB * dB;
    }
    final meanY = rec709Luma(meanR, meanG, meanB);
    final (cct, tint) = estimateTemperatureAndTint(meanR, meanG, meanB);
    luma.sort();
    return ShotExposureWhiteBalanceStats(
      shotId: shotId,
      meanR: meanR,
      meanG: meanG,
      meanB: meanB,
      stdR: math.sqrt(varR * inv),
      stdG: math.sqrt(varG * inv),
      stdB: math.sqrt(varB * inv),
      temperatureKelvin: cct,
      tint: tint,
      exposureEv: exposureEvFromLuma(meanY),
      shadowPercentile: _percentile(luma, 0.10),
      midtonePercentile: _percentile(luma, 0.50),
      highlightPercentile: _percentile(luma, 0.90),
      skinTonePixelRatio: skinCount * inv,
    );
  }

  /// Exposure EV relative to 18% gray, with a luma floor so a black
  /// frame stays inside the constructor guardrail.
  static double exposureEvFromLuma(double luma) {
    final safe = luma.isFinite
        ? math.max(luma, exposureLumaFloor)
        : exposureLumaFloor;
    final ev = math.log(safe / referenceGrayLuma) / math.ln2;
    if (!ev.isFinite) {
      return minExposureEv;
    }
    return ev.clamp(minExposureEv, maxExposureEv).toDouble();
  }

  /// McCamy CCT and D65-relative tint from a working-domain RGB mean.
  ///
  /// Equal Rec.709 channels resolve to approximately 6504 K and a
  /// near-zero tint. Out-of-range CCT is clamped to
  /// `[minTemperatureKelvin, maxTemperatureKelvin]`; tint is clamped
  /// to `[minTint, maxTint]`. Degenerate (near-black) colors fall
  /// back to D65 / tint 0.
  static (double, double) estimateTemperatureAndTint(
    double r,
    double g,
    double b,
  ) {
    final (x, y, luma) = _rec709ToXy(r, g, b);
    if (luma < exposureLumaFloor || x.isNaN || y.isNaN) {
      return (d65TemperatureKelvin, 0.0);
    }
    final cct = _mccamyCct(
      x,
      y,
    ).clamp(minTemperatureKelvin, maxTemperatureKelvin);
    final tint = _d65RelativeTint(x, y, cct).clamp(minTint, maxTint);
    return (
      canonicalizeFinite(
        cct.toDouble(),
        'temperatureKelvin',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      canonicalizeFinite(
        tint.toDouble(),
        'tint',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'exposureEv': exposureEv,
    'highlightPercentile': highlightPercentile,
    'meanB': meanB,
    'meanG': meanG,
    'meanR': meanR,
    'midtonePercentile': midtonePercentile,
    'shadowPercentile': shadowPercentile,
    'shotId': shotId,
    'skinTonePixelRatio': skinTonePixelRatio,
    'stdB': stdB,
    'stdG': stdG,
    'stdR': stdR,
    'temperatureKelvin': temperatureKelvin,
    'tint': tint,
  };

  /// Lexicographic-key view of [toJson].
  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory ShotExposureWhiteBalanceStats.fromJson(Map<String, dynamic> json) {
    return ShotExposureWhiteBalanceStats(
      shotId: requireNonEmptyString(
        json['shotId'],
        'shotId',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      meanR: requireFinite(
        json['meanR'],
        'meanR',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      meanG: requireFinite(
        json['meanG'],
        'meanG',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      meanB: requireFinite(
        json['meanB'],
        'meanB',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      stdR: requireFinite(
        json['stdR'],
        'stdR',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      stdG: requireFinite(
        json['stdG'],
        'stdG',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      stdB: requireFinite(
        json['stdB'],
        'stdB',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      temperatureKelvin: requireFinite(
        json['temperatureKelvin'],
        'temperatureKelvin',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      tint: requireFinite(
        json['tint'],
        'tint',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      exposureEv: requireFinite(
        json['exposureEv'],
        'exposureEv',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      shadowPercentile: requireFinite(
        json['shadowPercentile'],
        'shadowPercentile',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      midtonePercentile: requireFinite(
        json['midtonePercentile'],
        'midtonePercentile',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      highlightPercentile: requireFinite(
        json['highlightPercentile'],
        'highlightPercentile',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
      skinTonePixelRatio: requireFinite(
        json['skinTonePixelRatio'],
        'skinTonePixelRatio',
        code: shotExposureWhiteBalanceStatsInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShotExposureWhiteBalanceStats &&
      other.shotId == shotId &&
      other.meanR == meanR &&
      other.meanG == meanG &&
      other.meanB == meanB &&
      other.stdR == stdR &&
      other.stdG == stdG &&
      other.stdB == stdB &&
      other.temperatureKelvin == temperatureKelvin &&
      other.tint == tint &&
      other.exposureEv == exposureEv &&
      other.shadowPercentile == shadowPercentile &&
      other.midtonePercentile == midtonePercentile &&
      other.highlightPercentile == highlightPercentile &&
      other.skinTonePixelRatio == skinTonePixelRatio;

  @override
  int get hashCode => Object.hash(
    shotId,
    meanR,
    meanG,
    meanB,
    stdR,
    stdG,
    stdB,
    temperatureKelvin,
    tint,
    exposureEv,
    shadowPercentile,
    midtonePercentile,
    highlightPercentile,
    skinTonePixelRatio,
  );
}

List<(double, double, double)> _samplesFromBuffer(ScopeRgbBuffer buffer) {
  final samples = List<(double, double, double)>.filled(buffer.pixelCount, (
    0.0,
    0.0,
    0.0,
  ));
  for (var i = 0; i < buffer.pixelCount; i++) {
    final o = i * 3;
    samples[i] = (buffer.rgb[o], buffer.rgb[o + 1], buffer.rgb[o + 2]);
  }
  return samples;
}

bool _isSkinTonePixel(double r, double g, double b) {
  final cb = rec709Cb(r, g, b);
  final cr = rec709Cr(r, g, b);
  final radius = math.sqrt(cb * cb + cr * cr);
  if (radius < defaultSkinToneMinChromaRadius) {
    return false;
  }
  final angle = wrapDegrees(math.atan2(cr, cb) * 180.0 / math.pi);
  return circularHueDistance(angle, rec709SkinToneLineAngleDeg) <=
      defaultSkinToneHalfAngleDeg;
}

double _percentile(List<double> sortedLuma, double p) {
  final n = sortedLuma.length;
  if (n == 1) {
    return _clampUnit(sortedLuma[0]);
  }
  final x = p * (n - 1);
  final lo = x.floor();
  final hi = x.ceil();
  final loV = _clampUnit(sortedLuma[lo]);
  if (lo == hi) {
    return loV;
  }
  final t = x - lo;
  return _clampUnit(loV + (_clampUnit(sortedLuma[hi]) - loV) * t);
}

double _clampUnit(double value) =>
    (value.isFinite ? value : 0.0).clamp(0.0, 1.0).toDouble();

/// Rec.709 / sRGB linear RGB → CIE 1931 xy plus photometric Y.
(double, double, double) _rec709ToXy(double r, double g, double b) {
  const m00 = 0.41239079926595934;
  const m01 = 0.357584339383878;
  const m02 = 0.1804807884018343;
  const m10 = 0.21263900587151023;
  const m11 = 0.715168678767756;
  const m12 = 0.07219231536073371;
  const m20 = 0.01933081871559182;
  const m21 = 0.11919477979462598;
  const m22 = 0.9505321522496607;
  final xTristimulus = m00 * r + m01 * g + m02 * b;
  final yTristimulus = m10 * r + m11 * g + m12 * b;
  final zTristimulus = m20 * r + m21 * g + m22 * b;
  final sum = xTristimulus + yTristimulus + zTristimulus;
  if (!(sum > exposureLumaFloor) || !sum.isFinite) {
    return (double.nan, double.nan, yTristimulus);
  }
  return (xTristimulus / sum, yTristimulus / sum, yTristimulus);
}

double _mccamyCct(double x, double y) {
  final denom = 0.1858 - y;
  if (denom.abs() < 1e-12) {
    return d65TemperatureKelvin;
  }
  final n = (x - 0.3320) / denom;
  final cct = 449.0 * n * n * n + 3525.0 * n * n + 6823.3 * n + 5520.33;
  if (!cct.isFinite) {
    return d65TemperatureKelvin;
  }
  return cct;
}

/// Signed tint in `[-100, 100]` from the CIE 1960 Duv offset relative
/// to D65, so equal Rec.709 channels land at approximately 0.
double _d65RelativeTint(double x, double y, double cct) {
  const d65X = 0.3127;
  const d65Y = 0.3290;
  final sampleDuv = _signedDuv(x, y, cct);
  final d65Duv = _signedDuv(d65X, d65Y, d65TemperatureKelvin);
  const scale = 4000.0;
  final tint = (sampleDuv - d65Duv) * scale;
  if (!tint.isFinite) {
    return 0.0;
  }
  return tint;
}

double _signedDuv(double x, double y, double cct) {
  final (u, v) = _xyToUv(x, y);
  final (pu, pv) = _xyToUvCoords(_planckianXy(cct));
  final (au, av) = _xyToUvCoords(_planckianXy(math.max(cct - 50.0, 1667.0)));
  final (bu, bv) = _xyToUvCoords(_planckianXy(math.min(cct + 50.0, 25000.0)));
  var tu = bu - au;
  var tv = bv - av;
  final tLen = math.sqrt(tu * tu + tv * tv);
  if (tLen < 1e-15) {
    return v - pv;
  }
  tu /= tLen;
  tv /= tLen;
  // Rotate the locus tangent 90° and flip so +v (green side) is
  // positive. The resulting Duv is the signed projection of the
  // sample-to-locus vector onto that normal.
  var nu = -tv;
  var nv = tu;
  if (nv < 0) {
    nu = -nu;
    nv = -nv;
  }
  return (u - pu) * nu + (v - pv) * nv;
}

(double, double) _xyToUvCoords((double, double) xy) => _xyToUv(xy.$1, xy.$2);

(double, double) _xyToUv(double x, double y) {
  final denom = -2.0 * x + 12.0 * y + 3.0;
  if (denom.abs() < 1e-12 || !denom.isFinite) {
    // CIE 1960 uv of D65.
    return (0.19783, 0.31222);
  }
  return (4.0 * x / denom, 6.0 * y / denom);
}

/// Kang, Moon, Hong, Lee, Kim & Ohno (2002) piecewise Planckian xy.
(double, double) _planckianXy(double temperatureKelvin) {
  final t = temperatureKelvin.clamp(1667.0, 25000.0);
  final t2 = t * t;
  final t3 = t2 * t;
  final double x;
  if (t <= 4000.0) {
    x = -266123900.0 / t3 - 234358.0 / t2 + 877.6956 / t + 0.179910;
  } else {
    x = -3025846900.0 / t3 + 2107037.9 / t2 + 222.6347 / t + 0.240390;
  }
  final double y;
  if (t <= 2222.0) {
    y = ((-1.1063814 * x - 1.34811020) * x + 2.18555832) * x - 0.20219683;
  } else if (t <= 4000.0) {
    y = ((-0.9549476 * x - 1.37418593) * x + 2.09137015) * x - 0.16748867;
  } else {
    y = ((3.0817580 * x - 5.87338670) * x + 3.75112997) * x - 0.37001483;
  }
  return (x, y);
}
