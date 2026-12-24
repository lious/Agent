import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 's5_clip_mask_transform.dart';
import 's5_still_image_alpha.dart';
import 's5_video_track_stack.dart';

/// PEC G40: transparent still (G27 / G29 / G31 decode subset) whose clip mask
/// has a non-identity, invertible, static transform (G36 convention:
/// Canvas/SVG [a, b, c, d, e, f] mapping mask pixel coordinates to source
/// pixel coordinates). Same-clip crop / transform2d / colorBasic identity or
/// absent, so source coordinates equal frame coordinates.
/// Pure Dart, Web-safe: no dart:io / dart:ffi / dart:html / package:flutter.

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

void _check(
  Uint8List rgba,
  int width,
  int height,
  Uint8List maskGray,
  int maskWidth,
  int maskHeight,
  List<num> transform,
) {
  if (width < 1 || height < 1 || rgba.length != width * height * 4) _refuse();
  if (transform.length != 6) _refuse();
  // Same rule as G28 _checkMask (PEC G53 allows maskWidth/maskHeight != frame).
  if (maskWidth < 1 ||
      maskHeight < 1 ||
      maskGray.length != maskWidth * maskHeight) {
    _refuse();
  }
}

bool _isIdentity(List<num> t) {
  const id = <num>[1, 0, 0, 1, 0, 0];
  for (var i = 0; i < 6; i++) {
    if (t[i] != id[i]) return false;
  }
  return true;
}

/// Coverage frame: C' = round(A * m), straight RGB kept, C' == 0 clears RGB.
/// m is the inverse-mapped bilinear mask coverage ([clipMaskCoverageAt]).
/// Clip opacity is not multiplied here (applied once during stacking).
/// Identity [transform] delegates to the G28 function (byte-identical).
Uint8List composeStillAlphaTransformedMaskCoverageLayer({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required List<num> transform,
  bool invert = false,
}) {
  _check(rgba, width, height, maskGray, maskWidth, maskHeight, transform);
  if (_isIdentity(transform)) {
    return composeStillAlphaMaskCoverageLayer(
      rgba: rgba,
      width: width,
      height: height,
      maskGray: maskGray,
      maskWidth: maskWidth,
      maskHeight: maskHeight,
      invert: invert,
    );
  }
  final out = Uint8List.fromList(rgba);
  final sameSize = maskWidth == width && maskHeight == height;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final m = sameSize
          ? clipMaskCoverageAt(
              maskGray, maskWidth, maskHeight, transform, invert, x, y)
          : clipMaskCoverageScaledAt(maskGray, maskWidth, maskHeight, width,
              height, transform, invert, x, y);
      final o = (y * width + x) * 4;
      final c = (rgba[o + 3] * m).round().clamp(0, 255);
      out[o + 3] = c;
      if (c == 0) {
        out[o] = 0;
        out[o + 1] = 0;
        out[o + 2] = 0;
      }
    }
  }
  return out;
}

/// Black-composite frame: a_eff = (A / 255) * m * (opacityQ16 / 65536);
/// each channel encodeBt709(decodeBt709(v) * a_eff); alpha 255.
/// Identity [transform] delegates to the G28 function (byte-identical).
Uint8List composeStillAlphaTransformedMaskBlackComposite({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required List<num> transform,
  required int opacityQ16,
  bool invert = false,
}) {
  _check(rgba, width, height, maskGray, maskWidth, maskHeight, transform);
  if (opacityQ16 < 0 || opacityQ16 > 65536) _refuse();
  if (_isIdentity(transform)) {
    return composeStillAlphaMaskBlackComposite(
      rgba: rgba,
      width: width,
      height: height,
      maskGray: maskGray,
      maskWidth: maskWidth,
      maskHeight: maskHeight,
      opacityQ16: opacityQ16,
      invert: invert,
    );
  }
  final out = Uint8List(rgba.length);
  final opacity = opacityQ16 / 65536;
  final sameSize = maskWidth == width && maskHeight == height;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final m = sameSize
          ? clipMaskCoverageAt(
              maskGray, maskWidth, maskHeight, transform, invert, x, y)
          : clipMaskCoverageScaledAt(maskGray, maskWidth, maskHeight, width,
              height, transform, invert, x, y);
      final o = (y * width + x) * 4;
      final a = rgba[o + 3];
      out[o + 3] = 255;
      if (a == 255 && m == 1 && opacityQ16 == 65536) {
        out[o] = rgba[o];
        out[o + 1] = rgba[o + 1];
        out[o + 2] = rgba[o + 2];
        continue;
      }
      final aEff = (a / 255) * m * opacity;
      for (var ch = 0; ch < 3; ch++) {
        out[o + ch] =
            aEff == 0 ? 0 : encodeBt709(decodeBt709(rgba[o + ch]) * aEff);
      }
    }
  }
  return out;
}
