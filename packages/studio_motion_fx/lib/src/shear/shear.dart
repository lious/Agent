/// Deterministic keep-size shear planner.
///
/// Compiles frame size, frame rate, source duration and a caller-declared
/// `shx` / `shy` pair (closed interval [-2, 2]) into a reproducible
/// FFmpeg `shear` graph. Locked option order follows this host's
/// AVOptions: `shx`, `shy`, `fillcolor`, `interp`. The documented
/// export graphs are
/// `[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]`
/// and
/// `[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]`.
/// All four keys are always written; a bare `shear`, the `c` alias,
/// and `enable=` are never emitted.
///
/// The planner never invents automatic skew detection, never reads a
/// stabilization rolling-shutter shear field, never launches FFmpeg,
/// and never substitutes `rotate`, `perspective`, `pad`, `crop` or
/// `setsar` for keep-size shear. A missing complete declaration, or
/// `shx=0` and `shy=0` together, emits an empty graph with
/// `insufficientShearSpec`. Out-of-range factors or an illegal
/// `interp` / `fillcolor` emit an empty graph with
/// `invalidShearSpec` and are not clamped. Non-finite numbers are
/// rejected with [ArgumentError] at construction and JSON. A
/// zero-factor `shear=shx=0:shy=0:fillcolor=black:interp=bilinear`
/// graph is bit-identical to a bare `shear` on this host, but is
/// **not** identity, so it is never used as `report_only` and never
/// claimed as "applied with unchanged pixels". `report_only` is an
/// empty graph and echoes the declared `shx` / `shy` / `fillcolor` /
/// `interp` and frame size. Web-safe: no `dart:io`.
library;

export 'shear_enums.dart';
export 'shear_exceptions.dart';
export 'shear_plan.dart';
export 'shear_planner.dart';
export 'shear_preset.dart';
export 'shear_request.dart';
