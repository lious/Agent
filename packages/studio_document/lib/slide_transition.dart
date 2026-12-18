import 'package:studio_contracts/studio_contracts.dart';

import 'luma_wipe.dart';
import 'push_transition.dart';
import 'speed_curve.dart';
import 'time.dart';

/// Registered plugin studio.fx/slideTransition@1.0.0 (plan 2026-12-17 G6).
/// Sequence-owned effect plugin (push/luma wipe precedent), not a Transition.kind.
/// Geometry: outgoing clip stays fixed; incoming covers by sliding in.
const slideTransitionEffectType = 'studio.fx/slideTransition';
const slideTransitionPluginVersion = '1.0.0';
const slideTransitionRequiredFeature = 'studio.craft.slide-transition.v1';

const slideTransitionDirections = {'left', 'right', 'up', 'down'};
const slideTransitionDefaultDirection = 'left';

const slideTransitionCpuReferenceEnabled = true;

bool slideTransitionBackendEnabled(String backend) =>
    backend == 'cpu' && slideTransitionCpuReferenceEnabled;

bool isSlideTransitionEffect(Map effect) =>
    effect['type'] == slideTransitionEffectType;

List<Map> slideTransitionEffects(Map<String, dynamic> d) => [
  for (final e in d['effects'] as List)
    if (isSlideTransitionEffect(e as Map)) e,
];

bool hasSlideTransitionEffects(Map<String, dynamic> d) =>
    (d['effects'] as List).any((e) => isSlideTransitionEffect(e as Map));

/// Progress p=clamp((t-(cut-before))/(before+after),0,1). Same as luma wipe / push.
Q slideTransitionProgress(Q time, Q cut, Q before, Q after) =>
    lumaWipeProgress(time, cut, before, after);

/// Even-pixel displacement: `2 * round_half_even(p * extent / 2)`.
/// Same formula as push; extent is canvas W (horizontal) or H (vertical).
int slideEvenDisplacement({required double p, required int extent}) =>
    pushEvenDisplacement(p: p, extent: extent);

void requireClosedSlideParameters(Map parameters) {
  const required = {
    'sequenceId',
    'trackId',
    'leftClipId',
    'rightClipId',
    'cut',
    'before',
    'after',
    'direction',
  };
  if (parameters.length != required.length ||
      !required.every(parameters.containsKey)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final direction = parameters['direction'];
  if (direction is! String || !slideTransitionDirections.contains(direction)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  for (final id in ['sequenceId', 'trackId', 'leftClipId', 'rightClipId']) {
    if (parameters[id] is! String || (parameters[id] as String).isEmpty) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
  }
}

Q slideParamTime(Map parameters, String key) =>
    Q.fromJson(Map<String, dynamic>.from(parameters[key] as Map));

bool isAdmittedSequenceSlideTransition(Map<String, dynamic> d, Map effect) {
  if (!isSlideTransitionEffect(effect)) return false;
  final seq = d['sequences'][0];
  return effect['pluginVersion'] == slideTransitionPluginVersion &&
      effect['owner']['kind'] == 'sequence' &&
      effect['owner']['id'] == seq['id'] &&
      (effect['extensions'] as Map).isEmpty &&
      (effect['keyframes'] as List).isEmpty;
}

void requireSlideTransitionProfile(Map<String, dynamic> d) {
  final effects = slideTransitionEffects(d);
  if (effects.isEmpty) return;
  if (!slideTransitionBackendEnabled('cpu')) {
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

  for (final effect in effects) {
    if (!isAdmittedSequenceSlideTransition(d, effect)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final p = Map<String, dynamic>.from(effect['parameters'] as Map);
    requireClosedSlideParameters(p);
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
    final cut = slideParamTime(p, 'cut');
    final before = slideParamTime(p, 'before');
    final after = slideParamTime(p, 'after');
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
    // Mutual exclusion with dissolve / luma wipe / push / other slide.
    for (final other in d['effects'] as List) {
      final e = other as Map;
      if (identical(e, effect)) continue;
      if (!isLumaWipeEffect(e) &&
          !isPushTransitionEffect(e) &&
          !isSlideTransitionEffect(e) &&
          e['type'] != 'studio.fx/wipeTransition' &&
          e['type'] != 'studio.fx/dipToColorTransition' &&
          e['type'] != 'studio.fx/irisWipeTransition' &&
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

final class SlideTransitionSample {
  const SlideTransitionSample({
    required this.progress,
    required this.direction,
  });
  final Q progress;
  final String direction;
  Map<String, Object> toRecipe() => {
    'p': progress.toJson(),
    'direction': direction,
  };
}
