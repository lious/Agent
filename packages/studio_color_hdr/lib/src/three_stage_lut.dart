import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'color_lut.dart';
import 'color_math.dart';
import 'matrix.dart';

/// Legal-range protection applied after the three LUT stages.
enum GamutGuardMode {
  /// Hard clamp every channel into `[0, 1]`.
  clamp,

  /// Identity in the interior; a smooth shoulder folds values above
  /// `1 - knee` toward 1 without overshoot. Negatives and non-finite
  /// values become 0.
  softClip,
}

final class GamutGuard {
  const GamutGuard({this.mode = GamutGuardMode.clamp, this.knee = 0.1});

  final GamutGuardMode mode;

  /// Soft-clip shoulder width in `[0, 0.5]`. Ignored by [GamutGuardMode.clamp].
  final double knee;

  Rgb protect(Rgb rgb) =>
      Rgb(_channel(rgb.r), _channel(rgb.g), _channel(rgb.b));

  double _channel(double value) {
    if (!value.isFinite) return 0;
    switch (mode) {
      case GamutGuardMode.clamp:
        return value.clamp(0.0, 1.0);
      case GamutGuardMode.softClip:
        return _softClip(value);
    }
  }

  double _softClip(double value) {
    if (value <= 0) return 0;
    final k = knee.isFinite ? knee.clamp(0.0, 0.5) : 0.1;
    if (k <= 0 || value <= 1 - k) {
      return value > 1 ? 1.0 : value;
    }
    final t = value - (1 - k);
    final folded = (1 - k) + k * (t / (k + t));
    return folded.clamp(0.0, 1.0);
  }
}

/// Input LUT → Creative LUT (strength mix `0..1`) → Output LUT, then
/// a [GamutGuard]. Null stages are skipped (identity). Strength 0
/// also skips the creative stage. Web-safe: no dart:io.
final class ThreeStageLutPipeline {
  ThreeStageLutPipeline({
    this.inputLut,
    this.creativeLut,
    double creativeStrength = 1.0,
    this.outputLut,
    this.gamutGuard = const GamutGuard(),
  }) : creativeStrength = _clampStrength(creativeStrength);

  final ColorLut? inputLut;
  final ColorLut? creativeLut;

  /// Mix between the post-input value (`0`) and the creative LUT
  /// output (`1`). Values outside `[0, 1]` are clamped.
  final double creativeStrength;
  final ColorLut? outputLut;
  final GamutGuard gamutGuard;

  /// Single-pixel evaluation. Non-finite inputs are treated as 0;
  /// the returned sample is always finite and inside the guarded
  /// gamut.
  Rgb evaluate(Rgb input) {
    var rgb = sanitizeRgb(input);
    final inputStage = inputLut;
    if (inputStage != null) {
      rgb = sanitizeRgb(inputStage.transform(rgb));
    }
    final creativeStage = creativeLut;
    if (creativeStage != null && creativeStrength > 0) {
      final graded = sanitizeRgb(creativeStage.transform(rgb));
      rgb = lerpRgb(rgb, graded, creativeStrength);
    }
    final outputStage = outputLut;
    if (outputStage != null) {
      rgb = sanitizeRgb(outputStage.transform(rgb));
    }
    return gamutGuard.protect(rgb);
  }

  /// In-place interleaved RGB float buffer, 3 samples per pixel.
  void applyRgbFloat(List<double> rgb) {
    if (rgb.length % 3 != 0) {
      throw const StudioException(lutTableInvalid, 'rgbFloat');
    }
    for (var i = 0; i < rgb.length; i += 3) {
      final out = evaluate(Rgb(rgb[i], rgb[i + 1], rgb[i + 2]));
      rgb[i] = out.r;
      rgb[i + 1] = out.g;
      rgb[i + 2] = out.b;
    }
  }

  /// In-place interleaved RGBA8 buffer. Alpha is preserved.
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

  static double _clampStrength(double value) {
    if (!value.isFinite) return 0;
    return value.clamp(0.0, 1.0);
  }
}

void _requireRgba8(Uint8List rgba, {required int width, required int height}) {
  if (width <= 0 || height <= 0 || rgba.length != width * height * 4) {
    throw const StudioException(videoScopeBufferInvalid, 'rgba');
  }
}
