import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

/// Design §4.7: source-over onto the program canvas.
///
/// Effective coverage is `(sourceAlpha/255) * (opacityQ16/65536)`. Timeline
/// video tracks have no blendMode — do not use image Layer blendMode.
/// opacityQ16 is 0..65536 (full = 65536). Destination alpha is forced opaque
/// (final program canvas stays opaque black underneath).
void sourceOverVideoTrackRgba({
  required Uint8List destination,
  required Uint8List source,
  required int opacityQ16,
}) {
  if (destination.length != source.length) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (opacityQ16 <= 0) return;
  for (var i = 0; i < destination.length; i += 4) {
    final srcA = source[i + 3];
    if (srcA == 0) continue;
    // aQ16 = srcA * opacityQ16 / 255  (0..65536 when both full)
    final aQ16 = (srcA * opacityQ16) ~/ 255;
    if (aQ16 <= 0) continue;
    if (aQ16 >= 65536) {
      destination[i] = source[i];
      destination[i + 1] = source[i + 1];
      destination[i + 2] = source[i + 2];
      destination[i + 3] = 255;
      continue;
    }
    final sr = source[i];
    final sg = source[i + 1];
    final sb = source[i + 2];
    final dr = destination[i];
    final dg = destination[i + 1];
    final db = destination[i + 2];
    destination[i] =
        ((sr * aQ16 + dr * (65536 - aQ16)) ~/ 65536).clamp(0, 255);
    destination[i + 1] =
        ((sg * aQ16 + dg * (65536 - aQ16)) ~/ 65536).clamp(0, 255);
    destination[i + 2] =
        ((sb * aQ16 + db * (65536 - aQ16)) ~/ 65536).clamp(0, 255);
    destination[i + 3] = 255;
  }
}

/// Opaque black program canvas (design sequence backgroundRGBA [0,0,0,1]).
Uint8List opaqueBlackProgramRgba(int width, int height) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  final rgba = Uint8List(width * height * 4);
  for (var i = 3; i < rgba.length; i += 4) {
    rgba[i] = 255;
  }
  return rgba;
}


/// Force [clipId] opacity effect to full (value=1, no keyframes) so native
/// preview does not composite clip opacity onto opaque black before multi-track
/// [sourceOverVideoTrackRgba] applies the sampled opacityQ16 once (design §4.7).
Map<String, dynamic> projectJsonWithFullOpacityForTrackStack(
  Map<String, dynamic> projectJson, {
  required String clipId,
}) {
  final d = Map<String, dynamic>.from(projectJson);
  final rawEffects = d['effects'];
  if (rawEffects is! List) return d;
  final effects = <Map<String, dynamic>>[];
  for (final raw in rawEffects) {
    if (raw is! Map) continue;
    final e = Map<String, dynamic>.from(raw);
    final owner = e['owner'];
    if (e['type'] == 'opacity' && owner is Map && owner['id'] == clipId) {
      e['parameters'] = {
        ...Map<String, dynamic>.from((e['parameters'] as Map?) ?? const {}),
        'value': 1.0,
      };
      e['keyframes'] = <dynamic>[];
      e['enabled'] = true;
    }
    effects.add(e);
  }
  d['effects'] = effects;
  return d;
}

/// Keep non-video tracks; replace video tracks with the single [videoTrack].
Map<String, dynamic> projectJsonWithSingleVideoTrack({
  required Map<String, dynamic> projectJson,
  required Map<String, dynamic> videoTrack,
}) {
  final d = Map<String, dynamic>.from(projectJson);
  final sequences = (d['sequences'] as List).map((s) {
    final seq = Map<String, dynamic>.from(s as Map);
    final tracks = (seq['tracks'] as List).map((t) {
      final track = Map<String, dynamic>.from(t as Map);
      return track;
    }).toList();
    final kept = <Map<String, dynamic>>[
      for (final t in tracks)
        if (t['kind'] != 'video') Map<String, dynamic>.from(t),
      Map<String, dynamic>.from(videoTrack),
    ];
    seq['tracks'] = kept;
    return seq;
  }).toList();
  d['sequences'] = sequences;
  // Drop effects whose owner clips were on removed video tracks — otherwise
  // ProjectDocument.fromJson throws REF_NOT_FOUND at /effects/owner.
  final keptClipIds = <String>{
    for (final seq in sequences)
      for (final t in (seq['tracks'] as List))
        if (t is Map)
          for (final item in (t['items'] as List? ?? const []))
            if (item is Map && item['id'] is String) item['id'] as String,
  };
  final rawEffects = d['effects'];
  final keptVideoTrackId = videoTrack['id'] as String?;
  if (rawEffects is List) {
    d['effects'] = [
      for (final raw in rawEffects)
        if (raw is Map)
          if (_keepEffectOnSingleVideoTrackCopy(
            raw,
            keptClipIds: keptClipIds,
            keptVideoTrackId: keptVideoTrackId,
          ))
            Map<String, dynamic>.from(raw),
    ];
  }
  // Drop push/slide requiredFeature if no matching effects remain on this copy.
  final remainingEffects = d['effects'];
  if (remainingEffects is List) {
    final hasPush = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/pushTransition',
    );
    if (!hasPush && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.push-transition.v1') f,
      ];
    }
    final hasSlide = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/slideTransition',
    );
    if (!hasSlide && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.slide-transition.v1') f,
      ];
    }
    final hasWipe = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/wipeTransition',
    );
    if (!hasWipe && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.wipe-transition.v1') f,
      ];
    }
    final hasDipToColor = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/dipToColorTransition',
    );
    if (!hasDipToColor && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.dip-to-color-transition.v1') f,
      ];
    }
    final hasIrisWipe = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/irisWipeTransition',
    );
    if (!hasIrisWipe && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.iris-wipe-transition.v1') f,
      ];
    }
    final hasClockWipe = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/clockWipeTransition',
    );
    if (!hasClockWipe && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.clock-wipe-transition.v1') f,
      ];
    }
    final hasZoom = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/zoomTransition',
    );
    if (!hasZoom && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.zoom-transition.v1') f,
      ];
    }
    // G3: same for speed-curve effects owned by clips on removed video tracks.
    final hasSpeedCurve = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/speedCurve',
    );
    if (!hasSpeedCurve && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.speed-curve.v1') f,
      ];
    }
  }
  return d;
}

/// Keep clip-owned effects for surviving clips; keep sequence-owned effects
/// except push whose [trackId] is not the retained video track (plan G2 §3.5).
/// Dissolve transitions are not effects — leave their multi-track behavior alone.
bool _keepEffectOnSingleVideoTrackCopy(
  Map raw, {
  required Set<String> keptClipIds,
  required String? keptVideoTrackId,
}) {
  final owner = raw['owner'];
  if (owner is! Map) return true;
  if (owner['kind'] == 'clip') {
    return keptClipIds.contains(owner['id']);
  }
  if (raw['type'] == 'studio.fx/pushTransition' ||
      raw['type'] == 'studio.fx/slideTransition' ||
      raw['type'] == 'studio.fx/wipeTransition' ||
      raw['type'] == 'studio.fx/dipToColorTransition' ||
      raw['type'] == 'studio.fx/irisWipeTransition' ||
      raw['type'] == 'studio.fx/clockWipeTransition' ||
      raw['type'] == 'studio.fx/zoomTransition') {
    final params = raw['parameters'];
    if (params is Map &&
        keptVideoTrackId != null &&
        params['trackId'] != keptVideoTrackId) {
      return false;
    }
  }
  return true;
}

/// Video tracks sorted by ascending [order] (smaller under, larger over).
List<Map<String, dynamic>> videoTracksSortedByOrder(
  Map<String, dynamic> projectJson,
) {
  final seq = (projectJson['sequences'] as List).first as Map;
  final tracks = (seq['tracks'] as List)
      .where((t) => t is Map && t['kind'] == 'video')
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  tracks.sort(
    (a, b) => (a['order'] as int).compareTo(b['order'] as int),
  );
  return tracks;
}
