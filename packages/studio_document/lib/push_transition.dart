import 'package:studio_contracts/studio_contracts.dart';

import 'luma_wipe.dart';
import 'speed_curve.dart';
import 'time.dart';

/// Registered plugin studio.fx/pushTransition@1.0.0 (plan 2026-12-17 G2).
/// Sequence-owned effect plugin (luma wipe precedent), not a Transition.kind.
const pushTransitionEffectType = 'studio.fx/pushTransition';
const pushTransitionPluginVersion = '1.0.0';
const pushTransitionRequiredFeature = 'studio.craft.push-transition.v1';

const pushTransitionDirections = {'left', 'right', 'up', 'down'};
const pushTransitionDefaultDirection = 'left';

const pushTransitionCpuReferenceEnabled = true;

bool pushTransitionBackendEnabled(String backend) =>
    backend == 'cpu' && pushTransitionCpuReferenceEnabled;

bool isPushTransitionEffect(Map effect) =>
    effect['type'] == pushTransitionEffectType;

List<Map> pushTransitionEffects(Map<String, dynamic> d) => [
  for (final e in d['effects'] as List)
    if (isPushTransitionEffect(e as Map)) e,
];

bool hasPushTransitionEffects(Map<String, dynamic> d) =>
    (d['effects'] as List).any((e) => isPushTransitionEffect(e as Map));

/// Progress p=clamp((t-(cut-before))/(before+after),0,1). Same as luma wipe.
Q pushTransitionProgress(Q time, Q cut, Q before, Q after) =>
    lumaWipeProgress(time, cut, before, after);

/// Banker's round (half to even). Must match C++ round_half_even for x.5.
int roundHalfEven(double x) {
  final floor = x.floor();
  final frac = x - floor;
  if (frac < 0.5) return floor;
  if (frac > 0.5) return floor + 1;
  return floor.isEven ? floor : floor + 1;
}

/// Even-pixel displacement: `2 * round_half_even(p * extent / 2)`.
/// extent is canvas W (horizontal) or H (vertical); must be even.
int pushEvenDisplacement({required double p, required int extent}) {
  if (extent < 2 || (extent & 1) != 0) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (p <= 0) return 0;
  if (p >= 1) return extent;
  return 2 * roundHalfEven(p * extent / 2.0);
}

void requireClosedPushParameters(Map parameters) {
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
  if (direction is! String || !pushTransitionDirections.contains(direction)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  for (final id in ['sequenceId', 'trackId', 'leftClipId', 'rightClipId']) {
    if (parameters[id] is! String || (parameters[id] as String).isEmpty) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
  }
}

Q pushParamTime(Map parameters, String key) =>
    Q.fromJson(Map<String, dynamic>.from(parameters[key] as Map));

bool isAdmittedSequencePushTransition(Map<String, dynamic> d, Map effect) {
  if (!isPushTransitionEffect(effect)) return false;
  final seq = d['sequences'][0];
  return effect['pluginVersion'] == pushTransitionPluginVersion &&
      effect['owner']['kind'] == 'sequence' &&
      effect['owner']['id'] == seq['id'] &&
      (effect['extensions'] as Map).isEmpty &&
      (effect['keyframes'] as List).isEmpty;
}

void requirePushTransitionProfile(Map<String, dynamic> d) {
  // Features already checked via requireAdmittedRequiredFeatures (patched).
  final effects = pushTransitionEffects(d);
  if (effects.isEmpty) return;
  if (!pushTransitionBackendEnabled('cpu')) {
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
    if (!isAdmittedSequencePushTransition(d, effect)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final p = Map<String, dynamic>.from(effect['parameters'] as Map);
    requireClosedPushParameters(p);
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
    final cut = pushParamTime(p, 'cut');
    final before = pushParamTime(p, 'before');
    final after = pushParamTime(p, 'after');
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
    // Mutual exclusion with dissolve / luma wipe / slide on the same clip pair.
    for (final other in d['effects'] as List) {
      final e = other as Map;
      if (identical(e, effect)) continue;
      final type = e['type'];
      if (!isLumaWipeEffect(e) &&
          type != 'studio.fx/slideTransition' &&
          type != 'studio.fx/wipeTransition' &&
          type != 'studio.fx/dipToColorTransition' &&
          type != 'studio.fx/irisWipeTransition' &&
          type != 'studio.fx/clockWipeTransition' &&
          type != 'studio.fx/zoomTransition') {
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
    // Refuse rate != 1 / speedCurve before handle checks (align luma wipe),
    // so curve clips surface UNSUPPORTED_EDIT_TECHNIQUE rather than
    // HANDLE_UNAVAILABLE from average-rate sourceRange contraction.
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

final class PushTransitionSample {
  const PushTransitionSample({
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
