import 'package:studio_contracts/studio_contracts.dart';

import 'caption_motion.dart';
import 'caption_program_frame_draw.dart';
import 'program_compositor_contract.dart';
import 'time.dart';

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
