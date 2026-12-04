/// Deterministic single-stream keystone / perspective planner.
///
/// Compiles frame size, frame rate, source duration, a built-in or
/// custom preset, an optional four-corner override and an optional
/// interpolation into a reproducible FFmpeg `perspective` graph. The
/// caller supplies the four source corners `(x0,y0)–(x3,y3)` that
/// should land on the output corners, or uses a documented inset
/// preset. Locked FFmpeg options are `sense=source` and `eval=init`;
/// interpolation defaults to `linear` (`cubic` is the only other
/// accepted value). Output size stays equal to the source size.
/// Corner tokens are decimal numeric literals (never `W` / `H`
/// expressions). The output-frame corners correspond to `(0,0)`,
/// `(width,0)`, `(0,height)`, `(width,height)` using the source
/// width / height literals, not `width-1` / `height-1`.
///
/// The planner never invents corner detection, never reads EXIF,
/// gravity or gyroscope metadata, never launches FFmpeg, and never
/// substitutes `rotate`, `deskew_rotate`, `transpose`, `pad`,
/// `crop`, `lenscorrection` or titles `perspectiveDepth` for a
/// keystone correction. A missing or incomplete quad emits an empty
/// graph with `insufficientKeystoneSpec` so a silent identity
/// `perspective` cannot masquerade as a completed correction.
/// `report_only` is also an empty graph. Web-safe: no `dart:io`.
library;

export 'keystone_perspective_enums.dart';
export 'keystone_perspective_exceptions.dart';
export 'keystone_perspective_plan.dart';
export 'keystone_perspective_planner.dart';
export 'keystone_perspective_preset.dart';
export 'keystone_perspective_request.dart';
