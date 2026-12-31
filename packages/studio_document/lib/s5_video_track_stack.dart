import 'dart:math' as math;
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

/// PEC G15: parse sequence `backgroundRGBA` as an opaque canvas background.
///
/// Admitted: exactly 4 finite numbers, `0 <= r, g, b <= 1` and `a == 1`
/// (transparent canvas backgrounds stay unsupported). Returns the 8-bit
/// BT.709-encoded `[R, G, B, 255]` with `u8(c) = (c * 255).round()`, or null
/// when the value is not an admitted opaque background (callers refuse with
/// their own fail-closed code).
List<int>? parseOpaqueSequenceBackgroundRgba(Object? raw) {
  if (raw is! List || raw.length != 4) return null;
  final out = <int>[];
  for (var i = 0; i < 4; i++) {
    final v = raw[i];
    if (v is! num) return null;
    final d = v.toDouble();
    if (!d.isFinite || d < 0.0 || d > 1.0) return null;
    out.add((d * 255.0).round().clamp(0, 255));
  }
  if (raw[3] != 1) return null;
  out[3] = 255;
  return List<int>.unmodifiable(out);
}

/// Opaque program canvas filled with [backgroundRgba8] (PEC G15).
Uint8List opaqueProgramBackgroundRgba(
  int width,
  int height,
  List<int> backgroundRgba8,
) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  if (backgroundRgba8.length != 4) {
    throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
  }
  final rgba = Uint8List(width * height * 4);
  for (var i = 0; i < rgba.length; i += 4) {
    rgba[i] = backgroundRgba8[0];
    rgba[i + 1] = backgroundRgba8[1];
    rgba[i + 2] = backgroundRgba8[2];
    rgba[i + 3] = 255;
  }
  return rgba;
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
  final rawSequences = d['sequences'] as List;
  final rootId =
      (d['rootSequenceId'] as String?) ??
      (rawSequences.isNotEmpty
          ? (rawSequences.first as Map)['id'] as String?
          : null);
  final rootVideoTrackIds = <String>{};
  final sequences = <Map<String, dynamic>>[];
  for (var i = 0; i < rawSequences.length; i++) {
    final seq = Map<String, dynamic>.from(rawSequences[i] as Map);
    final tracks = (seq['tracks'] as List).map((t) {
      final track = Map<String, dynamic>.from(t as Map);
      return track;
    }).toList();
    final isRoot = rootId != null ? seq['id'] == rootId : i == 0;
    if (!isRoot) {
      seq['tracks'] = tracks;
      sequences.add(seq);
      continue;
    }
    for (final t in tracks) {
      if (t['kind'] == 'video' && t['id'] is String) {
        rootVideoTrackIds.add(t['id'] as String);
      }
    }
    final kept = <Map<String, dynamic>>[
      for (final t in tracks)
        if (t['kind'] != 'video') Map<String, dynamic>.from(t),
      Map<String, dynamic>.from(videoTrack),
    ];
    seq['tracks'] = kept;
    sequences.add(seq);
  }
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
            rootVideoTrackIds: rootVideoTrackIds,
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
    final hasLumaWipe = remainingEffects.any(
      (e) => e is Map && e['type'] == 'studio.fx/lumaWipe',
    );
    if (!hasLumaWipe && d['requiredFeatures'] is List) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (f != 'studio.craft.luma-wipe.v1') f,
      ];
    }
    // Keep only transitions belonging to the retained video track (or non-video).
    if (d['transitions'] is List && keptVideoTrackId != null) {
      d['transitions'] = [
        for (final raw in d['transitions'] as List)
          if (raw is Map &&
              (raw['trackId'] == keptVideoTrackId ||
                  (keptClipIds.contains(raw['leftClipId']) &&
                      keptClipIds.contains(raw['rightClipId']))))
            raw,
      ];
    }
    // Pure-video per-track sampling copy: clear captions, linkGroups, and
    // selectionGroups (S1ProgramCompositor redraws captions once after stack;
    // original document data is untouched).
    d['captions'] = <dynamic>[];
    d['linkGroups'] = <dynamic>[];
    d['selectionGroups'] = <dynamic>[];
    for (final s in (d['sequences'] as List).cast<Map>()) {
      for (final t in (s['tracks'] as List).cast<Map>()) {
        for (final item in (t['items'] as List? ?? const []).cast<Map>()) {
          if (item['source'] == null) continue;
          item['linkGroupId'] = null;
          item['selectionGroupId'] = null;
        }
      }
    }
    // PEC G26: drop role 'mask' blobs whose mask effects were all owned by
    // clips on removed video tracks; otherwise this sampling copy would
    // refuse them as PROXY_RESOURCE_UNREFERENCED. Sampling copy only.
    if (d['blobs'] is List && rawEffects is List) {
      final keptMaskHashes = <String>{
        for (final e in (d['effects'] as List? ?? const []))
          if (e is Map &&
              e['type'] == 'mask' &&
              (e['parameters'] as Map?)?['blobHash'] is String)
            (e['parameters'] as Map)['blobHash'] as String,
      };
      final removedMaskHashes = <String>{
        for (final e in rawEffects)
          if (e is Map &&
              e['type'] == 'mask' &&
              (e['parameters'] as Map?)?['blobHash'] is String)
            (e['parameters'] as Map)['blobHash'] as String,
      }..removeAll(keptMaskHashes);
      if (removedMaskHashes.isNotEmpty) {
        d['blobs'] = [
          for (final b in d['blobs'] as List)
            if (!(b is Map &&
                b['role'] == 'mask' &&
                removedMaskHashes.contains(b['hash'])))
              b,
        ];
      }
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
  Set<String> rootVideoTrackIds = const {},
}) {
  final owner = raw['owner'];
  if (owner is! Map) return true;
  if (owner['kind'] == 'caption') {
    return false;
  }
  if (owner['kind'] == 'clip') {
    return keptClipIds.contains(owner['id']);
  }
  if (raw['type'] == 'studio.fx/lumaWipe' ||
      raw['type'] == 'studio.fx/pushTransition' ||
      raw['type'] == 'studio.fx/slideTransition' ||
      raw['type'] == 'studio.fx/wipeTransition' ||
      raw['type'] == 'studio.fx/dipToColorTransition' ||
      raw['type'] == 'studio.fx/irisWipeTransition' ||
      raw['type'] == 'studio.fx/clockWipeTransition' ||
      raw['type'] == 'studio.fx/zoomTransition') {
    final params = raw['parameters'];
    if (params is Map && keptVideoTrackId != null) {
      final trackId = params['trackId'];
      if (trackId != keptVideoTrackId &&
          (rootVideoTrackIds.isEmpty || rootVideoTrackIds.contains(trackId))) {
        return false;
      }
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

/// One straight-color + geometric-coverage layer for linear-light stacking.
final class LinearTrackStackLayer {
  const LinearTrackStackLayer({required this.rgba, required this.opacityQ16});

  /// Straight BT.709-encoded RGB + 8-bit geometric coverage alpha C (0..255).
  final Uint8List rgba;

  /// Clip opacity in Q16 fixed point (0..65536).
  final int opacityQ16;
}

/// BT.709 EOTF matching native studio_media.cpp:515-518 exactly.
double decodeBt709(int encoded) {
  final v = encoded.clamp(0, 255);
  final e = v / 255.0;
  return e < 0.081
      ? e / 4.5
      : math.pow((e + 0.099) / 1.099, 1.0 / 0.45).toDouble();
}

/// BT.709 OETF matching native studio_media.cpp:515-518 exactly.
int encodeBt709(double linear) {
  final l = linear < 0.0 ? 0.0 : (linear > 1.0 ? 1.0 : linear);
  final v = l < 0.018 ? 4.5 * l : 1.099 * math.pow(l, 0.45).toDouble() - 0.099;
  return (v * 255.0).round().clamp(0, 255);
}

/// Pure-Dart reference for PEC G12 linear-light premultiplied source-over onto
/// an opaque BT.709-encoded destination buffer.
///
/// Effective coverage: a = (C / 255) * (opacityQ16 / 65536).
/// Linear blend: out_c = D(src_c) * a + D(dst_c) * (1 - a), encoded via E().
void sourceOverVideoTrackLinearLightReference({
  required Uint8List destination,
  required Uint8List source,
  required int opacityQ16,
}) {
  if (destination.length != source.length) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (opacityQ16 <= 0) return;
  final opacity = (opacityQ16.clamp(0, 65536)) / 65536.0;
  for (var i = 0; i < destination.length; i += 4) {
    final srcA = source[i + 3];
    if (srcA == 0) continue;
    final a = (srcA / 255.0) * opacity;
    if (a <= 0.0) continue;
    final invA = 1.0 - a;
    for (var c = 0; c < 3; c++) {
      final sr = decodeBt709(source[i + c]);
      final dr = decodeBt709(destination[i + c]);
      destination[i + c] = encodeBt709(sr * a + dr * invA);
    }
    destination[i + 3] = 255;
  }
}

/// Pure-Dart reference for PEC G12 multi-layer linear-light stack composition
/// matching native sm_compose_video_track_stack: accumulates in linear light
/// starting from opaque black (0, 0, 0) across all layers bottom-to-top, then
/// encodes to BT.709 once at the end.
Uint8List composeVideoTrackStackLinearLightReference({
  required int width,
  required int height,
  required List<LinearTrackStackLayer> layers,

  /// PEC G15: opaque canvas background `[R, G, B, 255]` used as the linear-light
  /// bottom cloth. Defaults to opaque black (legacy G12 behavior).
  List<int> backgroundRgba8 = const [0, 0, 0, 255],
}) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  if (backgroundRgba8.length != 4) {
    throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
  }
  final pixelCount = width * height;
  final expectedBytes = pixelCount * 4;
  for (final layer in layers) {
    if (layer.rgba.length != expectedBytes) {
      throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
    }
  }
  final acc = Float32List(pixelCount * 3);
  if (backgroundRgba8[0] != 0 ||
      backgroundRgba8[1] != 0 ||
      backgroundRgba8[2] != 0) {
    final bgR = decodeBt709(backgroundRgba8[0]);
    final bgG = decodeBt709(backgroundRgba8[1]);
    final bgB = decodeBt709(backgroundRgba8[2]);
    for (var p = 0; p < pixelCount; p++) {
      acc[p * 3] = bgR;
      acc[p * 3 + 1] = bgG;
      acc[p * 3 + 2] = bgB;
    }
  }
  for (final layer in layers) {
    if (layer.opacityQ16 <= 0) continue;
    final opacity = (layer.opacityQ16.clamp(0, 65536)) / 65536.0;
    final rgba = layer.rgba;
    for (var p = 0; p < pixelCount; p++) {
      final bi = p * 4;
      final srcA = rgba[bi + 3];
      if (srcA == 0) continue;
      final a = (srcA / 255.0) * opacity;
      if (a <= 0.0) continue;
      final invA = 1.0 - a;
      final ai = p * 3;
      acc[ai] = decodeBt709(rgba[bi]) * a + acc[ai] * invA;
      acc[ai + 1] = decodeBt709(rgba[bi + 1]) * a + acc[ai + 1] * invA;
      acc[ai + 2] = decodeBt709(rgba[bi + 2]) * a + acc[ai + 2] * invA;
    }
  }
  final out = Uint8List(expectedBytes);
  for (var p = 0; p < pixelCount; p++) {
    final bi = p * 4;
    final ai = p * 3;
    out[bi] = encodeBt709(acc[ai]);
    out[bi + 1] = encodeBt709(acc[ai + 1]);
    out[bi + 2] = encodeBt709(acc[ai + 2]);
    out[bi + 3] = 255;
  }
  return out;
}
