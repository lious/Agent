/// Phase 28.02 delivery orientation-correction planner contracts
/// and the FFmpeg `transpose` command compiler.
///
/// This module only plans 90°-class (and documented 180°) delivery
/// orientation correction for a caller-declared orientation enum
/// (or a catalogued preset default). It does not invent automatic
/// landscape / portrait detection, read EXIF / gravity metadata, or
/// substitute for `social_fit` scale/pad, `letterbox_crop`, arbitrary
/// `rotate`, or bumper orientation enums. When no legal orientation
/// spec remains, the planner returns
/// [DeliveryOrientationIssueCode.insufficientOrientationSpec] and an
/// empty filter graph — it never emits a pass-through that could be
/// mistaken for an orientation-corrected master.
///
/// Width/height swap rules, verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=transpose`): every `dir` value (`cclock_flip`,
/// `clock`, `cclock`, `clock_flip`) is a 90°-class transpose and
/// swaps width and height. The catalogued 180° preset emits the
/// documented chain `transpose=dir=clock,transpose=dir=clock`, which
/// swaps twice and therefore restores the source size. A pair of
/// `clock_flip` (or `cclock_flip`) is a no-op on this FFmpeg and is
/// not used. `passthrough=portrait|landscape` is emitted only when
/// the caller requests it; `passthrough=none` is never written.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings use
/// `(1 << 53) - 1`.
///
/// Public type names ([DeliveryOrientationPlanner],
/// [DeliveryOrientationPlan], [DeliveryOrientationRequest],
/// [PlannedDeliveryOrientation], [DeliveryOrientationKind],
/// [DeliveryOrientationDir], [DeliveryOrientationPassthrough],
/// [DeliveryOrientationPreset], [DeliveryOrientationConfig],
/// [DeliveryOrientationIssue], [DeliveryOrientationIssueCode],
/// [DeliveryOrientationIssueSeverity]) are chosen so they do not
/// collide with Master QC, deliverable matrix, letterbox crop,
/// privacy blur, delivery watermark, or interchange model types
/// already exported by the package barrel.
library;

export 'delivery_orientation_config.dart';
export 'delivery_orientation_models.dart';
export 'delivery_orientation_plan.dart';
export 'delivery_orientation_planner.dart';
