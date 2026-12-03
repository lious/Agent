import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'color_math.dart';
import 'matrix.dart';

/// Inclusive range with a linear feather outside the hard edges.
///
/// For hue bands set [wrapHue] so an interval with `min > max`
/// (for example `330..30`) crosses 0°/360°. Saturation and
/// luminance bands stay on a linear `[0, 1]` axis.
final class HslBand {
  const HslBand({
    required this.min,
    required this.max,
    this.feather = 0,
    this.wrapHue = false,
  });

  /// Full saturation or luminance coverage.
  static const unit = HslBand(min: 0, max: 1);

  /// Every hue, including wrap-around reds.
  static const fullHue = HslBand(min: 0, max: 360, wrapHue: true);

  final double min;
  final double max;

  /// Soft falloff width outside `[min, max]`. For hue this is
  /// degrees; for saturation and luminance it is in the same unit
  /// as the band itself. Values ≤ 0 disable feathering.
  final double feather;
  final bool wrapHue;

  double weight(double value) {
    final v = sanitizeFinite(value);
    if (wrapHue) {
      if (hueInRange(v, min, max)) return 1;
      final f = feather.isFinite && feather > 0 ? feather : 0.0;
      if (f <= 0) return 0;
      final distance = hueDistanceOutside(v, min, max);
      if (distance >= f) return 0;
      return (1 - distance / f).clamp(0.0, 1.0);
    }
    final lo = sanitizeFinite(min);
    final hi = sanitizeFinite(max, fallback: 1.0);
    final low = lo <= hi ? lo : hi;
    final high = lo <= hi ? hi : lo;
    if (v >= low && v <= high) return 1;
    final f = feather.isFinite && feather > 0 ? feather : 0.0;
    if (f <= 0) return 0;
    final distance = v < low ? low - v : v - high;
    if (distance >= f) return 0;
    return (1 - distance / f).clamp(0.0, 1.0);
  }
}

/// Secondary qualifier: HSL/luma key → matte in `[0, 1]` → local
/// grade mixed over the source. Non-selected pixels stay unchanged.
/// Web-safe: no dart:io.
final class HslSecondaryQualifier {
  const HslSecondaryQualifier({
    this.hue = HslBand.fullHue,
    this.saturation = HslBand.unit,
    this.luminance = HslBand.unit,
    this.invert = false,
    this.hueShift = 0,
    this.saturationGain = 1,
    this.luminanceGain = 1,
    this.gain = 1,
  });

  final HslBand hue;
  final HslBand saturation;
  final HslBand luminance;
  final bool invert;

  /// Hue rotation in degrees, applied only where the matte is > 0.
  final double hueShift;
  final double saturationGain;
  final double luminanceGain;

  /// Uniform RGB gain after the HSL adjustment.
  final double gain;

  /// Matte in `[0, 1]`. Hue uses wrapped HSL hue; saturation uses HSL
  /// saturation; luminance uses Rec.709 luma so a luma qualifier
  /// tracks video brightness rather than HSL lightness.
  double matte(Rgb input) {
    final rgb = sanitizeRgb(input);
    final hsl = rgbToHsl(rgb);
    final y = rec709Luma(rgb.r, rgb.g, rgb.b);
    var weight =
        hue.weight(hsl.$1) * saturation.weight(hsl.$2) * luminance.weight(y);
    if (invert) weight = 1 - weight;
    if (!weight.isFinite) return 0;
    return weight.clamp(0.0, 1.0);
  }

  Rgb evaluate(Rgb input) {
    final src = sanitizeRgb(input);
    final amount = matte(src);
    if (amount <= 0) return src;
    final graded = _grade(src);
    if (amount >= 1) return graded;
    return lerpRgb(src, graded, amount);
  }

  /// Write a grayscale matte into the RGB channels of [rgba].
  /// Alpha is preserved. Useful as a mask output.
  void writeMatteRgba8(
    Uint8List rgba, {
    required int width,
    required int height,
  }) {
    _requireRgba8(rgba, width: width, height: height);
    final pixels = width * height;
    for (var i = 0; i < pixels; i++) {
      final offset = i * 4;
      final m = matte(
        Rgb(
          rgba[offset] / 255.0,
          rgba[offset + 1] / 255.0,
          rgba[offset + 2] / 255.0,
        ),
      );
      final byte = toByte(m);
      rgba[offset] = byte;
      rgba[offset + 1] = byte;
      rgba[offset + 2] = byte;
    }
  }

  void applyRgba8(Uint8List rgba, {required int width, required int height}) {
    _requireRgba8(rgba, width: width, height: height);
    final pixels = width * height;
    for (var i = 0; i < pixels; i++) {
      final offset = i * 4;
      final out = evaluate(
        Rgb(
          rgba[offset] / 255.0,
          rgba[offset + 1] / 255.0,
          rgba[offset + 2] / 255.0,
        ),
      );
      rgba[offset] = toByte(out.r);
      rgba[offset + 1] = toByte(out.g);
      rgba[offset + 2] = toByte(out.b);
    }
  }

  Rgb _grade(Rgb src) {
    final hsl = rgbToHsl(src);
    final h = wrapDegrees(hsl.$1 + sanitizeFinite(hueShift));
    final s = (hsl.$2 * sanitizeFinite(saturationGain, fallback: 1.0)).clamp(
      0.0,
      1.0,
    );
    final l = (hsl.$3 * sanitizeFinite(luminanceGain, fallback: 1.0));
    final rgb = hslToRgb(h, s, l);
    final g = sanitizeFinite(gain, fallback: 1.0);
    return Rgb(
      sanitizeFinite(rgb.r * g),
      sanitizeFinite(rgb.g * g),
      sanitizeFinite(rgb.b * g),
    );
  }
}

void _requireRgba8(Uint8List rgba, {required int width, required int height}) {
  if (width <= 0 || height <= 0 || rgba.length != width * height * 4) {
    throw const StudioException(videoScopeBufferInvalid, 'rgba');
  }
}
