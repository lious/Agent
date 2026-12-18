import 'package:studio_contracts/studio_contracts.dart';

import 's5_clip_mask.dart';
import 'time.dart';

/// One actually consumed node, not the full EffectRegistry/keyframe contract.
/// Rec.709 opaque source -> linear premultiplied opacity over black. q16 is the
/// versioned CPU recipe quantization; unknown techniques remain unsupported.
int clipOpacityQ16(Map<String, dynamic> project, Map clip, [Q? localTime]) {
  final effects = admittedClipEffects(project, clip);
  final matches = effects.where((e) => e['type'] == 'opacity');
  if (matches.isEmpty) return 65536;
  final e = matches.single;
  final points = validatedOpacityPoints(e, clip);
  final rate = project['sequences'][0]['frameRate'];
  final fps = FrameRate(rate['n'], rate['d']);
  for (final k in points) {
    final t = Q.fromJson(k['localTime']);
    if (fps.quantize(t, Rounding.tiesToEven) != t) {
      throw const StudioException('KEYFRAME_NOT_ON_FRAME');
    }
  }
  final value = opacityValueAt(e, localTime ?? Q.of(0), points: points);
  return e['enabled'] == false ? 65536 : (value * 65536).round();
}

List<Map> validatedOpacityPoints(Map effect, Map clip) {
  final base = (effect['parameters']['value'] as num).toDouble();
  if (!base.isFinite || base < 0 || base > 1) {
    throw const StudioException('OPACITY_RANGE');
  }
  final points = List<Map>.from(effect['keyframes']);
  if (points.length > 256) {
    throw const StudioException('OPACITY_KEYFRAME_LIMIT');
  }
  final times = <Q>{};
  final duration = Q.fromJson(clip['timelineRange']['duration']);
  for (final k in points) {
    if (k['param'] != 'value' ||
        k['easing'] != null ||
        !['hold', 'linear'].contains(k['interpolation'])) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final value = k['value'];
    if (value is! num || !value.isFinite || value < 0 || value > 1) {
      throw const StudioException('OPACITY_RANGE');
    }
    final t = Q.fromJson(k['localTime']);
    if (t < Q.of(0) || t > duration) {
      throw const StudioException('KEYFRAME_OUT_OF_RANGE');
    }
    if (!times.add(t)) throw const StudioException('DUPLICATE_KEYFRAME');
  }
  points.sort(
    (a, b) => Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime'])),
  );
  return points;
}

/// Clip-local project seconds, independent of source slip. Endpoints hold;
/// outgoing interpolation is half-open [a,b), exactly b selects b's value.
/// Rational alpha first, a single Float64 conversion; never accumulate per frame.
double opacityValueAt(Map effect, Q time, {List<Map>? points}) {
  final keys =
      points ??
      (List<Map>.from(effect['keyframes'])..sort(
        (a, b) =>
            Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime'])),
      ));
  if (keys.isEmpty) return (effect['parameters']['value'] as num).toDouble();
  if (time <= Q.fromJson(keys.first['localTime'])) {
    return (keys.first['value'] as num).toDouble();
  }
  var lo = 1, hi = keys.length;
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (time < Q.fromJson(keys[mid]['localTime'])) {
      hi = mid;
    } else {
      lo = mid + 1;
    }
  }
  if (lo == keys.length) return (keys.last['value'] as num).toDouble();
  final left = keys[lo - 1],
      right = keys[lo],
      a = Q.fromJson(left['localTime']),
      b = Q.fromJson(right['localTime']);
  final v = (left['value'] as num).toDouble();
  if (left['interpolation'] == 'hold') return v;
  final alpha = (time - a) / (b - a);
  return v +
      ((right['value'] as num).toDouble() - v) *
          (alpha.n.toDouble() / alpha.d.toDouble());
}

/// Crop/rebase a curve, preserving endpoint values and outgoing interpolation.
/// The duration endpoint is a non-rendered control point (owner domain is closed).
List<Map> cropOpacityPoints(
  Map effect,
  Q offset,
  Q duration,
  String Function() id,
) {
  final keys = List<Map>.from(effect['keyframes'])
    ..sort(
      (a, b) =>
          Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime'])),
    );
  String mode(Q t) {
    if (t < Q.fromJson(keys.first['localTime'])) return 'hold';
    for (var i = keys.length - 1; i >= 0; i--) {
      if (Q.fromJson(keys[i]['localTime']) <= t) {
        return i == keys.length - 1
            ? 'hold'
            : keys[i]['interpolation'] as String;
      }
    }
    return 'hold';
  }

  Map boundary(Q absolute, Q local) => {
    'id': id(),
    'param': 'value',
    'localTime': local.toJson(),
    'value': opacityValueAt(effect, absolute, points: keys),
    'interpolation': mode(absolute),
    'easing': null,
  };
  return [
    boundary(offset, Q.of(0)),
    for (final k in keys)
      if (Q.fromJson(k['localTime']) > offset &&
          Q.fromJson(k['localTime']) < offset + duration)
        {...k, 'localTime': (Q.fromJson(k['localTime']) - offset).toJson()},
    boundary(offset + duration, duration),
  ];
}

List<int> opacityScheduleQ16(
  Map<String, dynamic> project,
  Map clip,
  FrameRate fps,
) {
  final count = fps
      .frameIndex(
        Q.fromJson(clip['timelineRange']['duration']),
        Rounding.tiesToEven,
      )
      .toInt();
  if (count < 1 || count > 120000) {
    throw const StudioException('OPACITY_SCHEDULE_RANGE');
  }
  return opacityScheduleRangeQ16(project, clip, fps, Q.of(0), count);
}

List<int> opacityScheduleRangeQ16(
  Map<String, dynamic> project,
  Map clip,
  FrameRate fps,
  Q start,
  int count,
) {
  if (count < 1 || count > 120000) {
    throw const StudioException('OPACITY_SCHEDULE_RANGE');
  }
  final effects = admittedClipEffects(
    project,
    clip,
  ).where((e) => e['type'] == 'opacity');
  if (effects.isEmpty) return List.filled(count, 65536);
  final effect = admittedClipEffects(
    project,
    clip,
  ).singleWhere((e) => e['type'] == 'opacity');
  final points = validatedOpacityPoints(effect, clip);
  return [
    for (var i = 0; i < count; i++)
      effect['enabled'] == false
          ? 65536
          : (opacityValueAt(
                      effect,
                      start + fps.frameTime(BigInt.from(i)),
                      points: points,
                    ) *
                    65536)
                .round(),
  ];
}

/// Registered crop → transform2d → colorBasic → opacity, in graph order.
/// Raster nodes are static-only; opacity and registered transform2d may have
/// hold/linear curves. Unknown nodes are never skipped, including disabled ones.
List<Map> admittedClipEffects(Map<String, dynamic> project, Map clip) {
  final result = <Map>[];
  final types = <String>{};
  for (final id in clip['effectIds']) {
    final matches = (project['effects'] as List).where((e) => e['id'] == id);
    if (matches.length != 1) throw const StudioException('REF_NOT_FOUND');
    final e = matches.single as Map;
    final type = e['type'];
    // G3: studio.fx/speedCurve is a clip-owned time-mapping effect, not a
    // raster node; validated by requireSpeedCurveProfile and consumed by the
    // time mapping / audio chains. Skip it here without widening the
    // project_semantics owner invariant.
    if (type == 'studio.fx/speedCurve') continue;
    // PEC G26: admitted (or disabled) clip mask is consumed by the shared
    // preview/export sampling path, not a raster node. Out-of-subset masks
    // fall through to the UNSUPPORTED_EDIT_TECHNIQUE refusal below.
    if (type == 'mask' && isSkippableClipMask(project, clip, e)) continue;
    if (!visualEffectOrder.contains(type) ||
        !types.add(type as String) ||
        e['pluginVersion'] != '1.0.0' ||
        e['owner']['kind'] != 'clip' ||
        e['owner']['id'] != clip['id'] ||
        (e['extensions'] as Map).isNotEmpty ||
        (result.isNotEmpty &&
            visualEffectOrder.indexOf(type) <
                visualEffectOrder.indexOf(result.last['type']))) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (type == 'transform2d') {
      validateTransform2d(Map<String, dynamic>.from(e['parameters'] as Map));
      validatedTransformPoints(e, clip);
    }
    if (type == 'crop' || type == 'colorBasic') {
      // G13: admitted hold/linear crop / colorBasic keyframes are sampled per
      // delivery frame by clipRasterEffects; frame-by-frame paths no longer
      // refuse them. The whole-segment encoderSegment path still refuses.
      validateStaticRaster(
        type,
        Map<String, dynamic>.from(e['parameters'] as Map),
      );
      if ((e['keyframes'] as List).isNotEmpty) {
        validatedRasterPoints(project, e, clip);
      }
    }
    result.add(e);
  }
  return result;
}

const identityTransform2d = <String, double>{
  'translateX': 0,
  'translateY': 0,
  'scaleX': 1,
  'scaleY': 1,
  'rotationDeg': 0,
  'anchorX': .5,
  'anchorY': .5,
};

void validateTransform2d(Map<String, dynamic> p) {
  if (p.length != identityTransform2d.length ||
      !identityTransform2d.keys.every(p.containsKey) ||
      p.values.any((v) => v is! num || !v.isFinite)) {
    throw const StudioException('TRANSFORM_PARAMETERS_UNSUPPORTED');
  }
  for (final k in ['scaleX', 'scaleY']) {
    if (p[k] <= 0 || p[k] > 100) {
      throw const StudioException('TRANSFORM_SCALE_RANGE');
    }
  }
  for (final k in ['anchorX', 'anchorY']) {
    if (p[k] < 0 || p[k] > 1) {
      throw const StudioException('TRANSFORM_ANCHOR_RANGE');
    }
  }
  // Bounded CPU execution profile, not a change to the persistent Schema.
  if ((p['translateX'] as num).abs() > 1000000 ||
      (p['translateY'] as num).abs() > 1000000 ||
      (p['rotationDeg'] as num).abs() > 1000000 ||
      p['scaleX'] < .000001 ||
      p['scaleY'] < .000001) {
    throw const StudioException('TRANSFORM_CPU_PROFILE_RANGE');
  }
}

Map<String, double>? clipTransform2d(
  Map<String, dynamic> project,
  Map clip, [
  Q? localTime,
]) {
  final effects = admittedClipEffects(
    project,
    clip,
  ).where((e) => e['type'] == 'transform2d');
  if (effects.isEmpty || effects.single['enabled'] == false) return null;
  final effect = effects.single;
  final points = validatedTransformPoints(effect, clip);
  if (points.isNotEmpty) {
    final rate = project['sequences'][0]['frameRate'];
    final fps = FrameRate(rate['n'], rate['d']);
    for (final k in points) {
      final t = Q.fromJson(k['localTime']);
      if (fps.quantize(t, Rounding.tiesToEven) != t) {
        throw const StudioException('KEYFRAME_NOT_ON_FRAME');
      }
    }
  }
  final p = <String, double>{
    for (final k in identityTransform2d.keys)
      k: transformValueAt(effect, k, localTime ?? Q.of(0), points: points),
  };
  validateTransform2d(Map<String, dynamic>.from(p));
  // Identity is a true bypass; no unnecessary RGB8 round-trip.
  if (identityTransform2d.keys.every((k) => p[k] == identityTransform2d[k])) {
    return null;
  }
  return p;
}

List<Map> validatedTransformPoints(Map effect, Map clip) {
  validateTransform2d(Map<String, dynamic>.from(effect['parameters'] as Map));
  final points = List<Map>.from(effect['keyframes']);
  if (points.length > 256) {
    throw const StudioException('TRANSFORM_KEYFRAME_LIMIT');
  }
  final seen = <String>{};
  final duration = Q.fromJson(clip['timelineRange']['duration']);
  for (final k in points) {
    final param = k['param'];
    if (param is! String || !identityTransform2d.containsKey(param)) {
      throw const StudioException('TRANSFORM_ANIMATION_NOT_IMPLEMENTED');
    }
    if (k['easing'] != null ||
        !['hold', 'linear'].contains(k['interpolation'])) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final value = k['value'];
    if (value is! num || !value.isFinite) {
      throw const StudioException('TRANSFORM_PARAMETERS_UNSUPPORTED');
    }
    validateTransform2d({
      for (final e in (effect['parameters'] as Map).entries)
        e.key as String: (e.value as num).toDouble(),
      param: value.toDouble(),
    });
    final t = Q.fromJson(k['localTime']);
    if (t < Q.of(0) || t > duration) {
      throw const StudioException('KEYFRAME_OUT_OF_RANGE');
    }
    if (!seen.add('$param:${t.toJson()}')) {
      throw const StudioException('DUPLICATE_KEYFRAME');
    }
  }
  points.sort((a, b) {
    final c = Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime']));
    if (c != 0) return c;
    return (a['param'] as String).compareTo(b['param'] as String);
  });
  return points;
}

/// Clip-local project seconds, independent of source slip. Endpoints hold;
/// outgoing interpolation is half-open [a,b), exactly b selects b's value.
/// Missing keys for a registered param hold the static parameter.
double transformValueAt(Map effect, String param, Q time, {List<Map>? points}) {
  if (!identityTransform2d.containsKey(param)) {
    throw const StudioException('TRANSFORM_ANIMATION_NOT_IMPLEMENTED');
  }
  final keys =
      (points ?? List<Map>.from(effect['keyframes']))
          .where((k) => k['param'] == param)
          .toList()
        ..sort(
          (a, b) =>
              Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime'])),
        );
  if (keys.isEmpty) {
    return (effect['parameters'][param] as num).toDouble();
  }
  if (time <= Q.fromJson(keys.first['localTime'])) {
    return (keys.first['value'] as num).toDouble();
  }
  var lo = 1, hi = keys.length;
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (time < Q.fromJson(keys[mid]['localTime'])) {
      hi = mid;
    } else {
      lo = mid + 1;
    }
  }
  if (lo == keys.length) return (keys.last['value'] as num).toDouble();
  final left = keys[lo - 1],
      right = keys[lo],
      a = Q.fromJson(left['localTime']),
      b = Q.fromJson(right['localTime']);
  final v = (left['value'] as num).toDouble();
  if (left['interpolation'] == 'hold') return v;
  final alpha = (time - a) / (b - a);
  return v +
      ((right['value'] as num).toDouble() - v) *
          (alpha.n.toDouble() / alpha.d.toDouble());
}

/// Crop/rebase each registered param curve independently, preserving endpoint
/// values and outgoing interpolation. Owner domain is closed at duration.
List<Map> cropTransformPoints(
  Map effect,
  Q offset,
  Q duration,
  String Function() id,
) {
  final keys = List<Map>.from(effect['keyframes'])
    ..sort((a, b) {
      final c = Q
          .fromJson(a['localTime'])
          .compareTo(Q.fromJson(b['localTime']));
      if (c != 0) return c;
      return (a['param'] as String).compareTo(b['param'] as String);
    });
  if (keys.isEmpty) return const [];
  final params = {for (final k in keys) k['param'] as String};
  final result = <Map>[];
  for (final param in identityTransform2d.keys.where(params.contains)) {
    final curve = keys.where((k) => k['param'] == param).toList();
    String mode(Q t) {
      if (t < Q.fromJson(curve.first['localTime'])) return 'hold';
      for (var i = curve.length - 1; i >= 0; i--) {
        if (Q.fromJson(curve[i]['localTime']) <= t) {
          return i == curve.length - 1
              ? 'hold'
              : curve[i]['interpolation'] as String;
        }
      }
      return 'hold';
    }

    Map boundary(Q absolute, Q local) => {
      'id': id(),
      'param': param,
      'localTime': local.toJson(),
      'value': transformValueAt(effect, param, absolute, points: curve),
      'interpolation': mode(absolute),
      'easing': null,
    };
    result.add(boundary(offset, Q.of(0)));
    for (final k in curve) {
      if (Q.fromJson(k['localTime']) > offset &&
          Q.fromJson(k['localTime']) < offset + duration) {
        result.add({
          ...k,
          'localTime': (Q.fromJson(k['localTime']) - offset).toJson(),
        });
      }
    }
    result.add(boundary(offset + duration, duration));
  }
  result.sort((a, b) {
    final c = Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime']));
    if (c != 0) return c;
    return (a['param'] as String).compareTo(b['param'] as String);
  });
  return result;
}

List<Map<String, double>>? transformScheduleRange(
  Map<String, dynamic> project,
  Map clip,
  FrameRate fps,
  Q start,
  int count,
) {
  if (count < 1 || count > 120000) {
    throw const StudioException('TRANSFORM_SCHEDULE_RANGE');
  }
  final effects = admittedClipEffects(
    project,
    clip,
  ).where((e) => e['type'] == 'transform2d');
  if (effects.isEmpty || effects.single['enabled'] == false) return null;
  final effect = effects.single;
  final points = validatedTransformPoints(effect, clip);
  for (final k in points) {
    final t = Q.fromJson(k['localTime']);
    if (fps.quantize(t, Rounding.tiesToEven) != t) {
      throw const StudioException('KEYFRAME_NOT_ON_FRAME');
    }
  }
  final frames = [
    for (var i = 0; i < count; i++)
      <String, double>{
        for (final k in identityTransform2d.keys)
          k: transformValueAt(
            effect,
            k,
            start + fps.frameTime(BigInt.from(i)),
            points: points,
          ),
      },
  ];
  for (final p in frames) {
    validateTransform2d(Map<String, dynamic>.from(p));
  }
  if (frames.every(
    (p) =>
        identityTransform2d.keys.every((k) => p[k] == identityTransform2d[k]),
  )) {
    return null;
  }
  return frames;
}

Map<String, dynamic> transformRecipeFields(List<Map<String, double>>? frames) {
  if (frames == null) return const {};
  final first = frames.first;
  if (frames.every(
    (p) => identityTransform2d.keys.every((k) => p[k] == first[k]),
  )) {
    return {'transform2d': first};
  }
  return {'transformFrames': frames};
}

const visualEffectOrder = ['crop', 'transform2d', 'colorBasic', 'opacity'];
const identityCrop = <String, double>{
  'left': 0,
  'top': 0,
  'right': 1,
  'bottom': 1,
};
const identityColorBasic = <String, double>{
  'exposureStops': 0,
  'contrast': 1,
  'saturation': 1,
};
void validateStaticRaster(String type, Map<String, dynamic> p) {
  final expected = switch (type) {
    'crop' => identityCrop,
    'colorBasic' => identityColorBasic,
    _ => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE'),
  };
  if (p.length != expected.length ||
      !expected.keys.every(p.containsKey) ||
      p.values.any((v) => v is! num || !v.isFinite)) {
    throw const StudioException('RASTER_PARAMETERS_UNSUPPORTED');
  }
  if (type == 'crop') {
    if (p.values.any((v) => v < 0 || v > 1) ||
        p['left'] >= p['right'] ||
        p['top'] >= p['bottom']) {
      throw const StudioException('CROP_RANGE');
    }
  } else if (p['exposureStops'] < -8 ||
      p['exposureStops'] > 8 ||
      p['contrast'] < 0 ||
      p['contrast'] > 2 ||
      p['saturation'] < 0 ||
      p['saturation'] > 2) {
    throw const StudioException('COLOR_BASIC_RANGE');
  }
}

Map<String, Map<String, double>> captureRasterEffects(
  Map<String, Map<String, double>> value,
) {
  if (value.isEmpty ||
      value.keys.any((k) => k != 'crop' && k != 'colorBasic')) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  return Map.unmodifiable(
    value.map((k, v) {
      validateStaticRaster(k, v);
      return MapEntry(k, Map<String, double>.unmodifiable(v));
    }),
  );
}

/// G13: validates crop / colorBasic keyframes (hold / linear only).
List<Map> validatedRasterPoints(
  Map<String, dynamic> project,
  Map effect,
  Map clip,
) {
  final type = effect['type'] as String;
  final defaults = switch (type) {
    'crop' => identityCrop,
    'colorBasic' => identityColorBasic,
    _ => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE'),
  };
  validateStaticRaster(
    type,
    Map<String, dynamic>.from(effect['parameters'] as Map),
  );
  final points = List<Map>.from(effect['keyframes']);
  if (points.length > 256) {
    throw const StudioException('RASTER_KEYFRAME_LIMIT');
  }
  final rate = project['sequences'][0]['frameRate'];
  final fps = FrameRate(rate['n'], rate['d']);
  final seen = <String>{};
  final duration = Q.fromJson(clip['timelineRange']['duration']);
  for (final k in points) {
    final param = k['param'];
    if (param is! String || !defaults.containsKey(param)) {
      throw const StudioException('RASTER_PARAMETERS_UNSUPPORTED');
    }
    if (k['easing'] != null ||
        !['hold', 'linear'].contains(k['interpolation'])) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final value = k['value'];
    if (value is! num || !value.isFinite) {
      throw const StudioException('RASTER_PARAMETERS_UNSUPPORTED');
    }
    validateStaticRaster(type, {
      for (final e in (effect['parameters'] as Map).entries)
        e.key as String: (e.value as num).toDouble(),
      param: value.toDouble(),
    });
    final t = Q.fromJson(k['localTime']);
    if (t < Q.of(0) || t > duration) {
      throw const StudioException('KEYFRAME_OUT_OF_RANGE');
    }
    if (!seen.add('$param:${t.toJson()}')) {
      throw const StudioException('DUPLICATE_KEYFRAME');
    }
    if (fps.quantize(t, Rounding.tiesToEven) != t) {
      throw const StudioException('KEYFRAME_NOT_ON_FRAME');
    }
  }
  points.sort((a, b) {
    final c = Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime']));
    if (c != 0) return c;
    return (a['param'] as String).compareTo(b['param'] as String);
  });
  return points;
}

/// G13: per-parameter hold/linear evaluation with exactly the same semantics
/// as [transformValueAt] (clip-local time, endpoint hold, half-open [a,b)).
double rasterValueAt(Map effect, String param, Q time, {List<Map>? points}) {
  final type = effect['type'];
  final defaults = type == 'crop'
      ? identityCrop
      : type == 'colorBasic'
      ? identityColorBasic
      : throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  if (!defaults.containsKey(param)) {
    throw const StudioException('RASTER_PARAMETERS_UNSUPPORTED');
  }
  final keys =
      (points ?? List<Map>.from(effect['keyframes']))
          .where((k) => k['param'] == param)
          .toList()
        ..sort(
          (a, b) =>
              Q.fromJson(a['localTime']).compareTo(Q.fromJson(b['localTime'])),
        );
  if (keys.isEmpty) {
    return (effect['parameters'][param] as num).toDouble();
  }
  if (time <= Q.fromJson(keys.first['localTime'])) {
    return (keys.first['value'] as num).toDouble();
  }
  var lo = 1, hi = keys.length;
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (time < Q.fromJson(keys[mid]['localTime'])) {
      hi = mid;
    } else {
      lo = mid + 1;
    }
  }
  if (lo == keys.length) return (keys.last['value'] as num).toDouble();
  final left = keys[lo - 1],
      right = keys[lo],
      a = Q.fromJson(left['localTime']),
      b = Q.fromJson(right['localTime']);
  final v = (left['value'] as num).toDouble();
  if (left['interpolation'] == 'hold') return v;
  final alpha = (time - a) / (b - a);
  return v +
      ((right['value'] as num).toDouble() - v) *
          (alpha.n.toDouble() / alpha.d.toDouble());
}

/// True when an enabled crop / colorBasic effect on [clip] carries keyframes.
bool clipHasAnimatedRaster(Map<String, dynamic> project, Map clip) {
  for (final e in admittedClipEffects(project, clip)) {
    if (['crop', 'colorBasic'].contains(e['type']) &&
        e['enabled'] != false &&
        (e['keyframes'] as List).isNotEmpty) {
      return true;
    }
  }
  return false;
}

/// Static crop / colorBasic for [clip]; with [localTime] (clip-local project
/// seconds) animated effects are sampled at that time. Without [localTime]
/// animated effects are sampled at clip-local 0 (eligibility checks only).
Map<String, Map<String, double>>? clipRasterEffects(
  Map<String, dynamic> project,
  Map clip, [
  Q? localTime,
]) {
  final result = <String, Map<String, double>>{};
  for (final e in admittedClipEffects(project, clip)) {
    if (!['crop', 'colorBasic'].contains(e['type']) || e['enabled'] == false) {
      continue;
    }
    Map<String, double> p;
    if ((e['keyframes'] as List).isNotEmpty) {
      final points = validatedRasterPoints(project, e, clip);
      final defaults = e['type'] == 'crop' ? identityCrop : identityColorBasic;
      final t = localTime ?? Q.of(0);
      p = {
        for (final k in defaults.keys)
          k: rasterValueAt(e, k, t, points: points),
      };
      // Independent curves may cross after interpolation: fail closed, never
      // clamp or swap, identically for preview and export.
      validateStaticRaster(e['type'] as String, Map<String, dynamic>.from(p));
    } else {
      p = (e['parameters'] as Map).map(
        (k, v) => MapEntry(k as String, (v as num).toDouble()),
      );
    }
    final defaults = e['type'] == 'crop' ? identityCrop : identityColorBasic;
    if (defaults.keys.any((k) => p[k] != defaults[k])) {
      result[e['type'] as String] = p;
    }
  }
  return result.isEmpty ? null : captureRasterEffects(result);
}
