/// Phase 27.04 program-level audio bookend fade contracts, plus the
/// deterministic FFmpeg 7.1.5 `afade` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a program-level fade-in / fade-out on a single
/// audio stream using FFmpeg `afade`, with four catalogued presets.
/// It is not cut-point `acrossfade` / cut-point `afade`, not pulse
/// `adeclick`, not limiter-repair `adeclip`, not loudness conformity
/// (`loudnorm`), not a limiter, not a room-tone bed fade, and not a
/// jump-cut micro-fade. The planner never forges fade-detection
/// timestamps, never silently clamps overlapping bookends, and never
/// runs FFmpeg. When fade-in plus fade-out exceeds the program
/// duration it returns an empty filter graph with the structured
/// error code `fade_exceeds_program_duration`. Callers opt in by
/// compiling a [BookendAfadePlan].
library;

export 'bookend_afade_curve.dart';
export 'bookend_afade_error.dart';
export 'bookend_afade_filter.dart';
export 'bookend_afade_input.dart';
export 'bookend_afade_plan.dart';
export 'bookend_afade_planner.dart';
export 'bookend_afade_preset.dart';
export 'bookend_afade_preset_id.dart';
export 'bookend_afade_warning.dart';
