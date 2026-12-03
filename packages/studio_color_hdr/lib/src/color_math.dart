import 'dart:math' as math;

import 'matrix.dart';

/// Rec.709 / sRGB luma coefficients, matching [Rgb.rec709Luminance].
const rec709Kr = 0.2126;
const rec709Kg = 0.7152;
const rec709Kb = 0.0722;

/// Rec.709 Cb/Cr denominators so legal RGB chroma sits in
/// approximately `[-0.5, 0.5]`.
const rec709CbDenom = 1.8556; // 2 * (1 - Kb)
const rec709CrDenom = 1.5748; // 2 * (1 - Kr)

double sanitizeFinite(double value, {double fallback = 0.0}) =>
    value.isFinite ? value : fallback;

Rgb sanitizeRgb(Rgb rgb, {double fallback = 0.0}) => Rgb(
  sanitizeFinite(rgb.r, fallback: fallback),
  sanitizeFinite(rgb.g, fallback: fallback),
  sanitizeFinite(rgb.b, fallback: fallback),
);

Rgb lerpRgb(Rgb a, Rgb b, double t) {
  final u = sanitizeFinite(t);
  return Rgb(
    a.r + (b.r - a.r) * u,
    a.g + (b.g - a.g) * u,
    a.b + (b.b - a.b) * u,
  );
}

double rec709Luma(double r, double g, double b) =>
    rec709Kr * r + rec709Kg * g + rec709Kb * b;

/// Rec.709 chroma `(Cb, Cr)`. Neutral grays, including pure black and
/// pure white, land at `(0, 0)`.
(double, double) rec709Chroma(double r, double g, double b) {
  final y = rec709Luma(r, g, b);
  return ((b - y) / rec709CbDenom, (r - y) / rec709CrDenom);
}

int toByte(double channel) =>
    (sanitizeFinite(channel).clamp(0.0, 1.0) * 255.0).round().clamp(0, 255);

/// Hue in degrees, wrapped into `[0, 360)`.
double wrapDegrees(double hue) {
  if (!hue.isFinite) return 0;
  var wrapped = hue % 360.0;
  if (wrapped < 0) wrapped += 360.0;
  return wrapped;
}

/// Shortest circular distance between two hues, in `[0, 180]`.
double circularHueDistance(double a, double b) {
  final delta = (wrapDegrees(a) - wrapDegrees(b)).abs();
  return delta > 180.0 ? 360.0 - delta : delta;
}

/// Whether [hue] sits in the closed interval `[min, max]`. When
/// `min > max` after wrapping, the interval crosses 0°. A span of
/// 360° or more covers every hue.
bool hueInRange(double hue, double min, double max) {
  if (!min.isFinite || !max.isFinite) return false;
  if (max - min >= 360.0 - 1e-12) return true;
  final h = wrapDegrees(hue);
  final start = wrapDegrees(min);
  final end = wrapDegrees(max);
  if (start <= end) {
    return h >= start && h <= end;
  }
  return h >= start || h <= end;
}

/// Distance in degrees from [hue] to the closed interval `[min, max]`,
/// or 0 when [hue] is inside. Used for hue feathering.
double hueDistanceOutside(double hue, double min, double max) {
  if (hueInRange(hue, min, max)) return 0;
  return math.min(circularHueDistance(hue, min), circularHueDistance(hue, max));
}

/// Standard HSL from RGB in any range; non-finite channels become 0.
/// Hue is degrees in `[0, 360)`. Pure red is 0°, green 120°, blue 240°.
(double, double, double) rgbToHsl(Rgb rgb) {
  final r = sanitizeFinite(rgb.r);
  final g = sanitizeFinite(rgb.g);
  final b = sanitizeFinite(rgb.b);
  final max = math.max(r, math.max(g, b));
  final min = math.min(r, math.min(g, b));
  final light = (max + min) / 2;
  if (max - min <= 1e-15) {
    return (0.0, 0.0, light);
  }
  final delta = max - min;
  final sat = light > 0.5 ? delta / (2 - max - min) : delta / (max + min);
  var hue = 0.0;
  if (max == r) {
    hue = (g - b) / delta + (g < b ? 6 : 0);
  } else if (max == g) {
    hue = (b - r) / delta + 2;
  } else {
    hue = (r - g) / delta + 4;
  }
  return (hue * 60.0, sat, light);
}

Rgb hslToRgb(double hue, double saturation, double lightness) {
  final h = wrapDegrees(hue);
  final s = sanitizeFinite(saturation);
  final l = sanitizeFinite(lightness);
  if (s.abs() <= 1e-15) {
    return Rgb(l, l, l);
  }
  final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
  final p = 2 * l - q;
  final hk = h / 360.0;
  return Rgb(
    _hueToChannel(p, q, hk + 1 / 3),
    _hueToChannel(p, q, hk),
    _hueToChannel(p, q, hk - 1 / 3),
  );
}

double _hueToChannel(double p, double q, double t) {
  var u = t;
  if (u < 0) u += 1;
  if (u > 1) u -= 1;
  if (u < 1 / 6) return p + (q - p) * 6 * u;
  if (u < 1 / 2) return q;
  if (u < 2 / 3) return p + (q - p) * (2 / 3 - u) * 6;
  return p;
}
