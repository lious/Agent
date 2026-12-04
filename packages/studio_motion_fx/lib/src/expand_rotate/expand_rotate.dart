/// Deterministic single-stream bounding-box expand-rotate planner.
///
/// Compiles frame size, frame rate, source duration, a built-in or
/// custom preset, an optional degree override, an optional fill color
/// and an optional bilinear flag into a reproducible FFmpeg `rotate`
/// graph whose output size is the even axis-aligned bounding box of
/// the rotated frame. The angle is supplied in degrees. Caller-facing
/// values use the mathematical / visual convention (positive =
/// counterclockwise) and are compiled with one locked radians
/// spelling: `a=PI*<ffmpeg_deg>/180` where `ffmpeg_deg = -api_deg`,
/// because FFmpeg 7.1.5 `rotate` treats a positive `a` as visual
/// clockwise. `ow` / `oh` are even decimal integer literals computed
/// by the planner (never `rotw` / `roth`, `hypot`, or `iw` / `ih`
/// expressions).
///
/// The planner never invents a horizon detection, never reads EXIF or
/// gravity metadata, never launches FFmpeg, never changes playback
/// rate, and never substitutes `transpose`, `hflip`, `vflip`,
/// `setpts` or `atempo`, or a same-size cut-corner deskew, for an
/// expanding rotate. Only finite non-zero angles inside the open
/// interval `(-90, 90)` degrees are applied. A 0° request emits an
/// empty graph with `zero_angle_empty` (`ok=true`) so a silent
/// `rotate=a=0` cannot masquerade as a completed rotate. An absolute
/// angle of 90° or more emits an empty graph and
/// `right_angle_use_orientation_or_flip` rather than clamping to 89°
/// or swapping the frame. Web-safe: no `dart:io`.
library;

export 'expand_rotate_enums.dart';
export 'expand_rotate_exceptions.dart';
export 'expand_rotate_plan.dart';
export 'expand_rotate_planner.dart';
export 'expand_rotate_preset.dart';
export 'expand_rotate_request.dart';
