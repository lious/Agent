/// Deterministic keep-size directional blur planner.
///
/// Compiles frame size, frame rate, source duration and a caller-declared
/// `angle` (degrees, closed interval [0, 360]) / `radius` (closed
/// interval [0, 8192]) pair into a reproducible FFmpeg `dblur` graph.
/// Locked option order follows this host's AVOptions: `angle`,
/// `radius`, `planes`. Applied graphs always write all three keys
/// with `planes=15`, then append `format=yuv420p` like the sibling
/// `shear` module. The documented export graphs are
/// `[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]`,
/// `[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout]`,
/// `[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]`,
/// and
/// `[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]`.
/// A bare `dblur` and `enable=` are never emitted.
///
/// The planner never invents automatic angle or radius detection,
/// never launches FFmpeg, and never substitutes `gblur`, `avgblur`,
/// `boxblur`, `tmix` or `mpdecimate` for keep-size directional blur.
/// A missing radius, or `radius=0`, emits an empty graph with
/// `insufficientDblurSpec`. Out-of-range angle or radius emit an
/// empty graph with `invalidDblurSpec` and are not clamped.
/// Non-finite numbers are rejected with [ArgumentError] at
/// construction and JSON. A bare `dblur` on this host is
/// bit-identical to `angle=45:radius=5:planes=15` and **is not**
/// identity, so it is never used as `report_only`. `radius=0` **is**
/// identity and is never claimed as an applied blur. `report_only`
/// is an empty graph and echoes the declared `angle` / `radius` /
/// `planes` and frame size. Web-safe: no `dart:io`.
library;

export 'dblur_enums.dart';
export 'dblur_exceptions.dart';
export 'dblur_plan.dart';
export 'dblur_planner.dart';
export 'dblur_preset.dart';
export 'dblur_request.dart';
