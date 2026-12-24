import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'effect_registry.dart';
import 's5_clip_mask.dart';
import 's5_video_track_stack.dart';

/// PEC G36: clip-owned mask whose own transform is non-identity, invertible,
/// static, with same-clip crop / transform2d / colorBasic absent, disabled or
/// identity and static. The transform is a Canvas/SVG [a, b, c, d, e, f]
/// pixel affine matrix mapping mask pixel coordinates to source frame pixel
/// coordinates: x' = a*x + c*y + e, y' = b*x + d*y + f.
/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.
final class ClipMaskTransformSpec {
  const ClipMaskTransformSpec({
    required this.blobHash,
    required this.invert,
    required this.transform,
  });

  /// Content hash of the role: 'mask' PNG blob.
  final String blobHash;

  /// When true, coverage is 1 - m.
  final bool invert;

  /// Non-identity invertible [a, b, c, d, e, f] matrix.
  final List<double> transform;
}

const _identityMaskTransform = <num>[1, 0, 0, 1, 0, 0];
const _maskParameterKeys = {'blobHash', 'transform', 'invert'};

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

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

/// Returns the admitted non-identity-transform clip mask for [clipId], or
/// null when the clip has no mask, its mask is disabled, or the mask
/// transform is identity (G26 handles that). Out-of-subset masks fail closed.
ClipMaskTransformSpec? clipMaskTransformSpec(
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
  final matrix = <double>[];
  var identity = true;
  for (var i = 0; i < 6; i++) {
    final v = t[i];
    if (v is! num || !v.isFinite) _refuse();
    if (v != _identityMaskTransform[i]) identity = false;
    matrix.add(v.toDouble());
  }
  if (identity) return null;
  final det = matrix[0] * matrix[3] - matrix[1] * matrix[2];
  if (!det.isFinite || det.abs() <= 1e-12) _refuse();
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
  // Same-clip crop / transform2d / colorBasic must be absent, disabled or
  // identity and static (G36 v1 excludes non-identity same-clip effects).
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is! Map || e['id'] != id || e['enabled'] == false) continue;
      final type = e['type'];
      if (type != 'crop' && type != 'transform2d' && type != 'colorBasic') {
        continue;
      }
      final kf = e['keyframes'];
      if (kf is List && kf.isNotEmpty) _refuse();
      final p = e['parameters'];
      if (p is! Map) _refuse();
      final ident = switch (type) {
        'crop' => identityCrop,
        'transform2d' => identityTransform2d,
        _ => identityColorBasic,
      };
      if (!_isIdentityParams(p, ident)) _refuse();
    }
  }
  return ClipMaskTransformSpec(
    blobHash: blobHash,
    invert: params['invert'] as bool,
    transform: List<double>.unmodifiable(matrix),
  );
}

void _checkBuffers(
  Uint8List rgba,
  int width,
  int height,
  Uint8List maskGray,
  int maskWidth,
  int maskHeight,
  List<num> transform,
) {
  if (width < 1 ||
      height < 1 ||
      maskWidth < 1 ||
      maskHeight < 1 ||
      rgba.length != width * height * 4 ||
      maskGray.length != maskWidth * maskHeight ||
      transform.length != 6) {
    _refuse();
  }
}

/// Coverage of source pixel ([x], [y]) under mask [transform]: the source
/// pixel centre (x + 0.5, y + 0.5) is inverse-mapped into mask coordinates,
/// shifted by -0.5 to continuous mask indices and sampled bilinearly
/// (neighbours outside the mask count as 0). [invert] returns 1 - m.
double clipMaskCoverageAt(
  Uint8List maskGray,
  int maskWidth,
  int maskHeight,
  List<num> transform,
  bool invert,
  int x,
  int y,
) {
  final a = transform[0].toDouble();
  final b = transform[1].toDouble();
  final c = transform[2].toDouble();
  final d = transform[3].toDouble();
  final e = transform[4].toDouble();
  final f = transform[5].toDouble();
  final det = a * d - b * c;
  final xp = x + 0.5, yp = y + 0.5;
  final mx = (d * (xp - e) - c * (yp - f)) / det;
  final my = (-b * (xp - e) + a * (yp - f)) / det;
  final u = mx - 0.5, v = my - 0.5;
  final u0 = u.floor(), v0 = v.floor();
  final fu = u - u0, fv = v - v0;
  double s(int i, int j) => (i < 0 || j < 0 || i >= maskWidth || j >= maskHeight)
      ? 0.0
      : maskGray[j * maskWidth + i].toDouble();
  final g = (1 - fu) * (1 - fv) * s(u0, v0) +
      fu * (1 - fv) * s(u0 + 1, v0) +
      (1 - fu) * fv * s(u0, v0 + 1) +
      fu * fv * s(u0 + 1, v0 + 1);
  final cov = (g / 255.0).clamp(0.0, 1.0);
  return invert ? 1.0 - cov : cov;
}

/// PEC G53 (R1 §3.2 B): coverage of source pixel ([x], [y]) under non-identity
/// mask [transform] when mask dimensions ([maskWidth] x [maskHeight]) differ
/// from frame dimensions ([frameWidth] x [frameHeight]). Inverse-maps pixel
/// centre (x + 0.5, y + 0.5) by T^-1 first, then scales to mask indices and
/// samples bilinearly (out-of-bounds neighbours = 0).
double clipMaskCoverageScaledAt(
  Uint8List maskGray,
  int maskWidth,
  int maskHeight,
  int frameWidth,
  int frameHeight,
  List<num> transform,
  bool invert,
  int x,
  int y,
) {
  final a = transform[0].toDouble();
  final b = transform[1].toDouble();
  final c = transform[2].toDouble();
  final d = transform[3].toDouble();
  final e = transform[4].toDouble();
  final f = transform[5].toDouble();
  final det = a * d - b * c;
  final xp = x + 0.5, yp = y + 0.5;
  final mx = (d * (xp - e) - c * (yp - f)) / det;
  final my = (-b * (xp - e) + a * (yp - f)) / det;
  final u = mx * maskWidth / frameWidth - 0.5;
  final v = my * maskHeight / frameHeight - 0.5;
  final u0 = u.floor(), v0 = v.floor();
  final fu = u - u0, fv = v - v0;
  double s(int i, int j) =>
      (i < 0 || j < 0 || i >= maskWidth || j >= maskHeight)
          ? 0.0
          : maskGray[j * maskWidth + i].toDouble();
  final g = (1 - fu) * (1 - fv) * s(u0, v0) +
      fu * (1 - fv) * s(u0 + 1, v0) +
      (1 - fu) * fv * s(u0, v0 + 1) +
      fu * fv * s(u0 + 1, v0 + 1);
  final cov = (g / 255.0).clamp(0.0, 1.0);
  return invert ? 1.0 - cov : cov;
}

bool _isIdentityMatrix(List<num> t) {
  if (t.length != 6) return false;
  for (var i = 0; i < 6; i++) {
    if (t[i] != _identityMaskTransform[i]) return false;
  }
  return true;
}

/// Coverage frame: C' = round(C * m); RGB unchanged unless C' == 0,
/// then RGB cleared. Identity [transform] delegates to the G26 function so
/// the result is byte-identical.
Uint8List applyTransformedClipMaskToCoverageLayer({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required List<num> transform,
  required bool invert,
}) {
  _checkBuffers(rgba, width, height, maskGray, maskWidth, maskHeight, transform);
  if (_isIdentityMatrix(transform)) {
    return applyClipMaskToCoverageLayer(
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
      if (m == 1.0) continue;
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

/// Black-composite frame: each channel encodeBt709(decodeBt709(v) * m) in
/// linear light (G26 black-composite convention, no YUV round trip).
Uint8List applyTransformedClipMaskToBlackComposite({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required List<num> transform,
  required bool invert,
}) {
  _checkBuffers(rgba, width, height, maskGray, maskWidth, maskHeight, transform);
  if (_isIdentityMatrix(transform)) {
    return applyClipMaskToBlackComposite(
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
      if (m == 1.0) continue;
      final o = (y * width + x) * 4;
      if (m == 0.0) {
        out[o] = 0;
        out[o + 1] = 0;
        out[o + 2] = 0;
        continue;
      }
      for (var ch = 0; ch < 3; ch++) {
        out[o + ch] = encodeBt709(decodeBt709(rgba[o + ch]) * m);
      }
    }
  }
  return out;
}
