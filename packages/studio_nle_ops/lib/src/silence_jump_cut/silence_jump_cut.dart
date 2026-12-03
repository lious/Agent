/// Phase 18.01 silence / breath jump-cut contracts, compact-timeline
/// mapping, and the FFmpeg 7.1.5 `trim` / `atrim` / `afade` / `concat`
/// filter-graph compiler.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals.
///
/// The planner compiles a validated [SilenceJumpCutConfig] into
/// deterministic `-filter_complex` strings. It does not run FFmpeg.
library;

export 'jump_cut_models.dart';
export 'jump_cut_time_mapping.dart';
export 'silence_jump_cut_config.dart';
export 'silence_jump_cut_plan.dart';
export 'silence_jump_cut_planner.dart';
