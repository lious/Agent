/// Phase 36.02 delivery finisher bake planner contracts and the
/// compose-only filter graph compiler.
///
/// This module only plans a delivery finisher bake filter graph by
/// chaining locked short graphs from already-landed planners in this
/// package (crop / scale / fillborders / black pad). It does not
/// hand-write a second set of `crop=` / `tpad=` / `scale=`
/// semantics, emit `stop_mode=clone`, modify freeze_hold, or
/// substitute `letterbox_crop` / `social_fit`. Domain order is
/// geometry first, then black pad — reversing that returns
/// [DeliveryFinisherBakeIssueCode.invalidBakeSpec] and an empty
/// graph. report_only / empty / insufficient child segments are
/// skipped; when every segment is skipped the planner returns
/// [DeliveryFinisherBakeIssueCode.insufficientBakeSpec] and an
/// empty graph — never a passthrough of the source as a successful
/// bake. Intermediate pads are rewritten; the final pad is always
/// `[vout]`.
///
/// The locked default chain is
/// [DeliveryFinisherBakePreset.cropThenBlack1s]
/// (`delivery_bake_crop_then_black_1s`):
/// `[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`.
/// The planner itself never launches FFmpeg.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// use `(1 << 53) - 1`.
///
/// Public type names ([DeliveryFinisherBakePlanner],
/// [DeliveryFinisherBakePlan], [DeliveryFinisherBakeRequest],
/// [PlannedDeliveryFinisherBake], [DeliveryFinisherBakePreset],
/// [DeliveryFinisherBakeConfig], [DeliveryFinisherBakeIssue],
/// [DeliveryFinisherBakeIssueCode], [DeliveryFinisherBakeIssueSeverity])
/// are chosen so they do not collide with Master QC, deliverable
/// matrix, letterbox crop, social fit, privacy blur, delivery
/// watermark, delivery orientation, delivery flip, delivery
/// photosensitivity, delivery delogo, delivery fillborders,
/// delivery scale, delivery crop, delivery black pad, freeze hold,
/// or interchange model types already exported by the package
/// barrel.
library;

export 'delivery_finisher_bake_config.dart';
export 'delivery_finisher_bake_models.dart';
export 'delivery_finisher_bake_plan.dart';
export 'delivery_finisher_bake_planner.dart';
