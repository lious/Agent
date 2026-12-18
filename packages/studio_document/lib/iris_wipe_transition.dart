import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'dip_to_color_transition.dart';
import 'luma_wipe.dart';
import 'push_transition.dart';
import 'slide_transition.dart';
import 'speed_curve.dart';
import 'time.dart';
import 'wipe_transition.dart';

/// Registered plugin studio.fx/irisWipeTransition@1.0.0 (plan 2026-12-18 G9).
/// Sequence-owned effect plugin (luma wipe / push / slide / wipe / dipToColor
/// precedent), not a Transition.kind.
/// Geometry: hard-edged centered Euclidean circle (pixel center (x+0.5, y+0.5)
/// vs canvas center (W*0.5, H*0.5), R_max = hypot(W*0.5, H*0.5)), 4-quadrant
/// mirror symmetric, zero feathering, zero translation.
const irisWipeTransitionEffectType = 'studio.fx/irisWipeTransition';
const irisWipeTransitionPluginVersion = '1.0.0';
const irisWipeTransitionRequiredFeature =
    'studio.craft.iris-wipe-transition.v1';

const irisWipeTransitionModes = <String>{'open', 'close'};
const irisWipeTransitionDefaultMode = 'open';

const irisWipeTransitionCpuReferenceEnabled = true;

bool irisWipeTransitionBackendEnabled(String backend) =>
    backend == 'cpu' && irisWipeTransitionCpuReferenceEnabled;

bool isIrisWipeTransitionEffect(Map effect) =>
    effect['type'] == irisWipeTransitionEffectType;

List<Map> irisWipeTransitionEffects(Map<String, dynamic> d) => [
  for (final e in d['effects'] as List)
    if (isIrisWipeTransitionEffect(e as Map)) e,
];

bool hasIrisWipeTransitionEffects(Map<String, dynamic> d) =>
    (d['effects'] as List).any((e) => isIrisWipeTransitionEffect(e as Map));

/// Progress p=clamp((t-(cut-before))/(before+after),0,1). Same as luma/push/slide/wipe/dipToColor.
Q irisWipeTransitionProgress(Q time, Q cut, Q before, Q after) =>
    lumaWipeProgress(time, cut, before, after);

/// Validates mode ∈ {'open', 'close'}.
String requireValidIrisWipeMode(Object? raw) {
  if (raw is! String || !irisWipeTransitionModes.contains(raw)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  return raw;
}

/// Pure-Dart reference predicate matching native render_iris_wipe_frame:
/// returns true if pixel (x, y) selects incoming clip B, false if outgoing A.
bool irisWipeSelectsIncoming(
  int x,
  int y,
  int width,
  int height,
  double p,
  String mode,
) {
  requireValidIrisWipeMode(mode);
  if (!p.isFinite || p < 0.0 || p > 1.0 || width <= 0 || height <= 0) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (p <= 0.0) return false;
  if (p >= 1.0) return true;
  final cx = width * 0.5;
  final cy = height * 0.5;
  final rMax = math.sqrt(cx * cx + cy * cy);
  final isOpen = mode == 'open';
  final radius = isOpen ? (p * rMax) : ((1.0 - p) * rMax);
  final r2 = radius * radius;
  final dx = (x + 0.5) - cx;
  final dy = (y + 0.5) - cy;
  final d2 = dx * dx + dy * dy;
  return isOpen ? (d2 <= r2) : (d2 > r2);
}

void requireClosedIrisWipeParameters(Map parameters) {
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
  requireValidIrisWipeMode(parameters['mode']);
  for (final id in ['sequenceId', 'trackId', 'leftClipId', 'rightClipId']) {
    if (parameters[id] is! String || (parameters[id] as String).isEmpty) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
  }
}

Q irisWipeParamTime(Map parameters, String key) =>
    Q.fromJson(Map<String, dynamic>.from(parameters[key] as Map));

bool isAdmittedSequenceIrisWipeTransition(
  Map<String, dynamic> d,
  Map effect,
) {
  if (!isIrisWipeTransitionEffect(effect)) return false;
  final seq = d['sequences'][0];
  return effect['pluginVersion'] == irisWipeTransitionPluginVersion &&
      effect['owner']['kind'] == 'sequence' &&
      effect['owner']['id'] == seq['id'] &&
      (effect['extensions'] as Map).isEmpty &&
      (effect['keyframes'] as List).isEmpty;
}

void requireIrisWipeTransitionProfile(Map<String, dynamic> d) {
  final effects = irisWipeTransitionEffects(d);
  if (effects.isEmpty) return;
  if (!irisWipeTransitionBackendEnabled('cpu')) {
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

  // Register existing non-iris transition windows on each track so any
  // same-track cross-type overlap with irisWipe refuses UNSUPPORTED_EDIT_TECHNIQUE.
  for (final other in d['effects'] as List) {
    final e = other as Map;
    if (!isLumaWipeEffect(e) &&
        !isPushTransitionEffect(e) &&
        !isSlideTransitionEffect(e) &&
        !isWipeTransitionEffect(e) &&
        !isDipToColorTransitionEffect(e) &&
        e['type'] != 'studio.fx/clockWipeTransition' &&
        e['type'] != 'studio.fx/zoomTransition') {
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
    if (!isAdmittedSequenceIrisWipeTransition(d, effect)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final p = Map<String, dynamic>.from(effect['parameters'] as Map);
    requireClosedIrisWipeParameters(p);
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
    final cut = irisWipeParamTime(p, 'cut');
    final before = irisWipeParamTime(p, 'before');
    final after = irisWipeParamTime(p, 'after');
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
    // 7-way mutual exclusion: dissolve / lumaWipe / push / slide / wipe / dipToColor / other irisWipe.
    for (final other in d['effects'] as List) {
      final e = other as Map;
      if (identical(e, effect)) continue;
      if (!isLumaWipeEffect(e) &&
          !isPushTransitionEffect(e) &&
          !isSlideTransitionEffect(e) &&
          !isWipeTransitionEffect(e) &&
          !isDipToColorTransitionEffect(e) &&
          !isIrisWipeTransitionEffect(e) &&
          e['type'] != 'studio.fx/clockWipeTransition' &&
          e['type'] != 'studio.fx/zoomTransition') {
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

final class IrisWipeTransitionSample {
  const IrisWipeTransitionSample({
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
