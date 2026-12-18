import 'package:studio_contracts/studio_contracts.dart';

import 'luma_wipe.dart';
import 'push_transition.dart';
import 'slide_transition.dart';
import 'speed_curve.dart';
import 'time.dart';
import 'wipe_transition.dart';

/// Registered plugin studio.fx/dipToColorTransition@1.0.0 (plan 2026-12-18 G8).
/// Sequence-owned effect plugin (luma wipe / push / slide / wipe precedent),
/// not a Transition.kind.
/// Optics: two-phase scene-linear BT.709 blend:
///   p in [0, 0.5]: left clip fades into solid colorRgb (pure color at p=0.5)
///   p in (0.5, 1]: solid colorRgb fades into right clip.
const dipToColorTransitionEffectType = 'studio.fx/dipToColorTransition';
const dipToColorTransitionPluginVersion = '1.0.0';
const dipToColorTransitionRequiredFeature =
    'studio.craft.dip-to-color-transition.v1';

const dipToColorBlackRgb = <int>[0, 0, 0];
const dipToColorWhiteRgb = <int>[255, 255, 255];
const dipToColorDefaultRgb = dipToColorBlackRgb;

const dipToColorTransitionCpuReferenceEnabled = true;

bool dipToColorTransitionBackendEnabled(String backend) =>
    backend == 'cpu' && dipToColorTransitionCpuReferenceEnabled;

bool isDipToColorTransitionEffect(Map effect) =>
    effect['type'] == dipToColorTransitionEffectType;

List<Map> dipToColorTransitionEffects(Map<String, dynamic> d) => [
  for (final e in d['effects'] as List)
    if (isDipToColorTransitionEffect(e as Map)) e,
];

bool hasDipToColorTransitionEffects(Map<String, dynamic> d) =>
    (d['effects'] as List).any((e) => isDipToColorTransitionEffect(e as Map));

/// Progress p=clamp((t-(cut-before))/(before+after),0,1). Same as luma/push/slide/wipe.
Q dipToColorTransitionProgress(Q time, Q cut, Q before, Q after) =>
    lumaWipeProgress(time, cut, before, after);

final class DipToColorPhaseWeights {
  const DipToColorPhaseWeights({
    required this.phase,
    required this.leftWeight,
    required this.colorWeight,
    required this.rightWeight,
  });

  final int phase;
  final double leftWeight;
  final double colorWeight;
  final double rightWeight;
}

/// Two-phase weights for pure-Dart verification and spec alignment.
/// p <= 0.5: phase 1 (left -> solid color; exact midpoint p == 0.5 is 100% color).
/// p > 0.5:  phase 2 (solid color -> right).
DipToColorPhaseWeights dipToColorPhaseWeights(double p) {
  if (!p.isFinite || p < 0.0 || p > 1.0) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (p <= 0.5) {
    final colorWeight = p * 2.0;
    return DipToColorPhaseWeights(
      phase: 1,
      leftWeight: 1.0 - colorWeight,
      colorWeight: colorWeight,
      rightWeight: 0.0,
    );
  }
  final rightWeight = (p - 0.5) * 2.0;
  return DipToColorPhaseWeights(
    phase: 2,
    leftWeight: 0.0,
    colorWeight: 1.0 - rightWeight,
    rightWeight: rightWeight,
  );
}

/// Validates and copies a 3-element 0..255 integer RGB list.
/// Strictly rejects non-List, length != 3, doubles, bools, or out-of-range ints.
List<int> requireValidDipToColorRgb(Object? raw) {
  if (raw is! List || raw.length != 3) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final out = <int>[];
  for (final c in raw) {
    if (c is! int || c < 0 || c > 255) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    out.add(c);
  }
  return List<int>.unmodifiable(out);
}

bool dipToColorRgbEquals(Object? a, List<int> b) {
  if (a is! List || a.length != 3 || b.length != 3) return false;
  return a[0] is int &&
      a[1] is int &&
      a[2] is int &&
      a[0] == b[0] &&
      a[1] == b[1] &&
      a[2] == b[2];
}

void requireClosedDipToColorParameters(Map parameters) {
  const required = {
    'sequenceId',
    'trackId',
    'leftClipId',
    'rightClipId',
    'cut',
    'before',
    'after',
    'colorRgb',
  };
  if (parameters.length != required.length ||
      !required.every(parameters.containsKey)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  requireValidDipToColorRgb(parameters['colorRgb']);
  for (final id in ['sequenceId', 'trackId', 'leftClipId', 'rightClipId']) {
    if (parameters[id] is! String || (parameters[id] as String).isEmpty) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
  }
}

Q dipToColorParamTime(Map parameters, String key) =>
    Q.fromJson(Map<String, dynamic>.from(parameters[key] as Map));

bool isAdmittedSequenceDipToColorTransition(
  Map<String, dynamic> d,
  Map effect,
) {
  if (!isDipToColorTransitionEffect(effect)) return false;
  final seq = d['sequences'][0];
  return effect['pluginVersion'] == dipToColorTransitionPluginVersion &&
      effect['owner']['kind'] == 'sequence' &&
      effect['owner']['id'] == seq['id'] &&
      (effect['extensions'] as Map).isEmpty &&
      (effect['keyframes'] as List).isEmpty;
}

void requireDipToColorTransitionProfile(Map<String, dynamic> d) {
  final effects = dipToColorTransitionEffects(d);
  if (effects.isEmpty) return;
  if (!dipToColorTransitionBackendEnabled('cpu')) {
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
    if (!isAdmittedSequenceDipToColorTransition(d, effect)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final p = Map<String, dynamic>.from(effect['parameters'] as Map);
    requireClosedDipToColorParameters(p);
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
    final cut = dipToColorParamTime(p, 'cut');
    final before = dipToColorParamTime(p, 'before');
    final after = dipToColorParamTime(p, 'after');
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
    // Mutual exclusion with dissolve / luma wipe / push / slide / wipe / other dipToColor.
    for (final other in d['effects'] as List) {
      final e = other as Map;
      if (identical(e, effect)) continue;
      if (!isLumaWipeEffect(e) &&
          !isPushTransitionEffect(e) &&
          !isSlideTransitionEffect(e) &&
          !isWipeTransitionEffect(e) &&
          !isDipToColorTransitionEffect(e) &&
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

final class DipToColorTransitionSample {
  const DipToColorTransitionSample({
    required this.progress,
    required this.colorRgb,
  });
  final Q progress;
  final List<int> colorRgb;
  Map<String, Object> toRecipe() => {
    'p': progress.toJson(),
    'colorRgb': colorRgb,
  };
}
