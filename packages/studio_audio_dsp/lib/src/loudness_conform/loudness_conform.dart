/// Phase 21.01 programme loudness conformity contracts, plus the
/// deterministic FFmpeg 7.1.5 two-pass `loudnorm` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a delivery-target gain, true-peak limiter
/// threshold and two-pass `loudnorm` filter from already-measured
/// integrated / short-term / LRA / true-peak figures and one of four
/// catalogued presets. It does not run FFmpeg, does not import dart:io,
/// and does not claim that a platform or broadcast authority has
/// reviewed or accepted the programme. Callers opt in by compiling a
/// [LoudnessConformPlan].
library;

export 'loudness_conform_estimate.dart';
export 'loudness_conform_filter.dart';
export 'loudness_conform_input.dart';
export 'loudness_conform_plan.dart';
export 'loudness_conform_planner.dart';
export 'loudness_conform_preset.dart';
export 'loudness_conform_preset_id.dart';
export 'loudness_conform_warning.dart';
