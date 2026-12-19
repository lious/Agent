import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 's5_still_alpha_effects.dart';

/// PEC G35: transparent still self alpha combined with a G26 clip mask and
/// non-identity same-clip crop / colorBasic / transform2d (outside transition
/// windows). The still alpha A and the mask coverage m are multiplied in
/// source coordinates (a_s = (A / 255) * m) before crop / transform2d, and the
/// result is resampled with the G33 premultiplied BT.709 math.
/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

/// Coverage output: straight RGB + coverage C = still alpha x mask coverage
/// after crop / transform2d / colorBasic. Delegates to
/// [resampleStillAlphaWithEffects] with the mask so the G33 math is reused;
/// an all-255 non-inverted mask reproduces G33 byte-for-byte and identity
/// effects reproduce the G28 coverage layer byte-for-byte.
/// Clip opacity is not applied here (applied once later).
Uint8List resampleStillAlphaMaskWithEffects({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  bool invert = false,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
}) {
  if (width < 1 || height < 1 || rgba.length != width * height * 4) _refuse();
  if (maskWidth != width ||
      maskHeight != height ||
      maskGray.length != maskWidth * maskHeight) {
    _refuse();
  }
  return resampleStillAlphaWithEffects(
    rgba: rgba,
    width: width,
    height: height,
    transform2d: transform2d,
    rasterEffects: rasterEffects,
    maskGray: maskGray,
    maskWidth: maskWidth,
    maskHeight: maskHeight,
    invert: invert,
  );
}
