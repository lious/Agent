/// Deterministic single-stream small-angle deskew-rotate planner.
///
/// Compiles frame size, frame rate, source duration, a built-in or
/// custom preset, an optional degree override, an optional fill color
/// and an optional bilinear flag into a reproducible FFmpeg `rotate`
/// graph. The angle is supplied in degrees. Caller-facing values use
/// the mathematical / visual convention (positive = counterclockwise)
/// and are compiled with one locked radians spelling:
/// `a=PI*<ffmpeg_deg>/180` where `ffmpeg_deg = -api_deg`, because
/// FFmpeg 7.1.5 `rotate` treats a positive `a` as visual clockwise.
/// Output size is locked to `ow=iw:oh=ih`
/// with cut corners filled by `c=` (default `black`).
///
/// The planner never invents a horizon detection, never reads EXIF or
/// gravity metadata, never launches FFmpeg, never changes playback
/// rate, and never substitutes `transpose`, `hflip`, `vflip`, `setpts`
/// or `atempo`, or an expanded output size, for a same-size deskew.
/// Angles outside the inclusive `[-15, 15]` degree window are clamped
/// with a warning. A 0° request and `report_only` emit an empty graph
/// so a silent `rotate=a=0` cannot masquerade as a completed deskew.
/// Web-safe: no `dart:io`.
library;

export 'deskew_rotate_enums.dart';
export 'deskew_rotate_exceptions.dart';
export 'deskew_rotate_plan.dart';
export 'deskew_rotate_planner.dart';
export 'deskew_rotate_preset.dart';
export 'deskew_rotate_request.dart';
