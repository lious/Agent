/// Deterministic deinterlace (bwdif / yadif) planner.
///
/// Compiles frame size, frame rate, duration, a built-in or custom
/// preset, an optional caller-supplied field-parity hint and an
/// interlacedDeclared flag into a reproducible FFmpeg `bwdif` or
/// `yadif` graph. The planner never invents field-order detection
/// timestamps, never launches FFmpeg, and never substitutes blur or
/// denoise for deinterlace. `report_only` emits an empty graph.
/// Web-safe: no `dart:io`.
library;

export 'deinterlace_enums.dart';
export 'deinterlace_exceptions.dart';
export 'deinterlace_plan.dart';
export 'deinterlace_planner.dart';
export 'deinterlace_preset.dart';
export 'deinterlace_request.dart';
