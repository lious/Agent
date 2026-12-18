part of 'edit_algebra.dart';

/// PEC G14: reversible crop / colorBasic keyframe editing (hold / linear).
final class SetRasterEffectKeyframe extends EditOperation {
  const SetRasterEffectKeyframe(
    this.clipId,
    this.effectType,
    this.time,
    this.param,
    this.value, {
    this.interpolation = 'linear',
  });
  final String clipId;
  final String effectType; // only 'crop' | 'colorBasic'
  final Q time;
  final String param;
  final double value;
  final String interpolation; // only 'hold' | 'linear'
  @override
  Map<String, Object?> toJson() => {
    'kind': 'setRasterEffectKeyframe',
    'clipId': clipId,
    'effectType': effectType,
    'localTime': time.toJson(),
    'param': param,
    'value': value,
    'interpolation': interpolation,
  };
}

final class RemoveRasterEffectKeyframe extends EditOperation {
  const RemoveRasterEffectKeyframe(
    this.clipId,
    this.effectType,
    this.time,
    this.param,
  );
  final String clipId;
  final String effectType; // only 'crop' | 'colorBasic'
  final Q time;
  final String param;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'removeRasterEffectKeyframe',
    'clipId': clipId,
    'effectType': effectType,
    'localTime': time.toJson(),
    'param': param,
  };
}

ProjectDocument _rasterKeyframeEdit(
  ProjectDocument before,
  EditOperation operation,
  VersionAllocator version,
  IdAllocator id,
) {
  final adding = operation is SetRasterEffectKeyframe;
  final clipId = adding
      ? operation.clipId
      : (operation as RemoveRasterEffectKeyframe).clipId;
  final effectType = adding
      ? operation.effectType
      : (operation as RemoveRasterEffectKeyframe).effectType;
  final time = adding
      ? operation.time
      : (operation as RemoveRasterEffectKeyframe).time;
  final param = adding
      ? operation.param
      : (operation as RemoveRasterEffectKeyframe).param;
  if (effectType != 'crop' && effectType != 'colorBasic') {
    throw const StudioException('RASTER_ANIMATION_NOT_IMPLEMENTED');
  }
  final defaults = effectType == 'crop' ? identityCrop : identityColorBasic;
  if (!defaults.containsKey(param)) {
    throw const StudioException('RASTER_ANIMATION_NOT_IMPLEMENTED');
  }
  final d = before.toJson();
  final sequence = d['sequences'][0];
  Map? selected;
  Map? track;
  for (final t in sequence['tracks']) {
    for (final c in t['items']) {
      if (c['id'] == clipId) {
        selected = c;
        track = t;
      }
    }
  }
  if (selected == null) {
    // Caption cues live on caption tracks outside track items.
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
  if (time < Q.of(0) ||
      time > Q.fromJson(selected['timelineRange']['duration'])) {
    throw const StudioException('KEYFRAME_OUT_OF_RANGE');
  }
  final fps = FrameRate(sequence['frameRate']['n'], sequence['frameRate']['d']);
  if (fps.quantize(time, Rounding.tiesToEven) != time) {
    throw const StudioException('KEYFRAME_NOT_ON_FRAME');
  }
  if (adding) {
    final op = operation;
    if (!['hold', 'linear'].contains(op.interpolation)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final v = op.value;
    if (effectType == 'crop') {
      if (!v.isFinite || v < 0 || v > 1) {
        throw const StudioException('CROP_RANGE');
      }
    } else {
      final ok = switch (param) {
        'exposureStops' => v >= -8 && v <= 8,
        'contrast' || 'saturation' => v >= 0 && v <= 2,
        _ => false,
      };
      if (!v.isFinite || !ok) {
        throw const StudioException('COLOR_BASIC_RANGE');
      }
    }
  }
  final allIds = selected['effectIds'] as List;
  final ids = admittedClipEffects(
    d,
    selected,
  ).where((e) => e['type'] == effectType).map((e) => e['id']).toList();
  Map effect;
  if (ids.isEmpty) {
    if (!adding) throw const StudioException('KEYFRAME_NOT_FOUND');
    final eid = id();
    effect = {
      'id': eid,
      'version': '0',
      'owner': {'kind': 'clip', 'id': clipId},
      'type': effectType,
      'pluginVersion': '1.0.0',
      'enabled': true,
      'parameters': {...defaults},
      'keyframes': <Map>[],
      'extensions': <String, dynamic>{},
    };
    (d['effects'] as List).add(effect);
    selected['effectIds'] = [...allIds, eid];
  } else {
    effect =
        (d['effects'] as List).singleWhere((e) => e['id'] == ids.single) as Map;
  }
  final points = List<Map>.from(effect['keyframes'] as List);
  final index = points.indexWhere(
    (k) => k['param'] == param && Q.fromJson(k['localTime']) == time,
  );
  if (adding) {
    final op = operation;
    if (index >= 0 &&
        points[index]['value'] == op.value &&
        points[index]['interpolation'] == op.interpolation) {
      return before;
    }
    final key = {
      'id': index >= 0 ? points[index]['id'] : id(),
      'param': param,
      'localTime': time.toJson(),
      'value': op.value,
      'interpolation': op.interpolation,
      'easing': null,
    };
    if (index >= 0) {
      points[index] = key;
    } else {
      points.add(key);
    }
    if (points.length > 256) {
      throw const StudioException('RASTER_KEYFRAME_LIMIT');
    }
  } else {
    if (index < 0) throw const StudioException('KEYFRAME_NOT_FOUND');
    points.removeAt(index);
  }
  points.sort((a, b) {
    final c = Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime']));
    if (c != 0) return c;
    return (a['param'] as String).compareTo(b['param'] as String);
  });
  effect['keyframes'] = points;
  // Sort before G13 sampling: admittedClipEffects requires visualEffectOrder.
  selected['effectIds'] = [for (final i in selected['effectIds']) i]
    ..sort(
      (a, b) => visualEffectOrder
          .indexOf(
            (d['effects'] as List).singleWhere((e) => e['id'] == a)['type'],
          )
          .compareTo(
            visualEffectOrder.indexOf(
              (d['effects'] as List).singleWhere((e) => e['id'] == b)['type'],
            ),
          ),
    );
  if (points.isNotEmpty) {
    validatedRasterPoints(d, effect, selected);
    // Independent curves may cross; sample every keyframe time through the
    // G13 path so crossing crop edges fail closed (never clamped or swapped).
    final times = <Q>{time};
    for (final k in points) {
      times.add(Q.fromJson(k['localTime']));
    }
    for (final t in times) {
      clipRasterEffects(d, selected, t);
    }
  }
  effect['version'] = version(effect['id']);
  selected['version'] = version(clipId);
  sequence['version'] = version(sequence['id']);
  final result = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(result);
  return result;
}
