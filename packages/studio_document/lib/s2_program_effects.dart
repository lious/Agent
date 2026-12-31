import 'package:studio_contracts/studio_contracts.dart';

/// S2-admitted effect types that already flow through TimelineVideoGraph →
/// native/static-raster → S1 encode path (same program compositor).
const s2AdmittedEffectTypes = {
  'crop',
  'colorBasic',
  'opacity',
  'transform2d',
  // Design 3.11 item 9: file LUT enters the same compositor (Dart apply
  // before captions). Not ffmpeg lut3d.
  'lut',
  'lut3d',
  'fileLut',
};

/// S2-admitted transition kinds drawn into program frames (dissolve list +
/// luma wipe / push as separate sequence effects). Other kinds refuse honestly.
const s2AdmittedTransitionKinds = {'dissolve'};

/// Admit S2 program-compositor effect/transition surface.
///
/// File LUT (`lut` / `lut3d` / `fileLut`) is admitted for the same program
/// compositor (design 3.11 item 9); missing cube bytes refuse with
/// [S2_LUT_CUBE_UNAVAILABLE] at compose time. Transition kinds other than
/// dissolve (luma wipe / push are separate via [hasLumaWipe]/[hasPushTransition])
/// refuse [S2_TRANSITION_KIND_UNSUPPORTED]. Not a claim of preview/export parity.
void admitS2ProgramEffects({
  required Iterable<String> effectTypes,
  required Iterable<String> transitionKinds,
  required bool hasLumaWipe,
  bool hasPushTransition = false,
  bool hasSlideTransition = false,
  bool hasWipeTransition = false,
  bool hasDipToColorTransition = false,
  bool hasIrisWipeTransition = false,
  bool hasClockWipeTransition = false,
  bool hasZoomTransition = false,
}) {
  for (final t in effectTypes) {
    // Types that start with "lut" but are not the admitted names still refuse.
    if (t.startsWith('lut') && !s2AdmittedEffectTypes.contains(t)) {
      throw const StudioException('S2_EFFECT_TYPE_UNSUPPORTED');
    }
    if (!s2AdmittedEffectTypes.contains(t)) {
      // Unknown visual effect on the S2 surface — honest refuse.
      throw const StudioException('S2_EFFECT_TYPE_UNSUPPORTED');
    }
  }
  for (final k in transitionKinds) {
    if (!s2AdmittedTransitionKinds.contains(k)) {
      throw const StudioException('S2_TRANSITION_KIND_UNSUPPORTED');
    }
  }
  // hasLumaWipe / hasPushTransition / hasSlideTransition are admitted (native nodes); no extra check.
}

/// Collect effect types / transition kinds from a project JSON for [admitS2ProgramEffects].
void admitS2ProgramEffectsFromProjectJson(Map<String, dynamic> project) {
  final types = <String>{
    for (final e in project['effects'] as List? ?? const [])
      if (e is Map && e['enabled'] != false && e['type'] is String)
        e['type'] as String,
  };
  // Visual set S2 cares about. Audio gain etc. ignored. Luma wipe / push
  // plugin ids are tracked separately from the colorBasic/crop admit set.
  const lumaIds = {'studio.fx/lumaWipe', 'lumaWipe', 'luma_wipe'};
  const pushIds = {
    'studio.fx/pushTransition',
    'pushTransition',
    'push_transition',
  };
  const slideIds = {
    'studio.fx/slideTransition',
    'slideTransition',
    'slide_transition',
  };
  const wipeIds = {
    'studio.fx/wipeTransition',
    'wipeTransition',
    'wipe_transition',
  };
  const dipToColorIds = {
    'studio.fx/dipToColorTransition',
    'dipToColorTransition',
    'dip_to_color_transition',
  };
  const irisWipeIds = {
    'studio.fx/irisWipeTransition',
    'irisWipeTransition',
    'iris_wipe_transition',
  };
  const clockWipeIds = {
    'studio.fx/clockWipeTransition',
    'clockWipeTransition',
    'clock_wipe_transition',
  };
  const zoomIds = {
    'studio.fx/zoomTransition',
    'zoomTransition',
    'zoom_transition',
  };
  final visual = <String>[
    for (final t in types)
      if (t == 'crop' ||
          t == 'colorBasic' ||
          t == 'opacity' ||
          t == 'transform2d' ||
          t == 'lut' ||
          t == 'lut3d' ||
          t == 'fileLut' ||
          t.startsWith('lut') ||
          lumaIds.contains(t) ||
          pushIds.contains(t) ||
          slideIds.contains(t) ||
          wipeIds.contains(t) ||
          dipToColorIds.contains(t) ||
          irisWipeIds.contains(t) ||
          clockWipeIds.contains(t) ||
          zoomIds.contains(t))
        t,
  ];
  final forAdmit = [
    for (final t in visual)
      if (!lumaIds.contains(t) &&
          !pushIds.contains(t) &&
          !slideIds.contains(t) &&
          !wipeIds.contains(t) &&
          !dipToColorIds.contains(t) &&
          !irisWipeIds.contains(t) &&
          !clockWipeIds.contains(t) &&
          !zoomIds.contains(t))
        t,
  ];
  final kinds = <String>[
    for (final t in project['transitions'] as List? ?? const [])
      // audioEqualPower is an audio-only transition rendered by the program
      // audio pipeline; it never draws into program frames.
      if (t is Map && t['kind'] is String && t['kind'] != 'audioEqualPower')
        t['kind'] as String,
  ];
  final hasLuma = visual.any(lumaIds.contains);
  final hasPush = visual.any(pushIds.contains);
  final hasSlide = visual.any(slideIds.contains);
  final hasWipe = visual.any(wipeIds.contains);
  final hasDipToColor = visual.any(dipToColorIds.contains);
  final hasIrisWipe = visual.any(irisWipeIds.contains);
  final hasClockWipe = visual.any(clockWipeIds.contains);
  final hasZoom = visual.any(zoomIds.contains);
  admitS2ProgramEffects(
    effectTypes: forAdmit,
    transitionKinds: kinds,
    hasLumaWipe: hasLuma,
    hasPushTransition: hasPush,
    hasSlideTransition: hasSlide,
    hasWipeTransition: hasWipe,
    hasDipToColorTransition: hasDipToColor,
    hasIrisWipeTransition: hasIrisWipe,
    hasClockWipeTransition: hasClockWipe,
    hasZoomTransition: hasZoom,
  );
}
