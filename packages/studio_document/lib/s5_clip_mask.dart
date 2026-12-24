import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'effect_registry.dart';
import 's5_clip_mask_effects.dart';
import 's5_clip_mask_transform.dart';
import 's5_clip_mask_keyframes.dart';
import 's5_clip_mask_transform_effects.dart';
import 's5_video_track_stack.dart';

/// PEC G26: bounded clip-owned `mask` effect (static, identity mask transform,
/// identity/absent crop / transform2d / colorBasic on the same clip).
/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.
final class ClipMaskSpec {
  const ClipMaskSpec({required this.blobHash, required this.invert});

  /// Content hash of the `role: 'mask'` PNG blob.
  final String blobHash;

  /// When true, coverage is `1 - g / 255`.
  final bool invert;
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

/// Returns the admitted clip mask for [clipId], or null when the clip has no
/// mask or its mask is disabled. Out-of-subset masks fail closed.
ClipMaskSpec? clipMaskSpec(Map<String, dynamic> project, String clipId) {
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
  // Same-clip crop / transform2d / colorBasic must be absent, disabled or
  // identity and static: mask applies in source coordinates before them.
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is! Map || e['id'] != id || e['enabled'] == false) continue;
      final type = e['type'];
      if (type != 'crop' && type != 'transform2d' && type != 'colorBasic') {
        continue;
      }
      if ((e['keyframes'] as List).isNotEmpty) _refuse();
      final identity = switch (type) {
        'crop' => identityCrop,
        'transform2d' => identityTransform2d,
        _ => identityColorBasic,
      };
      if (!_isIdentityParams(e['parameters'] as Map, identity)) _refuse();
    }
  }
  return ClipMaskSpec(blobHash: blobHash, invert: params['invert'] as bool);
}

/// True when [effect] is a clip `mask` that [admittedClipEffects] skips: a
/// disabled mask, or one inside the admitted subset. Invalid masks return
/// false so the existing UNSUPPORTED_EDIT_TECHNIQUE path refuses them;
/// REF_NOT_FOUND / RESOURCE_ROLE_MISMATCH propagate.
bool isSkippableClipMask(
  Map<String, dynamic> project,
  Map clip,
  Map effect,
) {
  if (effect['type'] != 'mask') return false;
  final owner = effect['owner'];
  if (owner is! Map || owner['kind'] != 'clip' || owner['id'] != clip['id']) {
    return false;
  }
  if (effect['enabled'] == false) {
    // Still refuse a second mask on the same clip.
    var count = 0;
    for (final id in clip['effectIds'] as List) {
      for (final e in project['effects'] as List) {
        if (e is Map && e['id'] == id && e['type'] == 'mask') count++;
      }
    }
    return count == 1;
  }
  try {
    return clipMaskSpec(project, clip['id'] as String) != null;
  } on StudioException catch (e) {
    if (e.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
      // PEC G34: mask + non-identity static same-clip crop / transform2d /
      // colorBasic is admitted; the shared sampling path applies the mask in
      // source coordinates before those effects.
      try {
        return clipMaskWithSameClipEffectsSpec(
              project,
              clip['id'] as String,
            ) !=
            null;
      } on StudioException catch (e2) {
        if (e2.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
          // PEC G36: mask with non-identity invertible static transform and
          // identity/absent same-clip effects is admitted.
          try {
            return clipMaskTransformSpec(project, clip['id'] as String) != null;
          } on StudioException catch (e3) {
            if (e3.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
              // PEC G38: non-identity invertible static mask transform +
              // non-identity static same-clip crop / transform2d / colorBasic.
              try {
                final id = clip['id'] as String;
                return clipMaskTransformWithSameClipEffectsSpec(project, id) !=
                        null &&
                    clipMaskSameClipEffectsActive(project, id);
              } on StudioException catch (e4) {
                if (e4.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
                  // PEC G49: clip mask with own transform keyframes
                  // (hold / linear) and identity/absent same-clip effects.
                  try {
                    return clipMaskTransformKeyframesSpec(
                          project,
                          clip['id'] as String,
                        ) !=
                        null;
                  } on StudioException catch (e5) {
                    if (e5.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
                      // PEC G50: clip mask with own transform keyframes
                      // (hold / linear) + active static or G13-animated
                      // same-clip crop / transform2d / colorBasic.
                      try {
                        return clipMaskTransformKeyframesWithEffectsSpec(
                              project,
                              clip['id'] as String,
                            ) !=
                            null;
                      } on StudioException catch (e6) {
                        if (e6.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
                          return false;
                        }
                        rethrow;
                      }
                    }
                    rethrow;
                  }
                }
                rethrow;
              }
            }
            rethrow;
          }
        }
        rethrow;
      }
    }
    rethrow;
  }
}

/// Blob hashes referenced by clip-attached `mask` effects (any clip).
Set<String> clipMaskReferencedBlobHashes(Map<String, dynamic> project) {
  final effects = {
    for (final e in project['effects'] as List)
      if (e is Map) e['id']: e,
  };
  final out = <String>{};
  for (final seq in project['sequences'] as List) {
    for (final t in (seq as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if (c is! Map || c['source'] == null) continue;
        for (final id in c['effectIds'] as List) {
          final e = effects[id];
          if (e == null || e['type'] != 'mask') continue;
          final h = (e['parameters'] as Map?)?['blobHash'];
          if (h is String) out.add(h);
        }
      }
    }
  }
  return out;
}

void _checkBuffers(
  Uint8List rgba,
  int width,
  int height,
  Uint8List maskGray,
  int maskWidth,
  int maskHeight,
) {
  if (width < 1 ||
      height < 1 ||
      maskWidth < 1 ||
      maskHeight < 1 ||
      rgba.length != width * height * 4 ||
      maskGray.length != maskWidth * maskHeight) {
    throw const StudioException('PREVIEW_FRAME_INVALID');
  }
}

double _coverage(int g, bool invert) =>
    invert ? 1.0 - g / 255.0 : g / 255.0;

/// PEC G53 (R1 §3.2 A): bilinear + clamp-to-edge sampling of an identity
/// clip mask stretched to frame dimensions ([frameWidth] x [frameHeight]).
/// Half-pixel centers: u = (x + 0.5) * maskWidth / frameWidth - 0.5.
double clipMaskCoverageScaledIdentityAt(
  Uint8List maskGray,
  int maskWidth,
  int maskHeight,
  int frameWidth,
  int frameHeight,
  bool invert,
  int x,
  int y,
) {
  final u = (x + 0.5) * maskWidth / frameWidth - 0.5;
  final v = (y + 0.5) * maskHeight / frameHeight - 0.5;
  final u0 = u.floor();
  final v0 = v.floor();
  final fu = u - u0;
  final fv = v - v0;
  double s(int i, int j) {
    final ci = i < 0 ? 0 : (i >= maskWidth ? maskWidth - 1 : i);
    final cj = j < 0 ? 0 : (j >= maskHeight ? maskHeight - 1 : j);
    return maskGray[cj * maskWidth + ci].toDouble();
  }

  final g = (1.0 - fu) * (1.0 - fv) * s(u0, v0) +
      fu * (1.0 - fv) * s(u0 + 1, v0) +
      (1.0 - fu) * fv * s(u0, v0 + 1) +
      fu * fv * s(u0 + 1, v0 + 1);
  final cov = (g / 255.0).clamp(0.0, 1.0);
  return invert ? 1.0 - cov : cov;
}

/// Coverage frame (straight RGB + geometric coverage C in alpha):
/// `C' = round(C * m)`; RGB unchanged unless `C' == 0`, then RGB cleared.
Uint8List applyClipMaskToCoverageLayer({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required bool invert,
}) {
  _checkBuffers(rgba, width, height, maskGray, maskWidth, maskHeight);
  final out = Uint8List.fromList(rgba);
  if (maskWidth == width && maskHeight == height) {
    for (var i = 0; i < width * height; i++) {
      final g = maskGray[i];
      if ((!invert && g == 255) || (invert && g == 0)) continue;
      final m = _coverage(g, invert);
      final o = i * 4;
      final c = (rgba[o + 3] * m).round().clamp(0, 255);
      out[o + 3] = c;
      if (c == 0) {
        out[o] = 0;
        out[o + 1] = 0;
        out[o + 2] = 0;
      }
    }
    return out;
  }
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final m = clipMaskCoverageScaledIdentityAt(
        maskGray,
        maskWidth,
        maskHeight,
        width,
        height,
        invert,
        x,
        y,
      );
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

/// Black-composite frame (already composited over black, alpha 255):
/// each channel `encodeBt709(decodeBt709(v) * m)` in linear light.
Uint8List applyClipMaskToBlackComposite({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required bool invert,
}) {
  _checkBuffers(rgba, width, height, maskGray, maskWidth, maskHeight);
  final out = Uint8List.fromList(rgba);
  if (maskWidth == width && maskHeight == height) {
    for (var i = 0; i < width * height; i++) {
      final g = maskGray[i];
      if ((!invert && g == 255) || (invert && g == 0)) continue;
      final o = i * 4;
      if ((!invert && g == 0) || (invert && g == 255)) {
        out[o] = 0;
        out[o + 1] = 0;
        out[o + 2] = 0;
        continue;
      }
      final m = _coverage(g, invert);
      for (var ch = 0; ch < 3; ch++) {
        out[o + ch] = encodeBt709(decodeBt709(rgba[o + ch]) * m);
      }
    }
    return out;
  }
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final m = clipMaskCoverageScaledIdentityAt(
        maskGray,
        maskWidth,
        maskHeight,
        width,
        height,
        invert,
        x,
        y,
      );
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

/// PEC G30: scene-linear BT.709 cross dissolve of two black-composited,
/// opaque legs, matching native render_dissolve_frame
/// (studio_media.cpp:644-670): x = mixQ16 / 65536,
/// out = encodeBt709((1 - x) * decodeBt709(L) + x * decodeBt709(R)), alpha 255.
Uint8List composeClipMaskDissolveBlackComposite({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required int mixQ16,
}) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  final expectedBytes = width * height * 4;
  if (left.length != expectedBytes || right.length != expectedBytes) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (mixQ16 < 0 || mixQ16 > 65536) {
    throw const StudioException('DISSOLVE_POINT_INVALID');
  }
  final x = mixQ16 / 65536.0;
  final invX = 1.0 - x;
  final out = Uint8List(expectedBytes);
  for (var i = 0; i < expectedBytes; i += 4) {
    for (var ch = 0; ch < 3; ch++) {
      out[i + ch] = encodeBt709(
        invX * decodeBt709(left[i + ch]) + x * decodeBt709(right[i + ch]),
      );
    }
    out[i + 3] = 255;
  }
  return out;
}

/// PEC G32: composite a straight-encoded BT.709 RGB + 8-bit coverage layer
/// over opaque black in linear light: out = encodeBt709(decodeBt709(rgb) * C/255),
/// alpha 255. C == 255 keeps the byte unchanged; C == 0 yields black.
Uint8List composeCoverageLayerOverBlack({
  required Uint8List rgba,
  required int width,
  required int height,
}) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  final expectedBytes = width * height * 4;
  if (rgba.length != expectedBytes) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  final out = Uint8List(expectedBytes);
  for (var i = 0; i < expectedBytes; i += 4) {
    final c = rgba[i + 3];
    if (c == 255) {
      out[i] = rgba[i];
      out[i + 1] = rgba[i + 1];
      out[i + 2] = rgba[i + 2];
      out[i + 3] = 255;
    } else if (c == 0) {
      out[i + 3] = 255;
    } else {
      final factor = c / 255.0;
      out[i] = encodeBt709(decodeBt709(rgba[i]) * factor);
      out[i + 1] = encodeBt709(decodeBt709(rgba[i + 1]) * factor);
      out[i + 2] = encodeBt709(decodeBt709(rgba[i + 2]) * factor);
      out[i + 3] = 255;
    }
  }
  return out;
}
