/// Deterministic single-stream video bookend fade planner.
///
/// Compiles frame size, frame rate, program duration, a built-in or
/// custom preset, optional fade-in / fade-out overrides and an optional
/// fade color into a reproducible FFmpeg `fade` graph (time-based
/// `t` / `st` / `d` / `c`). The planner never invents fade detection
/// timestamps, never launches FFmpeg, and never substitutes two-input
/// `xfade` / `fadeblack` or delivery bumper cards for a single-stream
/// bookend. `report_only` and `insufficientBookendRoom` emit an empty
/// graph. Web-safe: no `dart:io`.
library;

export 'bookend_fade_enums.dart';
export 'bookend_fade_exceptions.dart';
export 'bookend_fade_plan.dart';
export 'bookend_fade_planner.dart';
export 'bookend_fade_preset.dart';
export 'bookend_fade_request.dart';
