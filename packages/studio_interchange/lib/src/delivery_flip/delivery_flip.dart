/// Phase 29.02 delivery mirror-flip planner contracts and the
/// FFmpeg `hflip` / `vflip` command compiler.
///
/// This module only plans a delivery mirror flip for a caller-declared
/// flip enum (or a catalogued preset default). It does not invent
/// selfie-mirror detection, read EXIF / orientation mirror flags, or
/// substitute for `delivery_orientation` `transpose` (including a
/// `clock,clock` 180° chain), arbitrary `rotate`, `social_fit`
/// scale/pad, or `letterbox_crop`. When no legal flip spec remains,
/// the planner returns [DeliveryFlipIssueCode.insufficientFlipSpec]
/// and an empty filter graph — it never emits a pass-through that
/// could be mistaken for a flipped master.
///
/// Width and height are never swapped. The locked both-axes chain is
/// `hflip,vflip` followed by `format=yuv420p` (the same output-format
/// convention as the Increment 28.02 orientation planner). Verified
/// against FFmpeg 7.1.5 (`ffmpeg -h filter=hflip` / `vflip`): both
/// filters have no geometry parameters; this compiler never writes
/// timeline `enable=` expressions or `passthrough`.
///
/// This planner does not replace `delivery_orientation`, `social_fit`,
/// or `letterbox_crop`.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings use
/// `(1 << 53) - 1`.
///
/// Public type names ([DeliveryFlipPlanner], [DeliveryFlipPlan],
/// [DeliveryFlipRequest], [PlannedDeliveryFlip], [DeliveryFlipKind],
/// [DeliveryFlipPreset], [DeliveryFlipConfig], [DeliveryFlipIssue],
/// [DeliveryFlipIssueCode], [DeliveryFlipIssueSeverity]) are chosen
/// so they do not collide with Master QC, deliverable matrix,
/// letterbox crop, privacy blur, delivery watermark, delivery
/// orientation, or interchange model types already exported by the
/// package barrel.
library;

export 'delivery_flip_config.dart';
export 'delivery_flip_models.dart';
export 'delivery_flip_plan.dart';
export 'delivery_flip_planner.dart';
