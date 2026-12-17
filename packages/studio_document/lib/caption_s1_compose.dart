import 'package:studio_contracts/studio_contracts.dart';

import 'caption_motion.dart';
import 'caption_program_frame_draw.dart';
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

/// Parse snapshot caption entries into compositor draw entries.
///
/// Missing / malformed text or range → refuse (do not silently skip the cue).
List<CaptionProgramDrawEntry> captionProgramDrawEntriesFromSnapshot(
  NormalizedTimelineSnapshot snapshot, {
  Map<String, CaptionMotionSpec>? motionByCaptionId,
}) {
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
        motion: motionByCaptionId?[id] ?? CaptionMotionSpec(),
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
///
/// Used by product-shell monitor / encodeS1 so caption-bearing projects do not
/// hit [S4_CAPTION_SNAPSHOT_MISMATCH] (project has captions, snapshot empty).
/// Not a silent drop: empty input → empty list; callers must still draw via
/// [coverageForCaption] when non-empty.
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
