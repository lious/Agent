import 'package:studio_contracts/studio_contracts.dart';

import 'clock_wipe_transition.dart';
import 'dip_to_color_transition.dart';
import 'iris_wipe_transition.dart';
import 'luma_wipe.dart';
import 'push_transition.dart';
import 'slide_transition.dart';
import 'speed_curve.dart';
import 'time.dart';
import 'wipe_transition.dart';

/// Registered plugin studio.fx/zoomTransition@1.0.0 (plan 2026-12-18 G11).
/// Sequence-owned effect plugin (luma wipe / push / slide / wipe / dipToColor /
/// irisWipe / clockWipe precedent), not a Transition.kind.
/// Geometry: clean bilinear center scaling (fixed max scale Z = 2.0, zero
/// motion/radial blur) + linear-light cross-dissolve.
const zoomTransitionEffectType = 'studio.fx/zoomTransition';
const zoomTransitionPluginVersion = '1.0.0';
const zoomTransitionRequiredFeature = 'studio.craft.zoom-transition.v1';

const zoomTransitionModes = <String>{'zoomIn', 'zoomOut'};
const zoomTransitionDefaultMode = 'zoomIn';
const zoomTransitionMaxScale = 2.0;

const zoomTransitionCpuReferenceEnabled = true;

bool zoomTransitionBackendEnabled(String backend) =>
    backend == 'cpu' && zoomTransitionCpuReferenceEnabled;

bool isZoomTransitionEffect(Map effect) =>
    effect['type'] == zoomTransitionEffectType;

List<Map> zoomTransitionEffects(Map<String, dynamic> d) => [
  for (final e in d['effects'] as List)
    if (isZoomTransitionEffect(e as Map)) e,
];

bool hasZoomTransitionEffects(Map<String, dynamic> d) =>
    (d['effects'] as List).any((e) => isZoomTransitionEffect(e as Map));

/// Progress p=clamp((t-(cut-before))/(before+after),0,1).
Q zoomTransitionProgress(Q time, Q cut, Q before, Q after) =>
    lumaWipeProgress(time, cut, before, after);

/// Validates mode ∈ {'zoomIn', 'zoomOut'}.
String requireValidZoomMode(Object? raw) {
  if (raw is! String || !zoomTransitionModes.contains(raw)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  return raw;
}

/// Computes outgoing A scale sA(p) and incoming B scale sB(p) for fixed Z = 2.0.
({double scaleA, double scaleB}) zoomTransitionScales(double p, String mode) {
  requireValidZoomMode(mode);
  if (!p.isFinite || p < 0.0 || p > 1.0) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  const z = zoomTransitionMaxScale;
  if (mode == 'zoomIn') {
    return (
      scaleA: 1.0 + (z - 1.0) * p,
      scaleB: z - (z - 1.0) * p,
    );
  }
  const invZ = 1.0 / z;
  return (
    scaleA: 1.0 - (1.0 - invZ) * p,
    scaleB: invZ + (1.0 - invZ) * p,
  );
}

/// Pixel-center sampling coordinates matching native render_opacity_frame /
/// render_zoom_frame: u = ((x + 0.5) - cx) / s + cx - 0.5.
({double u, double v}) zoomTransitionSampleCoords(
  int x,
  int y,
  int width,
  int height,
  double scale,
) {
  if (width <= 0 || height <= 0 || !scale.isFinite || scale <= 0.0) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final cx = width * 0.5;
  final cy = height * 0.5;
  return (
    u: ((x + 0.5) - cx) / scale + cx - 0.5,
    v: ((y + 0.5) - cy) / scale + cy - 0.5,
  );
}

/// Pure-Dart reference bilinear sampling in linear light; out-of-source
/// neighbours contribute 0 (black), matching native render_zoom_frame.
List<double> zoomTransitionSampleLinearBilinear(
  List<double> bufferRgb,
  int width,
  int height,
  double u,
  double v,
) {
  if (width <= 0 || height <= 0 || bufferRgb.length < width * height * 3) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final rgb = <double>[0.0, 0.0, 0.0];
  if (u > -1.0 && v > -1.0 && u < width && v < height) {
    final ix = u.floor();
    final iy = v.floor();
    final fx = u - ix;
    final fy = v - iy;
    for (var j = 0; j < 2; j++) {
      for (var i = 0; i < 2; i++) {
        final px = ix + i;
        final py = iy + j;
        if (px < 0 || py < 0 || px >= width || py >= height) continue;
        final w = (i == 1 ? fx : 1.0 - fx) * (j == 1 ? fy : 1.0 - fy);
        final off = (py * width + px) * 3;
        rgb[0] += w * bufferRgb[off];
        rgb[1] += w * bufferRgb[off + 1];
        rgb[2] += w * bufferRgb[off + 2];
      }
    }
  }
  return rgb;
}

/// Pure-Dart reference pixel blend matching native render_zoom_frame.
List<double> zoomTransitionBlendPixelLinear(
  List<double> bufferA,
  List<double> bufferB,
  int x,
  int y,
  int width,
  int height,
  double p,
  String mode,
) {
  requireValidZoomMode(mode);
  if (!p.isFinite ||
      p < 0.0 ||
      p > 1.0 ||
      width <= 0 ||
      height <= 0 ||
      x < 0 ||
      y < 0 ||
      x >= width ||
      y >= height) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final off = (y * width + x) * 3;
  if (p <= 0.0) {
    return [bufferA[off], bufferA[off + 1], bufferA[off + 2]];
  }
  if (p >= 1.0) {
    return [bufferB[off], bufferB[off + 1], bufferB[off + 2]];
  }
  final scales = zoomTransitionScales(p, mode);
  final coordA = zoomTransitionSampleCoords(x, y, width, height, scales.scaleA);
  final coordB = zoomTransitionSampleCoords(x, y, width, height, scales.scaleB);
  final a = zoomTransitionSampleLinearBilinear(
    bufferA,
    width,
    height,
    coordA.u,
    coordA.v,
  );
  final b = zoomTransitionSampleLinearBilinear(
    bufferB,
    width,
    height,
    coordB.u,
    coordB.v,
  );
  final invP = 1.0 - p;
  return [
    invP * a[0] + p * b[0],
    invP * a[1] + p * b[1],
    invP * a[2] + p * b[2],
  ];
}

void requireClosedZoomParameters(Map parameters) {
  const required = {
    'sequenceId',
    'trackId',
    'leftClipId',
    'rightClipId',
    'cut',
    'before',
    'after',
    'mode',
  };
  if (parameters.length != required.length ||
      !required.every(parameters.containsKey)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  requireValidZoomMode(parameters['mode']);
  for (final id in ['sequenceId', 'trackId', 'leftClipId', 'rightClipId']) {
    if (parameters[id] is! String || (parameters[id] as String).isEmpty) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
  }
}

Q zoomParamTime(Map parameters, String key) =>
    Q.fromJson(Map<String, dynamic>.from(parameters[key] as Map));

bool isAdmittedSequenceZoomTransition(
  Map<String, dynamic> d,
  Map effect,
) {
  if (!isZoomTransitionEffect(effect)) return false;
  final seq = d['sequences'][0];
  return effect['pluginVersion'] == zoomTransitionPluginVersion &&
      effect['owner']['kind'] == 'sequence' &&
      effect['owner']['id'] == seq['id'] &&
      (effect['extensions'] as Map).isEmpty &&
      (effect['keyframes'] as List).isEmpty;
}

void requireZoomTransitionProfile(Map<String, dynamic> d) {
  final effects = zoomTransitionEffects(d);
  if (effects.isEmpty) return;
  if (!zoomTransitionBackendEnabled('cpu')) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final seq = d['sequences'][0];
  final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
  final tracks = {for (final t in seq['tracks']) t['id']: t};
  final clips = {
    for (final t in seq['tracks'])
      for (final c in t['items']) c['id']: c,
  };
  final assets = {for (final a in d['assets'] as List) a['id']: a};
  final windows = <String, List<TimeRange>>{};
  void occupy(String trackId, TimeRange window) {
    final list = windows.putIfAbsent(trackId, () => []);
    for (final existing in list) {
      if (lumaWindowsOverlap(existing, window)) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    list.add(window);
  }

  // Register existing non-zoom transition windows on each track so any
  // same-track cross-type overlap with zoom refuses UNSUPPORTED_EDIT_TECHNIQUE.
  for (final other in d['effects'] as List) {
    final e = other as Map;
    if (!isLumaWipeEffect(e) &&
        !isPushTransitionEffect(e) &&
        !isSlideTransitionEffect(e) &&
        !isWipeTransitionEffect(e) &&
        !isDipToColorTransitionEffect(e) &&
        !isIrisWipeTransitionEffect(e) &&
        !isClockWipeTransitionEffect(e)) {
      continue;
    }
    final op = e['parameters'] as Map?;
    if (op == null ||
        op['trackId'] is! String ||
        op['cut'] is! Map ||
        op['before'] is! Map ||
        op['after'] is! Map) {
      continue;
    }
    final oCut = Q.fromJson(Map<String, dynamic>.from(op['cut'] as Map));
    final oBefore = Q.fromJson(Map<String, dynamic>.from(op['before'] as Map));
    final oAfter = Q.fromJson(Map<String, dynamic>.from(op['after'] as Map));
    windows.putIfAbsent(op['trackId'] as String, () => []).add(
      lumaWindow(oCut, oBefore, oAfter),
    );
  }
  for (final t in d['transitions'] as List? ?? const []) {
    final tr = t as Map;
    final left = clips[tr['leftClipId']];
    if (left == null || tr['duration'] is! Map) continue;
    final trackId = left['trackId'] as String?;
    if (trackId == null) continue;
    final cut =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final dur = Q.fromJson(Map<String, dynamic>.from(tr['duration'] as Map));
    final half = dur / Q.of(2);
    windows.putIfAbsent(trackId, () => []).add(lumaWindow(cut, half, half));
  }

  for (final effect in effects) {
    if (!isAdmittedSequenceZoomTransition(d, effect)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final p = Map<String, dynamic>.from(effect['parameters'] as Map);
    requireClosedZoomParameters(p);
    final left = clips[p['leftClipId']];
    final right = clips[p['rightClipId']];
    final track = tracks[p['trackId']];
    if (left == null || right == null || track == null) {
      throw const StudioException('REF_NOT_FOUND');
    }
    if (track['sequenceId'] != p['sequenceId'] ||
        left['trackId'] != track['id'] ||
        right['trackId'] != track['id']) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final cut = zoomParamTime(p, 'cut');
    final before = zoomParamTime(p, 'before');
    final after = zoomParamTime(p, 'after');
    if (before < Q.of(0) || after < Q.of(0) || before + after <= Q.of(0)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    for (final q in [cut, before, after]) {
      if (fps.quantize(q, Rounding.tiesToEven) != q) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    final leftEnd =
        Q.fromJson(left['timelineRange']['start']) +
        Q.fromJson(left['timelineRange']['duration']);
    final rightStart = Q.fromJson(right['timelineRange']['start']);
    if (leftEnd != cut || rightStart != cut) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    // 9-way mutual exclusion: dissolve / lumaWipe / push / slide / wipe /
    // dipToColor / irisWipe / clockWipe / other zoom.
    for (final other in d['effects'] as List) {
      final e = other as Map;
      if (identical(e, effect)) continue;
      if (!isLumaWipeEffect(e) &&
          !isPushTransitionEffect(e) &&
          !isSlideTransitionEffect(e) &&
          !isWipeTransitionEffect(e) &&
          !isDipToColorTransitionEffect(e) &&
          !isIrisWipeTransitionEffect(e) &&
          !isClockWipeTransitionEffect(e) &&
          !isZoomTransitionEffect(e)) {
        continue;
      }
      final op = e['parameters'] as Map?;
      if (op == null) continue;
      if (op['leftClipId'] == p['leftClipId'] &&
          op['rightClipId'] == p['rightClipId']) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    for (final t in d['transitions'] as List? ?? const []) {
      final tr = t as Map;
      if (tr['leftClipId'] == p['leftClipId'] &&
          tr['rightClipId'] == p['rightClipId']) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    for (final clip in [left, right]) {
      final tm = clip['timeMap'];
      if (tm['kind'] != 'linear') {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      final rate = Q.fromJson(Map<String, dynamic>.from(tm['rate'] as Map));
      if (rate != Q.of(1)) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (clip['source'] == null || clip['source']['kind'] != 'asset') {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (clipHasSpeedCurveEffect(d, clip['id'] as String)) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    if (!lumaHandlesAvailable(left, right, before, after, assets)) {
      throw const StudioException('HANDLE_UNAVAILABLE');
    }
    occupy(p['trackId'] as String, lumaWindow(cut, before, after));
  }
}

final class ZoomTransitionSample {
  const ZoomTransitionSample({
    required this.progress,
    required this.mode,
  });
  final Q progress;
  final String mode;
  Map<String, Object> toRecipe() => {
    'p': progress.toJson(),
    'mode': mode,
  };
}
