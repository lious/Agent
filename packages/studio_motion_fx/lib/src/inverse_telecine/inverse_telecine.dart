/// Deterministic 2:3 inverse-telecine planner.
///
/// Compiles frame size, frame rate, source duration, a built-in or
/// custom preset, a caller-declared field order (`tff` or `bff`) and
/// a "this is 2:3 telecine material" preset or equivalent flag into a
/// reproducible FFmpeg `fieldmatch` + `decimate` graph. Locked
/// options are `fieldmatch` `order` / `mode=pc` and `decimate`
/// `cycle=5`. The export graph is the documented single-stream form
/// `[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]`
/// (or `order=bff`). `order` is always written explicitly; `order=auto`
/// and an omitted `order` are never emitted.
///
/// The planner never invents field-order or telecine detection, never
/// reads a container `field_order`, never launches FFmpeg, and never
/// substitutes `detelecine`, `bwdif`, `yadif`, `fps`, `setpts` or
/// `minterpolate` for inverse telecine. A missing complete declaration
/// emits an empty graph with `insufficientIvtcSpec`. An illegal field
/// order token (for example `auto`) emits an empty graph with
/// `invalidIvtcSpec`. A wrong but legal declaration is honoured as
/// written rather than auto-guessed. `report_only` is also an empty
/// graph and echoes the declared field order and cycle. Web-safe: no
/// `dart:io`.
library;

export 'inverse_telecine_enums.dart';
export 'inverse_telecine_exceptions.dart';
export 'inverse_telecine_plan.dart';
export 'inverse_telecine_planner.dart';
export 'inverse_telecine_preset.dart';
export 'inverse_telecine_request.dart';
