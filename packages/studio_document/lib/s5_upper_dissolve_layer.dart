import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

const _sequenceTransitionEffectTypes = <String>{
  'studio.fx/lumaWipe',
  'lumaWipe',
  'luma_wipe',
  'studio.fx/pushTransition',
  'pushTransition',
  'push_transition',
  'studio.fx/slideTransition',
  'slideTransition',
  'slide_transition',
  'studio.fx/wipeTransition',
  'wipeTransition',
  'wipe_transition',
  'studio.fx/dipToColorTransition',
  'dipToColorTransition',
  'dip_to_color_transition',
  'studio.fx/irisWipeTransition',
  'irisWipeTransition',
  'iris_wipe_transition',
  'studio.fx/clockWipeTransition',
  'clockWipeTransition',
  'clock_wipe_transition',
  'studio.fx/zoomTransition',
  'zoomTransition',
  'zoom_transition',
};

const _transitionFeatureByEffectType = <String, String>{
  'studio.fx/lumaWipe': 'studio.craft.luma-wipe.v1',
  'studio.fx/pushTransition': 'studio.craft.push-transition.v1',
  'studio.fx/slideTransition': 'studio.craft.slide-transition.v1',
  'studio.fx/wipeTransition': 'studio.craft.wipe-transition.v1',
  'studio.fx/dipToColorTransition': 'studio.craft.dip-to-color-transition.v1',
  'studio.fx/irisWipeTransition': 'studio.craft.iris-wipe-transition.v1',
  'studio.fx/clockWipeTransition': 'studio.craft.clock-wipe-transition.v1',
  'studio.fx/zoomTransition': 'studio.craft.zoom-transition.v1',
};

const _bakedClipEffectTypes = <String>{
  'opacity',
  'transform2d',
  'crop',
  'colorBasic',
};

/// True iff [point] is a cross-dissolve transition sample (has [secondary] and
/// none of the 8 named non-dissolve transition samples).
bool isCrossDissolvePoint(TimelineVideoPoint point) =>
    point.secondary != null &&
    point.lumaWipe == null &&
    point.push == null &&
    point.slide == null &&
    point.wipe == null &&
    point.dipToColor == null &&
    point.irisWipe == null &&
    point.clockWipe == null &&
    point.zoom == null;

/// PEC G17 §2.2: Build an isolated single-clip document copy from a single-video-track
/// [singleTrackJson] for sampling one transition leg [leg] at [time] with
/// geometric coverage intact.
///
/// - Keeps only [leg.clipId] on the video track and removes track transitions.
/// - Expands timelineRange / sourceRange when [time] lies in a handle region
///   while preserving the rate=1 linear mapping. Refuses negative source time
///   with HANDLE_UNAVAILABLE.
/// - Replaces opacity / transform2d / crop / colorBasic effects and keyframes
///   with the static evaluated values already carried on [leg] (opacity forced
///   to full 1.0) so range expansion never shifts keyframe clip-local time
///   origins.
/// - Clears captions, caption-owned effects, linkGroups, selectionGroups, and
///   clip linkGroupId/selectionGroupId fields on this pure-video sampling copy
///   (captions are drawn afterwards by S1ProgramCompositor; original document
///   data is untouched).
/// - Validates the resulting JSON via [ProjectDocument.fromJson] (fail-closed).
Map<String, dynamic> projectJsonWithIsolatedTransitionLeg(
  Map<String, dynamic> singleTrackJson, {
  required TimelineVideoPoint leg,
  required Q time,
}) {
  if (leg.sourceTime < Q.of(0)) {
    throw const StudioException('HANDLE_UNAVAILABLE');
  }
  final d = jsonDecode(jsonEncode(singleTrackJson)) as Map<String, dynamic>;
  final seqs = d['sequences'] as List;
  if (seqs.isEmpty) {
    throw const StudioException('REF_NOT_FOUND');
  }
  final seq = seqs.first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTracks = tracks.where((t) => t['kind'] == 'video').toList();
  if (videoTracks.length != 1) {
    throw const StudioException('S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED');
  }
  final videoTrack = videoTracks.single;
  final videoTrackId = videoTrack['id'] as String;
  final items = (videoTrack['items'] as List).cast<Map<String, dynamic>>();
  final targetIndex = items.indexWhere((i) => i['id'] == leg.clipId);
  if (targetIndex < 0) {
    throw const StudioException('REF_NOT_FOUND');
  }
  final clip = Map<String, dynamic>.from(items[targetIndex]);

  final rateMap = seq['frameRate'] as Map;
  final fps = FrameRate(rateMap['n'] as int, rateMap['d'] as int);
  var tlStart = Q.fromJson(
    Map<String, dynamic>.from(clip['timelineRange']['start'] as Map),
  );
  var tlDur = Q.fromJson(
    Map<String, dynamic>.from(clip['timelineRange']['duration'] as Map),
  );
  final tlEnd = tlStart + tlDur;
  // PEC G52: original clip start before any left-handle extension; this is
  // the clip-local time origin for baking mask transform keyframes.
  final originalStart = tlStart;
  var srcStart = Q.fromJson(
    Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
  );
  var srcDur = Q.fromJson(
    Map<String, dynamic>.from(clip['sourceRange']['duration'] as Map),
  );

  if (time < tlStart) {
    final targetStart = fps.quantize(time, Rounding.floor);
    if (targetStart < Q.of(0)) {
      throw const StudioException('HANDLE_UNAVAILABLE');
    }
    final delta = tlStart - targetStart;
    final newSrcStart = srcStart - delta;
    if (newSrcStart < Q.of(0)) {
      throw const StudioException('HANDLE_UNAVAILABLE');
    }
    tlStart = targetStart;
    tlDur = tlDur + delta;
    srcStart = newSrcStart;
    srcDur = srcDur + delta;
  } else if (time >= tlEnd) {
    final needEnd =
        fps.quantize(time, Rounding.floor) + fps.frameTime(BigInt.one);
    final delta = needEnd - tlEnd;
    tlDur = tlDur + delta;
    srcDur = srcDur + delta;
  }

  clip['timelineRange'] = {
    'start': tlStart.toJson(),
    'duration': tlDur.toJson(),
  };
  clip['sourceRange'] = {
    'start': srcStart.toJson(),
    'duration': srcDur.toJson(),
  };
  if (tlStart > Q.of(0)) {
    final existingIds = <String>{
      if (d['projectId'] is String) d['projectId'] as String,
      for (final s in seqs.cast<Map>()) ...[
        if (s['id'] is String) s['id'] as String,
        for (final t in (s['tracks'] as List).cast<Map>()) ...[
          if (t['id'] is String) t['id'] as String,
          for (final item in (t['items'] as List? ?? const []).cast<Map>())
            if (item['id'] is String) item['id'] as String,
        ],
      ],
    };
    var gapCounter = 1;
    late String gapId;
    while (true) {
      final hex = (gapCounter++).toRadixString(16).padLeft(12, '0');
      final candidate = '01950000-0000-7000-8001-$hex';
      if (!existingIds.contains(candidate)) {
        gapId = candidate;
        break;
      }
    }
    videoTrack['items'] = [
      {
        'id': gapId,
        'trackId': videoTrackId,
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': tlStart.toJson(),
        },
      },
      clip,
    ];
  } else {
    videoTrack['items'] = [clip];
  }

  // Recompute sequence duration to match the max item end across surviving
  // tracks so ProjectDocument semantic check DURATION_MISMATCH stays satisfied.
  var maxEnd = Q.of(0);
  for (final t in tracks) {
    for (final item in (t['items'] as List? ?? const []).cast<Map>()) {
      final tr = item['timelineRange'] as Map?;
      if (tr == null) continue;
      final end = Q.fromJson(Map<String, dynamic>.from(tr['start'] as Map)) +
          Q.fromJson(Map<String, dynamic>.from(tr['duration'] as Map));
      if (end > maxEnd) maxEnd = end;
    }
  }
  seq['duration'] = maxEnd.toJson();

  final keptClipIds = <String>{
    for (final s in seqs.cast<Map>())
      for (final t in (s['tracks'] as List).cast<Map>())
        for (final item in (t['items'] as List? ?? const []).cast<Map>())
          if (item['id'] is String) item['id'] as String,
  };

  if (d['transitions'] is List) {
    d['transitions'] = [
      for (final raw in d['transitions'] as List)
        if (raw is Map &&
            raw['trackId'] != videoTrackId &&
            keptClipIds.contains(raw['leftClipId']) &&
            keptClipIds.contains(raw['rightClipId']))
          raw,
    ];
  }

  final existingMetaByType = <String, Map<String, dynamic>>{};
  final usedIds = <String>{};
  final rawEffects = (d['effects'] as List? ?? const []).cast<Map>();
  final nextEffects = <Map<String, dynamic>>[];
  final clipEffectIds = <String>[];

  for (final raw in rawEffects) {
    final e = Map<String, dynamic>.from(raw);
    if (e['id'] is String) usedIds.add(e['id'] as String);
    final owner = e['owner'];
    final type = e['type'] as String?;

    if (owner is Map && owner['kind'] == 'caption') {
      continue;
    }

    if (owner is Map && owner['kind'] == 'clip') {
      final ownerId = owner['id'] as String?;
      if (!keptClipIds.contains(ownerId)) {
        continue;
      }
      if (ownerId == leg.clipId &&
          type != null &&
          _bakedClipEffectTypes.contains(type)) {
        existingMetaByType[type] = e;
        continue;
      }
      if (ownerId == leg.clipId && e['id'] is String) {
        clipEffectIds.add(e['id'] as String);
      }
      nextEffects.add(e);
      continue;
    }

    if (type != null && _sequenceTransitionEffectTypes.contains(type)) {
      final params = e['parameters'];
      if (params is Map && params['trackId'] == videoTrackId) {
        continue;
      }
    }
    nextEffects.add(e);
  }

  var synthCounter = 1;
  String allocateEffectId(String type) {
    final prev = existingMetaByType[type];
    if (prev != null && prev['id'] is String) {
      return prev['id'] as String;
    }
    while (true) {
      final hex = (synthCounter++).toRadixString(16).padLeft(12, '0');
      final candidate = '01950000-0000-7000-8000-$hex';
      if (usedIds.add(candidate)) return candidate;
    }
  }

  void emitStaticClipEffect(String type, Map<String, double> params) {
    final prev = existingMetaByType[type];
    final id = allocateEffectId(type);
    nextEffects.add({
      'id': id,
      'version': (prev?['version'] as String?) ?? '1',
      'owner': {'kind': 'clip', 'id': leg.clipId},
      'type': type,
      'pluginVersion': (prev?['pluginVersion'] as String?) ?? '1.0.0',
      'enabled': true,
      'parameters': <String, dynamic>{
        for (final entry in params.entries) entry.key: entry.value,
      },
      'keyframes': <dynamic>[],
      'extensions': prev?['extensions'] is Map
          ? Map<String, dynamic>.from(prev!['extensions'] as Map)
          : <String, dynamic>{},
    });
    clipEffectIds.add(id);
  }

  final raster = leg.rasterEffects;
  if (raster != null) {
    final crop = raster['crop'];
    if (crop != null) {
      emitStaticClipEffect('crop', crop);
    }
    final colorBasic = raster['colorBasic'];
    if (colorBasic != null) {
      emitStaticClipEffect('colorBasic', colorBasic);
    }
  }
  if (leg.transform2d != null) {
    emitStaticClipEffect('transform2d', leg.transform2d!);
  }

  final typeById = <String, String>{
    for (final e in nextEffects)
      if (e['id'] is String && e['type'] is String)
        e['id'] as String: e['type'] as String,
  };
  clipEffectIds.sort((a, b) {
    final ta = typeById[a];
    final tb = typeById[b];
    final ia = ta == null ? -1 : visualEffectOrder.indexOf(ta);
    final ib = tb == null ? -1 : visualEffectOrder.indexOf(tb);
    if (ia < 0 && ib < 0) return 0;
    if (ia < 0) return 1;
    if (ib < 0) return -1;
    return ia.compareTo(ib);
  });
  clip['effectIds'] = clipEffectIds;
  d['effects'] = nextEffects;

  if (d['requiredFeatures'] is List) {
    final remainingTypes = {
      for (final e in nextEffects)
        if (e['type'] is String) e['type'] as String,
    };
    final dropFeatures = <String>{
      for (final entry in _transitionFeatureByEffectType.entries)
        if (!remainingTypes.contains(entry.key)) entry.value,
    };
    if (dropFeatures.isNotEmpty) {
      d['requiredFeatures'] = [
        for (final f in d['requiredFeatures'] as List)
          if (!dropFeatures.contains(f)) f,
      ];
    }
  }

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

  // PEC G30 §3.5: drop role 'mask' blobs whose mask effects were removed with
  // the other transition leg; otherwise this sampling copy would refuse them
  // as PROXY_RESOURCE_UNREFERENCED. Sampling copy only (same logic as
  // projectJsonWithSingleVideoTrack, s5_video_track_stack.dart).
  if (d['blobs'] is List) {
    final keptMaskHashes = <String>{
      for (final e in nextEffects)
        if (e['type'] == 'mask' &&
            (e['parameters'] as Map?)?['blobHash'] is String)
          (e['parameters'] as Map)['blobHash'] as String,
    };
    final removedMaskHashes = <String>{
      for (final e in rawEffects)
        if (e['type'] == 'mask' &&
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

  // PEC G52: bake admitted G49 / G50 clip mask transform keyframes on the
  // isolated transition leg into a static parameters.transform evaluated at the
  // delivery frame's clip-local time relative to the ORIGINAL clip start
  // (negative local times in the left-handle zone hold the first keyframe).
  // Non-admitted masks (invert / blobHash keyframes, invalid / singular
  // keyframes, double masks, ...) are left untouched and keep failing closed.
  _bakeIsolatedLegMaskTransformKeyframes(d, leg.clipId, fps, time, originalStart);

  // Fail-closed schema + semantic validation.
  ProjectDocument.fromJson(d);
  return d;
}

void _bakeIsolatedLegMaskTransformKeyframes(
  Map<String, dynamic> d,
  String clipId,
  FrameRate fps,
  Q time,
  Q originalStart,
) {
  ClipMaskKeyframesSpec? spec;
  try {
    spec = clipMaskTransformKeyframesSpec(d, clipId);
  } on StudioException catch (e) {
    if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
  }
  if (spec == null) {
    try {
      spec = clipMaskTransformKeyframesWithEffectsSpec(d, clipId);
    } on StudioException catch (e) {
      if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
    }
  }
  if (spec == null || spec.keyframes.isEmpty) return;
  final localTime = fps.quantize(time, Rounding.floor) - originalStart;
  final m = clipMaskTransformAt(spec, localTime);
  if (m.length != 6 || m.any((v) => !v.isFinite)) return;
  final det = m[0] * m[3] - m[1] * m[2];
  if (!det.isFinite || det.abs() <= 1e-12) return;
  for (final e in (d['effects'] as List? ?? const [])) {
    if (e is! Map || e['type'] != 'mask') continue;
    final owner = e['owner'];
    if (owner is! Map || owner['kind'] != 'clip' || owner['id'] != clipId) {
      continue;
    }
    final params = e['parameters'];
    if (params is! Map) continue;
    params['transform'] = <double>[for (final v in m) v];
    e['keyframes'] = <dynamic>[];
  }
}

/// PEC G17 §2.3: Pure-Dart linear-light cross-dissolve of two straight-encoded
/// BT.709 RGB + 8-bit geometric coverage alpha buffers.
///
/// For each pixel:
/// - L = decodeBt709(rgbL) * (CL / 255)
/// - R = decodeBt709(rgbR) * (CR / 255) * oR
/// - C' = (1 - x) * (CL / 255) + x * (CR / 255) * oR
/// - M = (1 - x) * L + x * R
/// - straight = C' > 0 ? M / C' : 0, outRGB = encodeBt709(straight),
///   outC = round(C' * 255).clamp(0, 255).
Uint8List composeDissolveCoverageLayer({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required int mixQ16,
  required int rightOpacityQ16,
}) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  final expectedBytes = width * height * 4;
  if (left.length != expectedBytes || right.length != expectedBytes) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (mixQ16 < 0 || mixQ16 > 65536) {
    throw const StudioException('DISSOLVE_POINT_INVALID');
  }
  final x = mixQ16 / 65536.0;
  final invX = 1.0 - x;
  final oR = rightOpacityQ16.clamp(0, 65536) / 65536.0;
  final out = Uint8List(expectedBytes);

  for (var i = 0; i < expectedBytes; i += 4) {
    final cL = left[i + 3] / 255.0;
    final cR = right[i + 3] / 255.0;
    final effR = cR * oR;
    final cOut = invX * cL + x * effR;
    if (cOut <= 0.0) {
      out[i] = 0;
      out[i + 1] = 0;
      out[i + 2] = 0;
      out[i + 3] = 0;
      continue;
    }
    for (var ch = 0; ch < 3; ch++) {
      final lLin = decodeBt709(left[i + ch]) * cL;
      final rLin = decodeBt709(right[i + ch]) * effR;
      final m = invX * lLin + x * rLin;
      out[i + ch] = encodeBt709(m / cOut);
    }
    out[i + 3] = (cOut * 255.0).round().clamp(0, 255);
  }
  return out;
}
