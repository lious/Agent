/// Phase 16.01 beat-energy detector, marker track, and snap helpers.
/// Web-safe: this library does not import dart:io.
///
/// The detector plans beat markers from PCM; it does not run FFmpeg
/// and does not replace the existing [BeatMarkerDetector] /
/// [BeatMarker] API in `src/beat_detector.dart`.
library;

export 'audio_beat_energy_config.dart';
export 'audio_beat_energy_detector.dart';
export 'beat_marker_item.dart';
export 'beat_marker_track.dart';
export 'beat_time_signature.dart';
