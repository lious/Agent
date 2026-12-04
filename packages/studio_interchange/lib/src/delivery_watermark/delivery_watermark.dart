/// Phase 27.02 persistent delivery-watermark burn-in planner contracts
/// and the FFmpeg `drawtext` / `overlay` command compiler.
///
/// This module only plans persistent watermark burn-in for
/// caller-provided text and/or logo geometry (or catalogued preset
/// defaults). It does not invent logo detection boxes, auto-find
/// corner bugs, or substitute for `delivery_bumpers` timed cards /
/// `caption_burnin` ASS. It does not replace `social_fit`,
/// letterbox_crop, privacy_blur, or safe-zone geometry. When no
/// usable text and no usable logo geometry remain, the planner returns
/// [DeliveryWatermarkIssueCode.insufficientWatermarkPayload] and an
/// empty filter graph — it never emits a pass-through that could be
/// mistaken for a watermarked master.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings use
/// `(1 << 53) - 1`.
///
/// Public type names ([DeliveryWatermarkPlanner],
/// [DeliveryWatermarkPlan], [DeliveryWatermarkRequest],
/// [DeliveryWatermarkTextPayload], [DeliveryWatermarkLogoGeometry],
/// [PlannedDeliveryWatermarkText], [PlannedDeliveryWatermarkLogo],
/// [DeliveryWatermarkPreset], [DeliveryWatermarkConfig],
/// [DeliveryWatermarkIssue], [DeliveryWatermarkIssueCode],
/// [DeliveryWatermarkAnchor]) are chosen so they do not collide with
/// Master QC, deliverable matrix, letterbox crop, privacy blur, or
/// interchange model types already exported by the package barrel.
library;

export 'delivery_watermark_config.dart';
export 'delivery_watermark_models.dart';
export 'delivery_watermark_plan.dart';
export 'delivery_watermark_planner.dart';
