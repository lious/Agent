/// Pure-Dart visibility rules for video and caption track `muted` / `solo`.
///
/// Independent solo domains per track kind (`video`, `caption`, `audio` never
/// cross-mute each other). `muted` takes priority over `solo` (matching
/// `audio_bus.dart`). Web-safe, zero `dart:io`.
library;

/// Returns the IDs of visible `video` tracks in [sequenceJson].
///
/// - If any `video` track has `solo == true`, only `video` tracks with
///   `solo == true && muted != true` are visible.
/// - Otherwise, all `video` tracks with `muted != true` are visible.
Set<String> visibleVideoTrackIds(Map<String, dynamic> sequenceJson) {
  final rawTracks = sequenceJson['tracks'];
  if (rawTracks is! List) return const {};
  final videoTracks = <Map<String, dynamic>>[];
  for (final raw in rawTracks) {
    if (raw is! Map) continue;
    if (raw['kind'] != 'video') continue;
    if (raw['id'] is! String) continue;
    videoTracks.add(Map<String, dynamic>.from(raw));
  }
  final anySolo = videoTracks.any((t) => t['solo'] == true);
  final out = <String>{};
  for (final t in videoTracks) {
    if (t['muted'] == true) continue;
    if (anySolo && t['solo'] != true) continue;
    out.add(t['id'] as String);
  }
  return out;
}

/// Returns whether the caption track in [sequenceJson] is visible for program
/// frame drawing.
///
/// Backward compatibility: if [sequenceJson] declares no `kind == 'caption'`
/// track, returns `true` so caption-bearing projects without an explicit
/// caption track keep existing behavior. When caption track(s) exist, `muted`
/// takes priority over `solo`.
bool isCaptionTrackVisible(
  Map<String, dynamic> sequenceJson, [
  String? trackId,
]) {
  final rawTracks = sequenceJson['tracks'];
  if (rawTracks is! List) return true;
  final captionTracks = <Map<String, dynamic>>[];
  for (final raw in rawTracks) {
    if (raw is! Map) continue;
    if (raw['kind'] != 'caption') continue;
    captionTracks.add(Map<String, dynamic>.from(raw));
  }
  if (captionTracks.isEmpty) return true;
  final anySolo = captionTracks.any((t) => t['solo'] == true);
  if (trackId != null) {
    final matches = captionTracks.where((t) => t['id'] == trackId).toList();
    if (matches.isEmpty) return true;
    final t = matches.first;
    if (t['muted'] == true) return false;
    if (anySolo && t['solo'] != true) return false;
    return true;
  }
  for (final t in captionTracks) {
    if (t['muted'] == true) continue;
    if (anySolo && t['solo'] != true) continue;
    return true;
  }
  return false;
}

/// Convenience wrapper reading sequence 0 from [projectJson].
/// Returns `true` when `sequences` is absent/empty (backward compatibility).
bool isCaptionTrackVisibleInProject(
  Map<String, dynamic> projectJson, [
  String? trackId,
]) {
  final sequences = projectJson['sequences'];
  if (sequences is! List || sequences.isEmpty) return true;
  final seq0 = sequences.first;
  if (seq0 is! Map) return true;
  return isCaptionTrackVisible(Map<String, dynamic>.from(seq0), trackId);
}
