/// Phase 22.01 room-tone / ambience heal contracts, plus the
/// deterministic FFmpeg 7.1.5 `afade` / `acrossfade` / `aloop` /
/// `atrim` / `concat` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a room-tone or outdoor-ambience fill for
/// timeline gaps (or intervals about to be ripple-deleted) from
/// already-measured nearby sample windows and one of four catalogued
/// presets. It does not run FFmpeg, does not import dart:io, and does
/// not perform loudness conformity. Callers opt in by compiling a
/// [RoomTonePlan].
library;

export 'room_tone_filter.dart';
export 'room_tone_gap.dart';
export 'room_tone_gap_plan.dart';
export 'room_tone_input.dart';
export 'room_tone_plan.dart';
export 'room_tone_planner.dart';
export 'room_tone_preset.dart';
export 'room_tone_preset_id.dart';
export 'room_tone_sample_window.dart';
export 'room_tone_warning.dart';
