/// Deterministic editorial xfade / acrossfade transition planner.
///
/// Compiles clip in/out points, a built-in or custom preset, target
/// frame size and frame rate into a timed seam plan, reproducible
/// FFmpeg `xfade` (and optional `acrossfade`) graphs, canonical JSON
/// and a Markdown rundown. This module is an editorial join-seam
/// planner, not a substitute for Phase 15 3D transition shaders.
/// Web-safe: no `dart:io`.
library;

export 'edit_transition_enums.dart';
export 'edit_transition_exceptions.dart';
export 'edit_transition_plan.dart';
export 'edit_transition_planner.dart';
export 'edit_transition_preset.dart';
export 'edit_transition_request.dart';
