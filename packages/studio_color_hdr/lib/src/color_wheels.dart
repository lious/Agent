import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'color_math.dart';
import 'matrix.dart';

/// Primary color-wheels node: Lift (shadows) / Gamma (midtones) /
/// Gain (highlights) plus saturation, temperature, and tint.
///
/// Neutral identity (all defaults):
///   lift = (0, 0, 0), gamma = (1, 1, 1), gain = (1, 1, 1),
///   saturation = 1, temperature = 0, tint = 0.
///
/// Processing order, in linear RGB:
///   1. Temperature / tint (white-balance style gains)
///   2. Per-channel Lift-Gamma-Gain
///      `y = x * gain + lift * (1 - x)`, then `y^(1/gamma)` for `y > 0`
///      Lift raises shadows more than highlights; gain scales the
///      white point; gamma > 1 brightens midtones and leaves 0 and
///      the current peak fixed when lift = 0 and gain = 1.
///   3. Saturation around Rec.709 luma.
///
/// Temperature in `[-1, 1]` is warmer when positive (raises R, lowers
/// B). Tint in `[-1, 1]` is greener when positive and more magenta
/// when negative. Web-safe: no dart:io.
final class ColorWheelsNode {
  const ColorWheelsNode({
    this.lift = const Rgb(0, 0, 0),
    this.gamma = const Rgb(1, 1, 1),
    this.gain = const Rgb(1, 1, 1),
    this.saturation = 1,
    this.temperature = 0,
    this.tint = 0,
  });

  static const identity = ColorWheelsNode();

  final Rgb lift;
  final Rgb gamma;
  final Rgb gain;
  final double saturation;
  final double temperature;
  final double tint;

  /// True when every parameter is exactly the neutral identity.
  bool get isNeutral =>
      lift.r == 0 &&
      lift.g == 0 &&
      lift.b == 0 &&
      gamma.r == 1 &&
      gamma.g == 1 &&
      gamma.b == 1 &&
      gain.r == 1 &&
      gain.g == 1 &&
      gain.b == 1 &&
      saturation == 1 &&
      temperature == 0 &&
      tint == 0;

  Rgb evaluate(Rgb input) {
    var r = sanitizeFinite(input.r);
    var g = sanitizeFinite(input.g);
    var b = sanitizeFinite(input.b);

    final temp = sanitizeFinite(temperature).clamp(-1.0, 1.0);
    final gn = sanitizeFinite(tint).clamp(-1.0, 1.0);
    r *= (1 + temp) * (1 - 0.5 * gn);
    g *= 1 + gn;
    b *= (1 - temp) * (1 - 0.5 * gn);

    r = _liftGammaGain(r, lift.r, gamma.r, gain.r);
    g = _liftGammaGain(g, lift.g, gamma.g, gain.g);
    b = _liftGammaGain(b, lift.b, gamma.b, gain.b);

    final sat = sanitizeFinite(saturation);
    if (sat != 1) {
      final y = rec709Luma(r, g, b);
      r = y + (r - y) * sat;
      g = y + (g - y) * sat;
      b = y + (b - y) * sat;
    }
    return Rgb(sanitizeFinite(r), sanitizeFinite(g), sanitizeFinite(b));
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

  static double _liftGammaGain(
    double x,
    double lift,
    double gamma,
    double gain,
  ) {
    final lf = sanitizeFinite(lift);
    final gn = sanitizeFinite(gain, fallback: 1.0);
    var y = x * gn + lf * (1 - x);
    if (y <= 0) return y;
    var gm = sanitizeFinite(gamma, fallback: 1.0);
    if (gm <= 0) gm = 1.0;
    final curved = math.pow(y, 1.0 / gm).toDouble();
    return curved.isFinite ? curved : 0;
  }
}

void _requireRgba8(Uint8List rgba, {required int width, required int height}) {
  if (width <= 0 || height <= 0 || rgba.length != width * height * 4) {
    throw const StudioException(videoScopeBufferInvalid, 'rgba');
  }
}
