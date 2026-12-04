/// Phase 25.04 impulse declick / de-tick contracts, plus the
/// deterministic FFmpeg 7.1.5 `adeclick` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a full-segment or scoped `adeclick` pass that
/// removes impulsive clicks, pops, and crackle in dialogue or
/// location sound, using one of four catalogued presets. It is not
/// an editorial cut-point `acrossfade`, not de-essing or
/// de-plosive, not loudness conformity, not room-tone fill, and not
/// `adeclip` limiter repair. When the caller does not supply already
/// located impulse points the planner still runs a full-window
/// declick and never forges detection timestamps. It does not run
/// FFmpeg and does not import dart:io. Callers opt in by compiling
/// a [DeclickPlan].
library;

export 'declick_filter.dart';
export 'declick_impulse_point.dart';
export 'declick_input.dart';
export 'declick_overlap_method.dart';
export 'declick_plan.dart';
export 'declick_planner.dart';
export 'declick_preset.dart';
export 'declick_preset_id.dart';
export 'declick_reported_impulse.dart';
export 'declick_scope_window.dart';
export 'declick_warning.dart';
