part of 'edit_algebra.dart';

/// U3 M-1: Create or update a clip-owned `mask` effect (`blobHash`,
/// `invert`, `enabled`), preserving any existing `transform` and `keyframes`.
/// When [blob] is supplied, registers the `role: 'mask'` blob atomically in
/// `project.blobs` if not already present, and prunes any replaced `role: 'mask'`
/// blob that is no longer referenced (satisfying `PROXY_RESOURCE_UNREFERENCED`).
/// Reuses PEC G26/G34/G36/G38/G49 refusal codes (`REF_NOT_FOUND`,
/// `RESOURCE_ROLE_MISMATCH`, `UNSUPPORTED_EDIT_TECHNIQUE`, `FIELD_LOCKED`).
final class SetClipMask extends EditOperation {
  SetClipMask(
    this.clipId, {
    required this.blobHash,
    Map<String, Object?>? blob,
    this.invert = false,
    this.enabled = true,
  }) : _blobJson = blob == null ? null : jsonEncode(blob);

  final String clipId;
  final String blobHash;
  final String? _blobJson;
  final bool invert;
  final bool enabled;

  Map<String, Object?>? get blob => _blobJson == null
      ? null
      : Map<String, Object?>.from(jsonDecode(_blobJson) as Map);

  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClipMask',
    'clipId': clipId,
    'blobHash': blobHash,
    if (_blobJson != null) 'blob': blob,
    'invert': invert,
    'enabled': enabled,
  };
}

/// U3 M-1: Remove a clip-owned `mask` effect (no-op if absent) and prune its
/// `role: 'mask'` blob when no other clip references it.
final class RemoveClipMask extends EditOperation {
  const RemoveClipMask(this.clipId);

  final String clipId;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeClipMask',
    'clipId': clipId,
  };
}

/// U3 M-2: Update static 6-element invertible affine `transform` matrix
/// `[a, b, c, d, e, f]` on an existing clip-owned `mask` effect.
final class SetClipMaskTransform extends EditOperation {
  const SetClipMaskTransform(this.clipId, this.transform);

  final String clipId;
  final List<double> transform;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClipMaskTransform',
    'clipId': clipId,
    'transform': List<double>.of(transform),
  };
}

/// U3 M-3: Upsert a `param: 'transform'` keyframe on an existing clip-owned
/// `mask` effect (PEC G49: `hold` / `linear`, frame-quantized, invertible).
final class SetClipMaskTransformKeyframe extends EditOperation {
  const SetClipMaskTransformKeyframe(
    this.clipId,
    this.time,
    this.transform, {
    this.interpolation = 'linear',
  });

  final String clipId;
  final Q time;
  final List<double> transform;
  final String interpolation;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'setClipMaskTransformKeyframe',
    'clipId': clipId,
    'localTime': time.toJson(),
    'transform': List<double>.of(transform),
    'interpolation': interpolation,
  };
}

/// U3 M-3: Remove a `param: 'transform'` keyframe at [time] on an existing
/// clip-owned `mask` effect (no-op if no keyframe at [time]).
final class RemoveClipMaskTransformKeyframe extends EditOperation {
  const RemoveClipMaskTransformKeyframe(this.clipId, this.time);

  final String clipId;
  final Q time;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeClipMaskTransformKeyframe',
    'clipId': clipId,
    'localTime': time.toJson(),
  };
}

const _maskIdentityTransform = <double>[1.0, 0.0, 0.0, 1.0, 0.0, 0.0];

({Map clip, Map track, Map sequence}) _requireEditableVideoClipForMask(
  Map<String, dynamic> d,
  String clipId,
) {
  final sequence = d['sequences'][0] as Map;
  Map? selected;
  Map? track;
  for (final t in sequence['tracks'] as List) {
    for (final c in (t as Map)['items'] as List) {
      if (c is Map && c['id'] == clipId) {
        selected = c;
        track = t;
      }
    }
  }
  if (selected == null) {
    if ((d['captions'] as List? ?? const []).any((c) => c['id'] == clipId)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    throw const StudioException('CLIP_NOT_FOUND');
  }
  if (track!['kind'] != 'video' || selected['source'] == null) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (track['locked'] == true ||
      (selected['lockedFields'] as List).any(
        (v) =>
            v == '*' ||
            v == 'effects' ||
            v == 'effectIds' ||
            (v as String).startsWith('effects.') ||
            v.startsWith('effectIds.'),
      )) {
    throw const StudioException('FIELD_LOCKED');
  }
  return (clip: selected, track: track, sequence: sequence);
}

List<Map> _clipMaskEffects(Map<String, dynamic> d, Map clip) {
  final effects = d['effects'] as List;
  final masks = <Map>[];
  for (final id in clip['effectIds'] as List) {
    for (final e in effects) {
      if (e is Map && e['id'] == id && e['type'] == 'mask') {
        masks.add(e);
      }
    }
  }
  if (masks.length > 1) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  return masks;
}

void _pruneUnusedMaskBlobs(Map<String, dynamic> d, Set<String> candidateHashes) {
  if (candidateHashes.isEmpty) return;
  final stillUsed = clipMaskReferencedBlobHashes(d);
  d['blobs'] = [
    for (final b in d['blobs'] as List)
      if (!(b is Map &&
          b['role'] == 'mask' &&
          candidateHashes.contains(b['hash']) &&
          !stillUsed.contains(b['hash'])))
        b,
  ];
}

List<double> _validateMaskTransformMatrix(List<double> transform) {
  if (transform.length != 6) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final out = <double>[];
  for (final v in transform) {
    if (!v.isFinite || v < -1e12 || v > 1e12) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    out.add(v);
  }
  final det = out[0] * out[3] - out[1] * out[2];
  if (!det.isFinite || det.abs() <= 1e-12) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  return out;
}

bool _matrixEquals(List a, List<double> b) {
  if (a.length != 6 || b.length != 6) return false;
  for (var i = 0; i < 6; i++) {
    final v = a[i];
    if (v is! num || v.toDouble() != b[i]) return false;
  }
  return true;
}

ProjectDocument _setClipMask(
  ProjectDocument before,
  SetClipMask op,
  VersionAllocator version,
  IdAllocator id,
) {
  final d = before.toJson();
  final found = _requireEditableVideoClipForMask(d, op.clipId);
  final clip = found.clip;
  final seq = found.sequence;

  Map? blob;
  for (final b in d['blobs'] as List) {
    if (b is Map && b['hash'] == op.blobHash) {
      blob = b;
      break;
    }
  }
  if (blob == null) {
    final provided = op.blob;
    if (provided == null) throw const StudioException('REF_NOT_FOUND');
    if (provided['hash'] != op.blobHash) {
      throw const StudioException('REF_NOT_FOUND');
    }
    if (provided['role'] != 'mask') {
      throw const StudioException('RESOURCE_ROLE_MISMATCH');
    }
    (d['blobs'] as List).add(provided);
    blob = provided;
  } else if (blob['role'] != 'mask') {
    throw const StudioException('RESOURCE_ROLE_MISMATCH');
  }

  final masks = _clipMaskEffects(d, clip);
  final existing = masks.isEmpty ? null : masks.single;
  if (existing != null &&
      existing['parameters']['blobHash'] == op.blobHash &&
      existing['parameters']['invert'] == op.invert &&
      existing['enabled'] == op.enabled) {
    return before;
  }

  final previousHash = existing?['parameters']?['blobHash'] as String?;
  final eid = existing?['id'] as String? ?? id();
  final existingTransform = existing == null
      ? List<double>.of(_maskIdentityTransform)
      : List<Object?>.from(existing['parameters']['transform'] as List);
  final existingKeyframes = existing == null
      ? <dynamic>[]
      : List<dynamic>.from(existing['keyframes'] as List);
  final nextEffect = <String, dynamic>{
    'id': eid,
    'version': version(eid),
    'owner': {'kind': 'clip', 'id': clip['id']},
    'type': 'mask',
    'pluginVersion': '1.0.0',
    'enabled': op.enabled,
    'parameters': {
      'blobHash': op.blobHash,
      'transform': existingTransform,
      'invert': op.invert,
    },
    'keyframes': existingKeyframes,
    'extensions': <String, dynamic>{},
  };
  d['effects'] = [
    for (final old in d['effects'] as List)
      if ((old as Map)['id'] != eid) old,
    nextEffect,
  ];
  final allIds = clip['effectIds'] as List;
  if (!allIds.contains(eid)) {
    clip['effectIds'] = [...allIds, eid];
  }
  if (previousHash != null && previousHash != op.blobHash) {
    _pruneUnusedMaskBlobs(d, {previousHash});
  }
  clip['version'] = version(clip['id'] as String);
  seq['version'] = version(seq['id'] as String);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _removeClipMask(
  ProjectDocument before,
  RemoveClipMask op,
  VersionAllocator version,
) {
  final d = before.toJson();
  final found = _requireEditableVideoClipForMask(d, op.clipId);
  final clip = found.clip;
  final seq = found.sequence;
  final masks = _clipMaskEffects(d, clip);
  if (masks.isEmpty) return before;
  final eid = masks.single['id'] as String;
  final removedHash = masks.single['parameters']?['blobHash'] as String?;
  d['effects'] = [
    for (final old in d['effects'] as List)
      if ((old as Map)['id'] != eid) old,
  ];
  clip['effectIds'] = [
    for (final i in clip['effectIds'] as List)
      if (i != eid) i,
  ];
  if (removedHash != null) {
    _pruneUnusedMaskBlobs(d, {removedHash});
  }
  clip['version'] = version(clip['id'] as String);
  seq['version'] = version(seq['id'] as String);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _setClipMaskTransform(
  ProjectDocument before,
  SetClipMaskTransform op,
  VersionAllocator version,
) {
  final matrix = _validateMaskTransformMatrix(op.transform);
  final d = before.toJson();
  final found = _requireEditableVideoClipForMask(d, op.clipId);
  final clip = found.clip;
  final seq = found.sequence;
  final masks = _clipMaskEffects(d, clip);
  if (masks.isEmpty) throw const StudioException('REF_NOT_FOUND');
  final mask = masks.single;
  final params = mask['parameters'] as Map;
  if (_matrixEquals(params['transform'] as List, matrix)) return before;
  params['transform'] = matrix;
  mask['version'] = version(mask['id'] as String);
  clip['version'] = version(clip['id'] as String);
  seq['version'] = version(seq['id'] as String);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}

ProjectDocument _clipMaskTransformKeyframeEdit(
  ProjectDocument before,
  EditOperation op,
  VersionAllocator version,
  IdAllocator id,
) {
  final adding = op is SetClipMaskTransformKeyframe;
  final clipId = adding
      ? op.clipId
      : (op as RemoveClipMaskTransformKeyframe).clipId;
  final time = adding
      ? op.time
      : (op as RemoveClipMaskTransformKeyframe).time;

  final d = before.toJson();
  final found = _requireEditableVideoClipForMask(d, clipId);
  final clip = found.clip;
  final seq = found.sequence;

  final duration = Q.fromJson(clip['timelineRange']['duration']);
  if (time < Q.of(0) || time > duration) {
    throw const StudioException('KEYFRAME_OUT_OF_RANGE');
  }
  final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
  if (fps.quantize(time, Rounding.tiesToEven) != time) {
    throw const StudioException('KEYFRAME_NOT_ON_FRAME');
  }

  final masks = _clipMaskEffects(d, clip);
  if (masks.isEmpty) throw const StudioException('REF_NOT_FOUND');
  final mask = masks.single;
  final keyframes = List<Map>.from(mask['keyframes'] as List);

  if (adding) {
    if (op.interpolation != 'hold' && op.interpolation != 'linear') {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final matrix = _validateMaskTransformMatrix(op.transform);
    final idx = keyframes.indexWhere(
      (k) =>
          k['param'] == 'transform' &&
          Q.fromJson(k['localTime']) == time,
    );
    if (idx >= 0) {
      final prev = keyframes[idx];
      if (prev['interpolation'] == op.interpolation &&
          prev['easing'] == null &&
          prev['value'] is List &&
          _matrixEquals(prev['value'] as List, matrix)) {
        return before;
      }
      keyframes[idx] = {
        'id': prev['id'],
        'param': 'transform',
        'localTime': time.toJson(),
        'value': matrix,
        'interpolation': op.interpolation,
        'easing': null,
      };
    } else {
      if (keyframes.length >= 256) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      keyframes.add({
        'id': id(),
        'param': 'transform',
        'localTime': time.toJson(),
        'value': matrix,
        'interpolation': op.interpolation,
        'easing': null,
      });
    }
    keyframes.sort(
      (a, b) =>
          Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime'])),
    );
  } else {
    final beforeLen = keyframes.length;
    keyframes.removeWhere(
      (k) =>
          k['param'] == 'transform' &&
          Q.fromJson(k['localTime']) == time,
    );
    if (keyframes.length == beforeLen) return before;
  }

  mask['keyframes'] = keyframes;
  mask['version'] = version(mask['id'] as String);
  clip['version'] = version(clip['id'] as String);
  seq['version'] = version(seq['id'] as String);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}
