/// Phase 20.02 scene-cut detector and shot-split planner contracts.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals.
///
/// The planner is intentionally named [SceneCutDetectorPlanner] (and
/// emits [SceneCutDetectorPlan]) so it can be exported alongside the
/// earlier [SceneCutSplitPlanner] / [SceneCutSplitPlan] from
/// `src/scene_detect/`. That earlier planner splits an already-detected
/// cut list onto a clip; this increment detects hard cuts and dissolves
/// from per-frame change samples and then compiles the shot table, NLE
/// split actions, and FFmpeg slice commands.
///
/// The planner does not run FFmpeg.
library;

export 'scene_cut_config.dart';
export 'scene_cut_models.dart';
export 'scene_cut_split_plan.dart';
export 'scene_cut_split_planner.dart';
