/// Deterministic single-stream video freeze-hold planner.
///
/// Compiles frame size, frame rate, source duration, a built-in or
/// custom preset, optional head / tail hold overrides and an optional
/// in-point into a reproducible FFmpeg `tpad` graph
/// (`start_mode=clone` / `start_duration` and/or `stop_mode=clone` /
/// `stop_duration`). The planner never invents freeze detection
/// in/out points, never launches FFmpeg, never changes playback rate,
/// and never substitutes `setpts` / `atempo`, bookend `fade`,
/// two-input `xfade`, or `loop` for a single-stream clone hold.
/// `report_only`, `insufficientFreezeRoom` and `invalidFreezeSpec`
/// emit an empty graph. Web-safe: no `dart:io`.
library;

export 'freeze_hold_enums.dart';
export 'freeze_hold_exceptions.dart';
export 'freeze_hold_plan.dart';
export 'freeze_hold_planner.dart';
export 'freeze_hold_preset.dart';
export 'freeze_hold_request.dart';
