/// Phase 19.02 highlight-reel / hook planner contracts, narrative-arc
/// ordering, source ↔ reel mapping, and the FFmpeg `trim` / `atrim` /
/// `concat` filter-graph compiler.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals.
///
/// The planner compiles a validated [HighlightReelConfig] plus scored
/// candidate intervals into a deterministic [HighlightReelPlan]. It
/// does not run FFmpeg.
library;

export 'highlight_reel_config.dart';
export 'highlight_reel_models.dart';
export 'highlight_reel_plan.dart';
export 'highlight_reel_planner.dart';
