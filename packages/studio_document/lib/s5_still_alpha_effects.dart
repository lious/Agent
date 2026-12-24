import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 's5_clip_mask.dart';
import 's5_video_track_stack.dart';

/// PEC G33: still-image self alpha with non-identity crop / colorBasic /
/// transform2d (bounded subset: image asset, at least one non-identity
/// transform2d or rasterEffects at sample time, not in a transition window,
/// no G26 clip mask).
/// Pure Dart, Web-safe: no platform IO, FFI or Flutter imports.

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

Map? _assetById(Map<String, dynamic> project, String assetId) {
  for (final a in project['assets'] as List) {
    if (a is Map && a['id'] == assetId) return a;
  }
  return null;
}

/// True when the sampled clip may take the G33 still-alpha-with-effects path.
/// PNG header subset checks (colour type, bit depth, interlace, even size,
/// transparency, canvas-size match) are performed by the SDK decoder; this
/// predicate covers document-level facts only (§3.1 items 1-4).
bool stillImageAlphaEffectsEligible({
  required Map<String, dynamic> project,
  required String clipId,
  required String assetId,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
  bool inTransitionWindow = false,
}) {
  final asset = _assetById(project, assetId);
  if (asset == null || asset['kind'] != 'image') return false;
  if (transform2d == null && rasterEffects == null) return false;
  if (inTransitionWindow) return false;
  if (clipMaskSpec(project, clipId) != null) return false;
  return true;
}

final Float64List _bt709LinearLut = () {
  final lut = Float64List(256);
  for (var i = 0; i < 256; i++) {
    lut[i] = decodeBt709(i);
  }
  return lut;
}();

/// Pure-Dart premultiplied BT.709 scene-linear resampling of straight [rgba]
/// with crop, transform2d, and colorBasic (aligned with native
/// render_opacity_frame in studio_media.cpp:536-614, incorporating source
/// alpha into the interpolation weight).
///
/// Output is straight BT.709-encoded RGB + coverage alpha C in 0..255;
/// pixels with C == 0 have RGB cleared to 0.
///
/// PEC G35: when [maskGray] is non-null (mask size must equal the frame),
/// each source sample weight is additionally multiplied by the mask coverage
/// m = g / 255 (1 - g / 255 when [invert]) in source coordinates. When
/// [maskGray] is null the result is identical to G33.
Uint8List resampleStillAlphaWithEffects({
  required Uint8List rgba,
  required int width,
  required int height,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
  Uint8List? maskGray,
  int? maskWidth,
  int? maskHeight,
  bool invert = false,
}) {
  if (width < 1 || height < 1 || rgba.length != width * height * 4) _refuse();
  // PEC G35 / G53: optional source-coordinate mask; null keeps G33 unchanged.
  if (maskGray != null &&
      (maskWidth == null ||
          maskHeight == null ||
          maskWidth < 1 ||
          maskHeight < 1 ||
          maskGray.length != maskWidth * maskHeight)) {
    _refuse();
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

  final out = Uint8List(width * height * 4);
  final sameMaskSize =
      maskGray == null || (maskWidth == width && maskHeight == height);
  if (!transformed && !hasCrop && !hasColor) {
    if (sameMaskSize) {
      for (var i = 0; i < width * height; i++) {
        final o = i * 4;
        final a = rgba[o + 3];
        if (a == 0) continue;
        // PEC G35: identity geometry -> G28 C' = round(A * m).
        final c = maskGray == null
            ? a
            : invert
                ? (a * (255 - maskGray[i]) / 255).round()
                : (a * maskGray[i] / 255).round();
        if (c == 0) continue;
        out[o] = rgba[o];
        out[o + 1] = rgba[o + 1];
        out[o + 2] = rgba[o + 2];
        out[o + 3] = c;
      }
      return out;
    }
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final o = (y * width + x) * 4;
        final a = rgba[o + 3];
        if (a == 0) continue;
        final m = clipMaskCoverageScaledIdentityAt(
          maskGray,
          maskWidth!,
          maskHeight!,
          width,
          height,
          invert,
          x,
          y,
        );
        final c = (a * m).round().clamp(0, 255);
        if (c == 0) continue;
        out[o] = rgba[o];
        out[o + 1] = rgba[o + 1];
        out[o + 2] = rgba[o + 2];
        out[o + 3] = c;
      }
    }
    return out;
  }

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
            var w = cov * wx * wy * (srcA / 255.0);
            if (maskGray != null) {
              // PEC G35 / G53: source-coordinate mask coverage in the weight.
              final double m;
              if (sameMaskSize) {
                final g = maskGray[py * width + px];
                m = invert ? 1.0 - g / 255.0 : g / 255.0;
              } else {
                m = clipMaskCoverageScaledIdentityAt(
                  maskGray,
                  maskWidth!,
                  maskHeight!,
                  width,
                  height,
                  invert,
                  px,
                  py,
                );
              }
              if (m == 0.0) continue;
              w *= m;
            }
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
