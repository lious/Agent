/// Phase 24.04 editorial edit-join crossfade contracts, plus the
/// deterministic FFmpeg 7.1.5 `acrossfade` / `concat` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a short overlap at already-aligned editorial
/// cut points (or between two PCM windows) so a hard cut does not
/// click, using one of four catalogued presets. It never fills
/// silence with room tone or ambience, never emits a negative
/// duration, and shortens a requested fade when the cut is too close
/// to a media edge. It does not run FFmpeg and does not import
/// dart:io. Callers opt in by compiling an [EditJoinSmoothPlan].
library;

export 'edit_join_smooth_fade_curve.dart';
export 'edit_join_smooth_filter.dart';
export 'edit_join_smooth_input.dart';
export 'edit_join_smooth_join_plan.dart';
export 'edit_join_smooth_plan.dart';
export 'edit_join_smooth_planner.dart';
export 'edit_join_smooth_preset.dart';
export 'edit_join_smooth_preset_id.dart';
export 'edit_join_smooth_seam.dart';
export 'edit_join_smooth_segment.dart';
export 'edit_join_smooth_warning.dart';
