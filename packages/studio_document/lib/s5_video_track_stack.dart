import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

/// Design §4.7: source-over (straight RGB × opacityQ16 onto opaque program
/// canvas). Timeline video tracks have no blendMode — do not use image Layer
/// blendMode. opacityQ16 is 0..65536 (full = 65536).
void sourceOverVideoTrackRgba({
  required Uint8List destination,
  required Uint8List source,
  required int opacityQ16,
}) {
  if (destination.length != source.length) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (opacityQ16 <= 0) return;
  if (opacityQ16 >= 65536) {
    destination.setAll(0, source);
    // Program frames stay opaque.
    for (var i = 3; i < destination.length; i += 4) {
      destination[i] = 255;
    }
    return;
  }
  for (var i = 0; i < destination.length; i += 4) {
    final sr = source[i];
    final sg = source[i + 1];
    final sb = source[i + 2];
    final dr = destination[i];
    final dg = destination[i + 1];
    final db = destination[i + 2];
    // out = src * a + dst * (1-a); a = opacityQ16/65536
    destination[i] = ((sr * opacityQ16 + dr * (65536 - opacityQ16)) ~/ 65536)
        .clamp(0, 255);
    destination[i + 1] =
        ((sg * opacityQ16 + dg * (65536 - opacityQ16)) ~/ 65536).clamp(0, 255);
    destination[i + 2] =
        ((sb * opacityQ16 + db * (65536 - opacityQ16)) ~/ 65536).clamp(0, 255);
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
  if (rawEffects is List) {
    d['effects'] = [
      for (final raw in rawEffects)
        if (raw is Map)
          if (raw['owner'] is! Map ||
              raw['owner']['kind'] != 'clip' ||
              keptClipIds.contains(raw['owner']['id']))
            Map<String, dynamic>.from(raw),
    ];
  }
  return d;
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
