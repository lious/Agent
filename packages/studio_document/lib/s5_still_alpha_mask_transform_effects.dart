import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 's5_clip_mask_transform.dart';
import 's5_still_alpha_mask_effects.dart';
import 's5_still_alpha_mask_transform.dart';
import 's5_video_track_stack.dart';

/// PEC G42: transparent still (G27 / G29 / G31 decode subset) combined with a
/// non-identity, invertible, static mask.transform (G36 Canvas/SVG
/// [a, b, c, d, e, f] pixel affine matrix) and non-identity static same-clip
/// crop / transform2d / colorBasic (outside transition windows).
/// Pure Dart, Web-safe: no dart:io / dart:ffi / dart:html / package:flutter.

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

final Float64List _bt709LinearLut = () {
  final lut = Float64List(256);
  for (var i = 0; i < 256; i++) {
    lut[i] = decodeBt709(i);
  }
  return lut;
}();

bool _isIdentityMaskTransform(List<num> t) {
  const id = <num>[1, 0, 0, 1, 0, 0];
  for (var i = 0; i < 6; i++) {
    if (t[i] != id[i]) return false;
  }
  return true;
}

void _checkMaskTransform(List<num> t) {
  if (t.length != 6) _refuse();
  for (var i = 0; i < 6; i++) {
    if (!t[i].isFinite) _refuse();
  }
  final a = t[0].toDouble();
  final b = t[1].toDouble();
  final c = t[2].toDouble();
  final d = t[3].toDouble();
  final det = a * d - b * c;
  if (!det.isFinite || det.abs() <= 1e-12) _refuse();
}

/// Coverage output: straight BT.709 RGB + coverage C in 0..255 (C == 0 clears
/// RGB). Still self-alpha A and inverse-mapped bilinear mask coverage m
/// ([clipMaskCoverageAt]) are multiplied in source coordinates before crop /
/// transform2d premultiplied BT.709 resampling, followed by colorBasic.
///
/// Degenerations:
/// - Identity [maskTransform] delegates to [resampleStillAlphaMaskWithEffects]
///   (G35, byte-for-byte identical).
/// - Identity geometry & colour delegates to
///   [composeStillAlphaTransformedMaskCoverageLayer] (G40, byte-for-byte
///   identical).
/// - Clip opacity is not applied here (applied once later).
Uint8List resampleStillAlphaTransformedMaskWithEffects({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required List<num> maskTransform,
  bool invert = false,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
}) {
  if (width < 1 || height < 1 || rgba.length != width * height * 4) _refuse();
  if (maskWidth < 1 ||
      maskHeight < 1 ||
      maskGray.length != maskWidth * maskHeight) {
    _refuse();
  }
  _checkMaskTransform(maskTransform);

  if (_isIdentityMaskTransform(maskTransform)) {
    return resampleStillAlphaMaskWithEffects(
      rgba: rgba,
      width: width,
      height: height,
      maskGray: maskGray,
      maskWidth: maskWidth,
      maskHeight: maskHeight,
      invert: invert,
      transform2d: transform2d,
      rasterEffects: rasterEffects,
    );
  }

  final tx = transform2d?['translateX'] ?? 0.0;
  final ty = transform2d?['translateY'] ?? 0.0;
  final sx = transform2d?['scaleX'] ?? 1.0;
  final sy = transform2d?['scaleY'] ?? 1.0;
  final deg = transform2d?['rotationDeg'] ?? 0.0;
  final anchorX = transform2d?['anchorX'] ?? 0.5;
  final anchorY = transform2d?['anchorY'] ?? 0.5;
  if (!tx.isFinite ||
      !ty.isFinite ||
      !sx.isFinite ||
      !sy.isFinite ||
      !deg.isFinite ||
      !anchorX.isFinite ||
      !anchorY.isFinite ||
      sx <= 0.0 ||
      sy <= 0.0) {
    _refuse();
  }

  final crop = rasterEffects?['crop'];
  final left = crop?['left'] ?? 0.0;
  final top = crop?['top'] ?? 0.0;
  final right = crop?['right'] ?? 1.0;
  final bottom = crop?['bottom'] ?? 1.0;
  if (!left.isFinite ||
      !top.isFinite ||
      !right.isFinite ||
      !bottom.isFinite ||
      left < 0.0 ||
      top < 0.0 ||
      right > 1.0 ||
      bottom > 1.0 ||
      left >= right ||
      top >= bottom) {
    _refuse();
  }

  final colorBasic = rasterEffects?['colorBasic'];
  final exposureStops = colorBasic?['exposureStops'] ?? 0.0;
  final contrast = colorBasic?['contrast'] ?? 1.0;
  final saturation = colorBasic?['saturation'] ?? 1.0;
  if (!exposureStops.isFinite || !contrast.isFinite || !saturation.isFinite) {
    _refuse();
  }

  final transformed =
      tx != 0.0 || ty != 0.0 || sx != 1.0 || sy != 1.0 || deg != 0.0;
  final hasCrop = left != 0.0 || top != 0.0 || right != 1.0 || bottom != 1.0;
  final hasColor =
      exposureStops != 0.0 || contrast != 1.0 || saturation != 1.0;

  if (!transformed && !hasCrop && !hasColor) {
    return composeStillAlphaTransformedMaskCoverageLayer(
      rgba: rgba,
      width: width,
      height: height,
      maskGray: maskGray,
      maskWidth: maskWidth,
      maskHeight: maskHeight,
      transform: maskTransform,
      invert: invert,
    );
  }

  final out = Uint8List(width * height * 4);
  final sameMaskSize = maskWidth == width && maskHeight == height;
  final angle = deg.remainder(360.0) * math.pi / 180.0;
  final cosine = math.cos(angle);
  final sine = math.sin(angle);
  final ax = anchorX * width;
  final ay = anchorY * height;
  final cropLeftPx = left * width;
  final cropRightPx = right * width;
  final cropTopPx = top * height;
  final cropBottomPx = bottom * height;
  final exposure = hasColor ? math.pow(2.0, exposureStops).toDouble() : 1.0;

  double coverage(int px, int py) {
    if (px < 0 || py < 0 || px >= width || py >= height) return 0.0;
    if (!hasCrop) return 1.0;
    final cx = math.max(
      0.0,
      math.min(px + 1.0, cropRightPx) - math.max(px.toDouble(), cropLeftPx),
    );
    if (cx == 0.0) return 0.0;
    final cy = math.max(
      0.0,
      math.min(py + 1.0, cropBottomPx) - math.max(py.toDouble(), cropTopPx),
    );
    return cx * cy;
  }

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final double u;
      final double v;
      if (transformed) {
        final dx = x + 0.5 - tx - ax;
        final dy = y + 0.5 - ty - ay;
        u = (cosine * dx + sine * dy) / sx + ax - 0.5;
        v = (-sine * dx + cosine * dy) / sy + ay - 0.5;
      } else {
        u = x.toDouble();
        v = y.toDouble();
      }

      var rAcc = 0.0;
      var gAcc = 0.0;
      var bAcc = 0.0;
      var alphaAcc = 0.0;

      if (u > -1.0 && v > -1.0 && u < width && v < height) {
        final ix = u.floor();
        final iy = v.floor();
        final fx = u - ix;
        final fy = v - iy;
        for (var j = 0; j < 2; j++) {
          final wy = j == 1 ? fy : 1.0 - fy;
          if (wy == 0.0) continue;
          final py = iy + j;
          for (var i = 0; i < 2; i++) {
            final wx = i == 1 ? fx : 1.0 - fx;
            if (wx == 0.0) continue;
            final px = ix + i;
            final cov = coverage(px, py);
            if (cov == 0.0) continue;
            final srcOff = (py * width + px) * 4;
            final srcA = rgba[srcOff + 3];
            if (srcA == 0) continue;
            final m = sameMaskSize
                ? clipMaskCoverageAt(
                    maskGray,
                    maskWidth,
                    maskHeight,
                    maskTransform,
                    invert,
                    px,
                    py,
                  )
                : clipMaskCoverageScaledAt(
                    maskGray,
                    maskWidth,
                    maskHeight,
                    width,
                    height,
                    maskTransform,
                    invert,
                    px,
                    py,
                  );
            if (m == 0.0) continue;
            final w = cov * wx * wy * (srcA / 255.0) * m;
            alphaAcc += w;
            rAcc += _bt709LinearLut[rgba[srcOff]] * w;
            gAcc += _bt709LinearLut[rgba[srcOff + 1]] * w;
            bAcc += _bt709LinearLut[rgba[srcOff + 2]] * w;
          }
        }
      }

      if (alphaAcc > 0.0) {
        final cAlpha = (alphaAcc * 255.0).round().clamp(0, 255);
        if (cAlpha == 0) continue;
        var r = rAcc / alphaAcc;
        var g = gAcc / alphaAcc;
        var b = bAcc / alphaAcc;
        if (hasColor) {
          r = (r * exposure - 0.18) * contrast + 0.18;
          g = (g * exposure - 0.18) * contrast + 0.18;
          b = (b * exposure - 0.18) * contrast + 0.18;
          final luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
          r = luma + saturation * (r - luma);
          g = luma + saturation * (g - luma);
          b = luma + saturation * (b - luma);
        }
        final at = (y * width + x) * 4;
        out[at] = encodeBt709(r);
        out[at + 1] = encodeBt709(g);
        out[at + 2] = encodeBt709(b);
        out[at + 3] = cAlpha;
      }
    }
  }
  return out;
}
