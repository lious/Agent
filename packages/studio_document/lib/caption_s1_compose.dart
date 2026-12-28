import 'package:studio_contracts/studio_contracts.dart';

import 'caption_motion.dart';
import 'caption_program_frame_draw.dart';
import 'dynamic_captions.dart';
import 'edit_algebra.dart' show kCaptionStyleExtensionKey;
import 'program_compositor_contract.dart';
import 'time.dart';
import 'visual_track_visibility.dart';

/// Strip `captions` from a project JSON copy so [TimelineVideoGraph] can sample
/// video. Callers must still draw captions via [drawCaptionsOntoProgramFrame]
/// — this is not a silent product drop.
Map<String, dynamic> projectDocumentJsonWithoutCaptionsForVideoGraph(
  Map<String, dynamic> projectJson,
) {
  final out = Map<String, dynamic>.from(projectJson);
  out['captions'] = <dynamic>[];
  return out;
}

/// Extract validated `extensions['studio.caption_motion.v2']` map for snapshots.
/// Corrupt motion throws `CAPTION_MOTION_INVALID`.
Map<String, Map<String, dynamic>>? captionMotionByCaptionIdFromProjectJson(
  Map<String, dynamic> projectJson,
) {
  final doc = readProjectCaptionMotion(projectJson);
  if (doc.byCaptionId.isEmpty) return null;
  return {
    for (final e in doc.byCaptionId.entries)
      e.key: Map<String, dynamic>.from(e.value.toJson()),
  };
}

/// Extract validated `extensions['studio.caption_style.v1']` map for snapshots.
/// Invalid style throws `TEXT_STYLE_INVALID`.
Map<String, Map<String, dynamic>>? captionStylesByCaptionIdFromProjectJson(
  Map<String, dynamic> projectJson,
) {
  final ext = projectJson['extensions'];
  if (ext is! Map) return null;
  final raw = ext[kCaptionStyleExtensionKey];
  if (raw == null) return null;
  if (raw is! Map) {
    throw const StudioException('TEXT_STYLE_INVALID', kCaptionStyleExtensionKey);
  }
  final byId = raw['byCaptionId'];
  if (byId == null) return null;
  if (byId is! Map) {
    throw const StudioException(
      'TEXT_STYLE_INVALID',
      '$kCaptionStyleExtensionKey.byCaptionId',
    );
  }
  if (byId.isEmpty) return null;
  final out = <String, Map<String, dynamic>>{};
  for (final e in byId.entries) {
    if (e.key is! String || (e.key as String).isEmpty || e.value is! Map) {
      throw const StudioException(
        'TEXT_STYLE_INVALID',
        '$kCaptionStyleExtensionKey.byCaptionId',
      );
    }
    final entryMap = Map<String, dynamic>.from(e.value as Map);
    // Validate eagerly so corrupt style refuses at snapshot/export admission.
    CaptionProgramStyleSpec.fromStyleEntry(entryMap);
    out[e.key as String] = entryMap;
  }
  return out;
}

/// Extract validated `extensions['studio.caption_words.v1']` map for snapshots.
/// Corrupt word timing throws `CAPTION_MOTION_INVALID`.
Map<String, List<Map<String, dynamic>>>? captionWordsByCaptionIdFromProjectJson(
  Map<String, dynamic> projectJson,
) {
  final words = readProjectCaptionWords(projectJson);
  if (words.isEmpty) return null;
  return captionWordsJsonByCaptionId(words);
}

/// Parse snapshot caption entries into compositor draw entries.
///
/// Missing / malformed text or range → refuse (do not silently skip the cue).
List<CaptionProgramDrawEntry> captionProgramDrawEntriesFromSnapshot(
  NormalizedTimelineSnapshot snapshot, {
  Map<String, CaptionMotionSpec>? motionByCaptionId,
  Map<String, CaptionProgramStyleSpec>? stylesByCaptionId,
  Map<String, List<TimedWord>>? wordsByCaptionId,
}) {
  final Map<String, CaptionMotionSpec> resolvedMotion;
  if (motionByCaptionId != null) {
    resolvedMotion = motionByCaptionId;
  } else if (snapshot.captionMotionByCaptionId != null) {
    resolvedMotion = {
      for (final e in snapshot.captionMotionByCaptionId!.entries)
        e.key: CaptionMotionSpec.fromJson(Map<String, dynamic>.from(e.value)),
    };
  } else {
    resolvedMotion = const {};
  }

  final Map<String, CaptionProgramStyleSpec> resolvedStyles;
  if (stylesByCaptionId != null) {
    resolvedStyles = stylesByCaptionId;
  } else if (snapshot.captionStylesByCaptionId != null) {
    resolvedStyles = {
      for (final e in snapshot.captionStylesByCaptionId!.entries)
        e.key: CaptionProgramStyleSpec.fromStyleEntry(
          Map<String, dynamic>.from(e.value),
        ),
    };
  } else {
    resolvedStyles = const {};
  }

  final Map<String, List<TimedWord>> resolvedWords;
  if (wordsByCaptionId != null) {
    resolvedWords = wordsByCaptionId;
  } else if (snapshot.captionWordsByCaptionId != null) {
    resolvedWords = {
      for (final e in snapshot.captionWordsByCaptionId!.entries)
        e.key: parseCaptionWordsList(e.value, path: 'captionWords.${e.key}'),
    };
  } else {
    resolvedWords = const {};
  }

  final out = <CaptionProgramDrawEntry>[];
  for (final raw in snapshot.captionEntries) {
    final id = raw['id'];
    final text = raw['text'];
    final range = raw['timelineRange'];
    if (id is! String || id.isEmpty) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    if (text is! String) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    if (range is! Map) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    final startRaw = range['start'];
    final durRaw = range['duration'];
    if (startRaw is! Map || durRaw is! Map) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    final start = Q.fromJson(Map<String, dynamic>.from(startRaw));
    final duration = Q.fromJson(Map<String, dynamic>.from(durRaw));
    if (duration <= Q.of(0)) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    out.add(
      CaptionProgramDrawEntry(
        id: id,
        start: start,
        end: start + duration,
        text: text,
        motion: resolvedMotion[id] ?? CaptionMotionSpec(),
        style: resolvedStyles[id] ?? const CaptionProgramStyleSpec.defaults(),
        words: resolvedWords[id] ?? const <TimedWord>[],
      ),
    );
  }
  return out;
}

FrameRate? sequenceFpsFromSnapshot(NormalizedTimelineSnapshot snapshot) {
  final captionFps = snapshot.captionSequenceFps;
  if (captionFps != null) return captionFps;
  final fixed = snapshot.fixedProjectJson;
  if (fixed == null) return null;
  final sequences = fixed['sequences'];
  if (sequences is! List || sequences.isEmpty) return null;
  final seq = sequences.first;
  if (seq is! Map) return null;
  final fr = seq['frameRate'];
  if (fr is! Map) return null;
  final n = fr['n'];
  final d = fr['d'];
  if (n is! int || d is! int || n < 1 || d < 1) return null;
  return FrameRate(n, d);
}

/// Copy project `captions` into [NormalizedTimelineSnapshot.captionEntries]
/// maps. Independent deep-ish copies of each cue map (id/text/timelineRange).
List<Map<String, dynamic>> captionEntriesFromProjectJson(
  Map<String, dynamic> projectJson, {
  bool visibleOnly = false,
}) {
  if (visibleOnly && !isCaptionTrackVisibleInProject(projectJson)) {
    return const [];
  }
  final raw = projectJson['captions'];
  if (raw is! List || raw.isEmpty) return const [];
  final out = <Map<String, dynamic>>[];
  for (final c in raw) {
    if (c is! Map) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    final id = c['id'];
    final text = c['text'];
    final range = c['timelineRange'];
    if (id is! String || id.isEmpty || text is! String || range is! Map) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    final start = range['start'];
    final duration = range['duration'];
    if (start is! Map || duration is! Map) {
      throw const StudioException('S4_CAPTION_ENTRY_INVALID');
    }
    out.add({
      'id': id,
      'text': text,
      'timelineRange': {
        'start': Map<String, dynamic>.from(start),
        'duration': Map<String, dynamic>.from(duration),
      },
    });
  }
  return out;
}
