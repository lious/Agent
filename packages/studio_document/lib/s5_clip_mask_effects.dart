import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'effect_registry.dart';
import 's5_clip_mask.dart';
import 's5_clip_mask_transform.dart';
import 's5_video_track_stack.dart';

/// PEC G34: G26 clip mask combined with same-clip non-identity static
/// crop / colorBasic / transform2d (outside transition windows). The mask is
/// applied in source coordinates before crop / transform, then the frame is
/// resampled with the native render_opacity_frame math
/// (studio_media.cpp:527-631), with mask coverage in the interpolation weight.
/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

const _identityMaskTransform = <num>[1, 0, 0, 1, 0, 0];
const _maskParameterKeys = {'blobHash', 'transform', 'invert'};

Map? _findClip(Map<String, dynamic> project, String clipId) {
  for (final seq in project['sequences'] as List) {
    for (final t in (seq as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if (c is Map && c['id'] == clipId) return c;
      }
    }
  }
  return null;
}

bool _isIdentityParams(Map p, Map<String, double> identity) {
  if (p.length != identity.length) return false;
  for (final e in identity.entries) {
    final v = p[e.key];
    if (v is! num || v != e.value) return false;
  }
  return true;
}

bool _isSameClipVisual(Object? type) =>
    type == 'crop' || type == 'transform2d' || type == 'colorBasic';

Map<String, double> _identityOf(Object? type) => switch (type) {
  'crop' => identityCrop,
  'transform2d' => identityTransform2d,
  _ => identityColorBasic,
};

/// Same mask validation as [clipMaskSpec], except that non-identity static
/// same-clip crop / transform2d / colorBasic are allowed. Keyframed effects,
/// invalid masks, missing blobs and role mismatches keep their refusal.
/// Returns null when the clip has no mask or its mask is disabled.
ClipMaskSpec? clipMaskWithSameClipEffectsSpec(
  Map<String, dynamic> project,
  String clipId,
) {
  final clip = _findClip(project, clipId);
  if (clip == null) return null;
  final effects = project['effects'] as List;
  final masks = <Map>[];
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is Map && e['id'] == id && e['type'] == 'mask') masks.add(e);
    }
  }
  if (masks.isEmpty) return null;
  if (masks.length > 1) _refuse();
  final m = masks.single;
  if (m['enabled'] == false) return null;
  final owner = m['owner'];
  if (m['pluginVersion'] != '1.0.0' ||
      owner is! Map ||
      owner['kind'] != 'clip' ||
      owner['id'] != clipId ||
      m['extensions'] is! Map ||
      (m['extensions'] as Map).isNotEmpty ||
      m['keyframes'] is! List ||
      (m['keyframes'] as List).isNotEmpty) {
    _refuse();
  }
  final params = m['parameters'];
  if (params is! Map ||
      params.length != _maskParameterKeys.length ||
      !_maskParameterKeys.every(params.containsKey) ||
      params['invert'] is! bool ||
      params['blobHash'] is! String) {
    _refuse();
  }
  final t = params['transform'];
  if (t is! List || t.length != 6) _refuse();
  for (var i = 0; i < 6; i++) {
    final v = t[i];
    if (v is! num || v != _identityMaskTransform[i]) _refuse();
  }
  final blobHash = params['blobHash'] as String;
  Map? blob;
  for (final b in project['blobs'] as List) {
    if (b is Map && b['hash'] == blobHash) {
      blob = b;
      break;
    }
  }
  if (blob == null) throw const StudioException('REF_NOT_FOUND');
  if (blob['role'] != 'mask') {
    throw const StudioException('RESOURCE_ROLE_MISMATCH');
  }
  // PEC G46: same-clip crop / transform2d / colorBasic may be non-identity
  // static or carry G13-admitted hold / linear keyframes. Invalid keyframes
  // preserve their G13 error codes.
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is! Map || e['id'] != id || e['enabled'] == false) continue;
      final type = e['type'];
      if (!_isSameClipVisual(type)) continue;
      final kf = e['keyframes'];
      if (kf is! List) _refuse();
      if (kf.isEmpty) continue;
      if (type == 'transform2d') {
        validatedTransformPoints(e, clip);
      } else {
        validatedRasterPoints(project, e, clip);
      }
    }
  }
  return ClipMaskSpec(blobHash: blobHash, invert: params['invert'] as bool);
}

/// PEC G46: true when an enabled same-clip crop / transform2d / colorBasic
/// carries non-empty keyframes.
bool clipMaskHasAnimatedSameClipEffects(
  Map<String, dynamic> project,
  String clipId,
) {
  final clip = _findClip(project, clipId);
  if (clip == null) return false;
  final effects = project['effects'] as List;
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is! Map || e['id'] != id || e['enabled'] == false) continue;
      if (!_isSameClipVisual(e['type'])) continue;
      final kf = e['keyframes'];
      if (kf is List && kf.isNotEmpty) return true;
    }
  }
  return false;
}

/// True when an enabled same-clip crop / transform2d / colorBasic has
/// non-identity parameters or non-empty keyframes (PEC G46).
bool clipMaskSameClipEffectsActive(
  Map<String, dynamic> project,
  String clipId,
) {
  final clip = _findClip(project, clipId);
  if (clip == null) return false;
  final effects = project['effects'] as List;
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is! Map || e['id'] != id || e['enabled'] == false) continue;
      final type = e['type'];
      if (!_isSameClipVisual(type)) continue;
      final kf = e['keyframes'];
      if (kf is List && kf.isNotEmpty) return true;
      final p = e['parameters'];
      if (p is! Map || !_isIdentityParams(p, _identityOf(type))) return true;
    }
  }
  return false;
}

// native studio_media.cpp keeps the BT.709 LUTs and the OETF in FP32
// (std::array<float,256>, encode(float)); mirror that precision so an
// all-255 mask reproduces the native output.
final Float32List _bt709LinearLut = () {
  final lut = Float32List(256);
  for (var i = 0; i < 256; i++) {
    lut[i] = decodeBt709(i);
  }
  return lut;
}();

final Float32List _f32 = Float32List(1);
double _f(double v) {
  _f32[0] = v;
  return _f32[0];
}

/// BT.709 OETF evaluated in FP32 like native encode(float).
int _encodeNative(double linear) {
  var l = _f(linear);
  if (l < 0.0) l = 0.0;
  if (l > 1.0) l = 1.0;
  final v = l < _f(0.018)
      ? _f(4.5 * l)
      : _f(_f(1.099 * _f(math.pow(l, 0.45).toDouble())) - 0.099);
  return (v * 255.0).round().clamp(0, 255);
}

/// Resamples the pre-effect source frame [sourceRgba] (straight BT.709 RGB,
/// alpha 255) with the source-coordinate mask [maskGray] applied before crop
/// and transform2d, then colorBasic, matching native render_opacity_frame.
///
/// [layerCoverage] true: straight RGB + coverage alpha (opacity applied once
/// when stacking). false: composited over black with [opacityQ16], alpha 255.
Uint8List resampleMaskedSourceWithEffects({
  required Uint8List sourceRgba,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required bool invert,
  required int width,
  required int height,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
  int opacityQ16 = 65536,
  bool layerCoverage = true,
  List<num>? maskTransform,
}) {
  // PEC G38: optional non-null mask transform; null keeps the G34 / G35 path
  // byte-identical.
  if (maskTransform != null) {
    if (maskTransform.length != 6) _refuse();
    for (final v in maskTransform) {
      if (!v.toDouble().isFinite) _refuse();
    }
    final det = maskTransform[0].toDouble() * maskTransform[3].toDouble() -
        maskTransform[1].toDouble() * maskTransform[2].toDouble();
    if (!det.isFinite || det.abs() <= 1e-12) _refuse();
  }
  if (width < 1 ||
      height < 1 ||
      maskWidth < 1 ||
      maskHeight < 1 ||
      sourceRgba.length != width * height * 4 ||
      maskGray.length != maskWidth * maskHeight) {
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

  // native: transformed = !matrix_identity(); raster branch when
  // !raster_identity().
  final transformed = tx != 0.0 ||
      ty != 0.0 ||
      sx != 1.0 ||
      sy != 1.0 ||
      deg.remainder(360.0) != 0.0;
  final rasterBranch = left != 0.0 ||
      top != 0.0 ||
      right != 1.0 ||
      bottom != 1.0 ||
      exposureStops != 0.0 ||
      contrast != 1.0 ||
      saturation != 1.0;
  final hasCrop =
      left != 0.0 || top != 0.0 || right != 1.0 || bottom != 1.0;
  final hasColor =
      exposureStops != 0.0 || contrast != 1.0 || saturation != 1.0;

  final out = Uint8List(width * height * 4);
  final sameMaskSize = maskWidth == width && maskHeight == height;
  var maskTfIdentity = maskTransform == null;
  if (maskTransform != null) {
    maskTfIdentity = true;
    for (var i = 0; i < 6; i++) {
      if (maskTransform[i] != _identityMaskTransform[i]) {
        maskTfIdentity = false;
        break;
      }
    }
  }

  double maskAt(int px, int py) {
    if (sameMaskSize) {
      if (maskTransform != null) {
        return clipMaskCoverageAt(
            maskGray, maskWidth, maskHeight, maskTransform, invert, px, py);
      }
      final g = maskGray[py * width + px];
      return invert ? 1.0 - g / 255.0 : g / 255.0;
    }
    if (maskTransform != null && !maskTfIdentity) {
      return clipMaskCoverageScaledAt(maskGray, maskWidth, maskHeight, width,
          height, maskTransform, invert, px, py);
    }
    return clipMaskCoverageScaledIdentityAt(
        maskGray, maskWidth, maskHeight, width, height, invert, px, py);
  }

  // Geometry and colour identity: G26-equivalent per-pixel mask.
  if (!transformed && !rasterBranch) {
    for (var i = 0; i < width * height; i++) {
      final o = i * 4;
      final m = sameMaskSize
          ? (maskTransform != null
              ? clipMaskCoverageAt(maskGray, maskWidth, maskHeight,
                  maskTransform, invert, i % width, i ~/ width)
              : (invert ? 1.0 - maskGray[i] / 255.0 : maskGray[i] / 255.0))
          : maskAt(i % width, i ~/ width);
      if (layerCoverage) {
        final c = (255.0 * m).round().clamp(0, 255);
        if (c == 0) continue;
        out[o] = sourceRgba[o];
        out[o + 1] = sourceRgba[o + 1];
        out[o + 2] = sourceRgba[o + 2];
        out[o + 3] = c;
      } else {
        final f = m * (opacityQ16 / 65536.0);
        out[o] = _encodeNative(decodeBt709(sourceRgba[o]) * f);
        out[o + 1] = _encodeNative(decodeBt709(sourceRgba[o + 1]) * f);
        out[o + 2] = _encodeNative(decodeBt709(sourceRgba[o + 2]) * f);
        out[o + 3] = 255;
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
  final opacity = opacityQ16 / 65536.0;

  double cropCoverage(int px, int py) {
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
          if (py < 0 || py >= height) continue;
          for (var i = 0; i < 2; i++) {
            final wx = i == 1 ? fx : 1.0 - fx;
            if (wx == 0.0) continue;
            final px = ix + i;
            if (px < 0 || px >= width) continue;
            final cov = rasterBranch ? cropCoverage(px, py) : 1.0;
            if (cov == 0.0) continue;
            final m = maskAt(px, py);
            if (m == 0.0) continue;
            final w = cov * m * wx * wy;
            alphaAcc += w;
            final srcOff = (py * width + px) * 4;
            rAcc += _bt709LinearLut[sourceRgba[srcOff]] * w;
            gAcc += _bt709LinearLut[sourceRgba[srcOff + 1]] * w;
            bAcc += _bt709LinearLut[sourceRgba[srcOff + 2]] * w;
          }
        }
      }

      final at = (y * width + x) * 4;
      if (alphaAcc > 0.0) {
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
        if (layerCoverage) {
          final cAlpha = (alphaAcc * 255.0).round().clamp(0, 255);
          if (cAlpha == 0) continue;
          out[at] = _encodeNative(r);
          out[at + 1] = _encodeNative(g);
          out[at + 2] = _encodeNative(b);
          out[at + 3] = cAlpha;
        } else {
          final f = alphaAcc * opacity;
          out[at] = _encodeNative(r * f);
          out[at + 1] = _encodeNative(g * f);
          out[at + 2] = _encodeNative(b * f);
          out[at + 3] = 255;
        }
      } else if (!layerCoverage) {
        out[at + 3] = 255;
      }
    }
  }
  return out;
}
