import 'package:studio_contracts/studio_contracts.dart';

import 'effect_registry.dart';
import 's5_clip_mask_effects.dart';

/// PEC G38: clip-owned mask whose own transform is non-identity, invertible
/// and static, combined with non-identity static same-clip crop /
/// transform2d / colorBasic (outside transition windows). The mask transform
/// is the G36 Canvas/SVG [a, b, c, d, e, f] pixel affine matrix mapping mask
/// pixel coordinates to source frame pixel coordinates.
/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.
final class ClipMaskTransformEffectsSpec {
  const ClipMaskTransformEffectsSpec({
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

bool _isSameClipVisual(Object? type) =>
    type == 'crop' || type == 'transform2d' || type == 'colorBasic';

/// Returns the admitted non-identity-transform clip mask for [clipId], or
/// null when the clip has no mask, its mask is disabled, or the mask
/// transform is identity (G26 / G34 handle that). Same mask validation as
/// [clipMaskTransformSpec]; same-clip crop / transform2d / colorBasic may be
/// non-identity but must be static. Callers that need the G38 rendering path
/// additionally require [clipMaskSameClipEffectsActive].
ClipMaskTransformEffectsSpec? clipMaskTransformWithSameClipEffectsSpec(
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
  // PEC G47: same-clip crop / transform2d / colorBasic may be non-identity
  // static or carry G13-admitted hold / linear keyframes (same validation as
  // G46). Invalid keyframes preserve their G13 error codes. The mask's own
  // keyframes stay refused above.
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
  return ClipMaskTransformEffectsSpec(
    blobHash: blobHash,
    invert: params['invert'] as bool,
    transform: List<double>.unmodifiable(matrix),
  );
}
