/// Phase 15.01 sidechain auto-ducking planner, envelope compiler, and
/// dialogue / music balance auditor. Web-safe: no dart:io.
///
/// This library plans a validated auto-duck of a music bed under a
/// speech sidechain and compiles deterministic FFmpeg 7.1.5
/// `sidechaincompress` and `volume` filter graphs. It does not run
/// FFmpeg, does not import dart:io, and does not replace the sample-
/// accurate [AutoDuckingProcessor] in `src/ducking.dart`.
library;

export 'auto_ducking_preset.dart';
export 'auto_ducking_spec.dart';
export 'dialogue_music_balance_auditor.dart';
export 'ducking_envelope_segment.dart';
export 'ducking_speech_region.dart';
export 'sidechain_ducking_planner.dart';
