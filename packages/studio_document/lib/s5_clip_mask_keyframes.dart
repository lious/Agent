import 'package:studio_contracts/studio_contracts.dart';

import 'effect_registry.dart';
import 's5_clip_mask_effects.dart';
import 'time.dart';

/// PEC G49: single keyframe on a clip-owned mask's `transform` parameter
/// (6-element Canvas/SVG pixel affine matrix [a, b, c, d, e, f]).
/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.
final class ClipMaskTransformKeyframe {
  const ClipMaskTransformKeyframe({
    required this.localTime,
    required this.value,
    required this.interpolation,
  });

  /// Clip-local project time in [0, clip.timelineRange.duration].
  final Q localTime;

  /// Non-singular 6-element [a, b, c, d, e, f] affine matrix.
  final List<double> value;

  /// Either 'hold' or 'linear'.
  final String interpolation;
}

/// PEC G49: clip-owned mask whose own `keyframes` are non-empty and all target
/// `param == 'transform'` (6-element finite numeric array, hold / linear,
/// easing == null), with every keyframe and every delivery frame in the clip's
/// range non-singular (|det| > 1e-12), and same-clip crop / transform2d /
/// colorBasic absent, disabled or identity and static.
/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.
final class ClipMaskKeyframesSpec {
  const ClipMaskKeyframesSpec({
    required this.blobHash,
    required this.invert,
    required this.baseTransform,
    required this.keyframes,
  });

  /// Content hash of the `role: 'mask'` PNG blob.
  final String blobHash;

  /// Static invert flag: when true, coverage is `1 - m`.
  final bool invert;

  /// Static `parameters.transform` [a, b, c, d, e, f].
  final List<double> baseTransform;

  /// Keyframes sorted by ascending [ClipMaskTransformKeyframe.localTime].
  final List<ClipMaskTransformKeyframe> keyframes;
}

const _maskParameterKeys = {'blobHash', 'transform', 'invert'};

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

({Map clip, Map seq})? _findClipAndSeq(
  Map<String, dynamic> project,
  String clipId,
) {
  for (final seq in project['sequences'] as List) {
    if (seq is! Map) continue;
    for (final t in seq['tracks'] as List) {
      if (t is! Map) continue;
      for (final c in t['items'] as List) {
        if (c is Map && c['id'] == clipId) return (clip: c, seq: seq);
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

List<double> _parseNonSingularMatrix(dynamic raw) {
  if (raw is! List || raw.length != 6) _refuse();
  final matrix = <double>[];
  for (var i = 0; i < 6; i++) {
    final v = raw[i];
    if (v is! num || !v.isFinite) _refuse();
    matrix.add(v.toDouble());
  }
  final det = matrix[0] * matrix[3] - matrix[1] * matrix[2];
  if (!det.isFinite || det.abs() <= 1e-12) _refuse();
  return List<double>.unmodifiable(matrix);
}

/// True when [transform] is the exact 6-element identity matrix
/// `[1, 0, 0, 1, 0, 0]`.
bool isIdentityMaskTransform(List<double> transform) =>
    transform.length == 6 &&
    transform[0] == 1.0 &&
    transform[1] == 0.0 &&
    transform[2] == 0.0 &&
    transform[3] == 1.0 &&
    transform[4] == 0.0 &&
    transform[5] == 0.0;

/// Returns the admitted transform-keyframed clip mask for [clipId], or null
/// when the clip has no mask, its mask is disabled, or its mask has no
/// keyframes (static masks are handled by G26 / G34 / G36 / G38).
/// Out-of-subset masks fail closed.
ClipMaskKeyframesSpec? clipMaskTransformKeyframesSpec(
  Map<String, dynamic> project,
  String clipId,
) {
  final found = _findClipAndSeq(project, clipId);
  if (found == null) return null;
  final clip = found.clip;
  final seq = found.seq;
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
  final rawKeyframes = m['keyframes'];
  if (rawKeyframes is! List) _refuse();
  if (rawKeyframes.isEmpty) return null;
  final owner = m['owner'];
  if (m['pluginVersion'] != '1.0.0' ||
      owner is! Map ||
      owner['kind'] != 'clip' ||
      owner['id'] != clipId ||
      m['extensions'] is! Map ||
      (m['extensions'] as Map).isNotEmpty) {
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
  final baseTransform = _parseNonSingularMatrix(params['transform']);
  final duration = Q.fromJson(clip['timelineRange']['duration']);
  final seen = <String>{};
  final parsed = <ClipMaskTransformKeyframe>[];
  for (final k in rawKeyframes) {
    if (k is! Map) _refuse();
    if (k['param'] != 'transform') _refuse();
    if (k['easing'] != null) _refuse();
    final interp = k['interpolation'];
    if (interp != 'hold' && interp != 'linear') _refuse();
    final localTime = Q.fromJson(k['localTime']);
    if (localTime < Q.of(0) || localTime > duration) {
      throw const StudioException('KEYFRAME_OUT_OF_RANGE');
    }
    if (!seen.add('transform:${localTime.toJson()}')) {
      throw const StudioException('DUPLICATE_KEYFRAME');
    }
    final value = _parseNonSingularMatrix(k['value']);
    parsed.add(
      ClipMaskTransformKeyframe(
        localTime: localTime,
        value: value,
        interpolation: interp as String,
      ),
    );
  }
  parsed.sort((a, b) => a.localTime.compareTo(b.localTime));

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
  // identity and static (G49 excludes non-identity or animated same-clip effects).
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

  final spec = ClipMaskKeyframesSpec(
    blobHash: blobHash,
    invert: params['invert'] as bool,
    baseTransform: baseTransform,
    keyframes: List<ClipMaskTransformKeyframe>.unmodifiable(parsed),
  );

  // Whole-range delivery-frame singularity check (G49 §2.2 & §8 Q5): if any
  // delivery frame overlapping this clip evaluates to a singular matrix
  // (|det| <= 1e-12), fail closed for the entire clip so preview and export
  // cannot diverge across frames.
  final fr = seq['frameRate'];
  if (fr is Map && fr['n'] is int && fr['d'] is int) {
    final fps = FrameRate(fr['n'] as int, fr['d'] as int);
    final clipStart = Q.fromJson(clip['timelineRange']['start']);
    final clipEnd = clipStart + duration;
    var idx = fps.frameIndex(clipStart, Rounding.floor);
    var checked = 0;
    while (checked < 120000) {
      final t = fps.frameTime(idx);
      if (t >= clipEnd) break;
      if (t >= clipStart) {
        final mAt = clipMaskTransformAt(spec, t - clipStart);
        final det = mAt[0] * mAt[3] - mAt[1] * mAt[2];
        if (!det.isFinite || det.abs() <= 1e-12) _refuse();
        checked++;
      }
      idx += BigInt.one;
    }
  }

  return spec;
}


/// PEC G50: returns the admitted transform-keyframed clip mask for [clipId]
/// when same-clip crop / transform2d / colorBasic effects are active (non-
/// identity static or G13-admitted hold / linear keyframes), or null when the
/// clip has no mask, its mask is disabled, its mask has no keyframes, or
/// same-clip visual effects are absent / disabled / identity & static (handled
/// by G49). Out-of-subset masks fail closed; invalid same-clip effect
/// keyframes preserve their G13 error codes.
ClipMaskKeyframesSpec? clipMaskTransformKeyframesWithEffectsSpec(
  Map<String, dynamic> project,
  String clipId,
) {
  final found = _findClipAndSeq(project, clipId);
  if (found == null) return null;
  final clip = found.clip;
  final seq = found.seq;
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
  final rawKeyframes = m['keyframes'];
  if (rawKeyframes is! List) _refuse();
  if (rawKeyframes.isEmpty) return null;
  final owner = m['owner'];
  if (m['pluginVersion'] != '1.0.0' ||
      owner is! Map ||
      owner['kind'] != 'clip' ||
      owner['id'] != clipId ||
      m['extensions'] is! Map ||
      (m['extensions'] as Map).isNotEmpty) {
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
  final baseTransform = _parseNonSingularMatrix(params['transform']);
  final duration = Q.fromJson(clip['timelineRange']['duration']);
  final seen = <String>{};
  final parsed = <ClipMaskTransformKeyframe>[];
  for (final k in rawKeyframes) {
    if (k is! Map) _refuse();
    if (k['param'] != 'transform') _refuse();
    if (k['easing'] != null) _refuse();
    final interp = k['interpolation'];
    if (interp != 'hold' && interp != 'linear') _refuse();
    final localTime = Q.fromJson(k['localTime']);
    if (localTime < Q.of(0) || localTime > duration) {
      throw const StudioException('KEYFRAME_OUT_OF_RANGE');
    }
    if (!seen.add('transform:${localTime.toJson()}')) {
      throw const StudioException('DUPLICATE_KEYFRAME');
    }
    final value = _parseNonSingularMatrix(k['value']);
    parsed.add(
      ClipMaskTransformKeyframe(
        localTime: localTime,
        value: value,
        interpolation: interp as String,
      ),
    );
  }
  parsed.sort((a, b) => a.localTime.compareTo(b.localTime));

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

  // Only handle clips where same-clip crop / transform2d / colorBasic are
  // active; absent / disabled / identity+static effects stay on G49.
  if (!clipMaskSameClipEffectsActive(project, clipId)) return null;

  // Validate same-clip visual effect keyframes using G13 / G47 rules,
  // preserving original G13 error codes.
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is! Map || e['id'] != id || e['enabled'] == false) continue;
      final type = e['type'];
      if (type != 'crop' && type != 'transform2d' && type != 'colorBasic') {
        continue;
      }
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

  final spec = ClipMaskKeyframesSpec(
    blobHash: blobHash,
    invert: params['invert'] as bool,
    baseTransform: baseTransform,
    keyframes: List<ClipMaskTransformKeyframe>.unmodifiable(parsed),
  );

  // Whole-range delivery-frame singularity check (same invariant as G49).
  final fr = seq['frameRate'];
  if (fr is Map && fr['n'] is int && fr['d'] is int) {
    final fps = FrameRate(fr['n'] as int, fr['d'] as int);
    final clipStart = Q.fromJson(clip['timelineRange']['start']);
    final clipEnd = clipStart + duration;
    var idx = fps.frameIndex(clipStart, Rounding.floor);
    var checked = 0;
    while (checked < 120000) {
      final t = fps.frameTime(idx);
      if (t >= clipEnd) break;
      if (t >= clipStart) {
        final mAt = clipMaskTransformAt(spec, t - clipStart);
        final det = mAt[0] * mAt[3] - mAt[1] * mAt[2];
        if (!det.isFinite || det.abs() <= 1e-12) _refuse();
        checked++;
      }
      idx += BigInt.one;
    }
  }

  return spec;
}

/// Evaluates the clip mask's 6-element `transform` at clip-local project time
/// [localTime]. Semantics match `transformValueAt`: hold endpoints before first
/// and after last keyframe, half-open `[a, b)` outgoing `hold` / `linear`
/// component-wise interpolation, exact `b` selects `b`'s value.
List<double> clipMaskTransformAt(ClipMaskKeyframesSpec spec, Q localTime) {
  final keys = spec.keyframes;
  if (keys.isEmpty) return List<double>.from(spec.baseTransform);
  if (localTime <= keys.first.localTime) {
    return List<double>.from(keys.first.value);
  }
  var lo = 1, hi = keys.length;
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (localTime < keys[mid].localTime) {
      hi = mid;
    } else {
      lo = mid + 1;
    }
  }
  if (lo == keys.length) return List<double>.from(keys.last.value);
  final left = keys[lo - 1];
  final right = keys[lo];
  if (left.interpolation == 'hold') {
    return List<double>.from(left.value);
  }
  final alpha = (localTime - left.localTime) / (right.localTime - left.localTime);
  final f = alpha.n.toDouble() / alpha.d.toDouble();
  return List<double>.generate(
    6,
    (i) => left.value[i] + (right.value[i] - left.value[i]) * f,
  );
}
