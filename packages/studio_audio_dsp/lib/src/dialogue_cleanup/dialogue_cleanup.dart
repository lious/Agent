/// Phase 20.01 dialogue cleanup and mastering chain contracts, plus
/// the deterministic FFmpeg 7.1.5 filter-graph compiler.
/// Web-safe: no dart:io.
///
/// This library plans a validated voice-repair chain (de-plosive
/// high-pass, optional `afftdn`, noise gate, clarity EQ, de-esser,
/// compressor, true-peak limiter) from a diagnostic profile and one
/// of four catalogued presets. It does not run FFmpeg, does not
/// import dart:io, and does not enable a limiter on a default export
/// path — callers opt in by compiling a [DialogueCleanupPlan].
library;

export 'dialogue_cleanup_plan.dart';
export 'dialogue_cleanup_planner.dart';
export 'dialogue_cleanup_preset.dart';
export 'dialogue_cleanup_preset_id.dart';
export 'dialogue_cleanup_warning.dart';
export 'dialogue_clarity_eq_spec.dart';
export 'dialogue_de_esser_spec.dart';
export 'dialogue_de_plosive_spec.dart';
export 'dialogue_diagnostic_profile.dart';
export 'dialogue_improvement_estimate.dart';
export 'dialogue_master_limiter_spec.dart';
export 'dialogue_noise_gate_spec.dart';
