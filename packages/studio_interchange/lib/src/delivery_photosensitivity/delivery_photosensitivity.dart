/// Phase 30.02 delivery photosensitivity (flash-suppression) planner
/// contracts and the FFmpeg `photosensitivity` command compiler.
///
/// This module only plans a delivery photosensitivity filter graph
/// from caller-declared `frames` / `threshold` / `skip` values (or a
/// catalogued preset default). It does not analyze frames, invent
/// flash detection, or emit a conclusion that the content is
/// "judged safe". When no legal photosensitivity spec remains, the
/// planner returns
/// [DeliveryPhotosensitivityIssueCode.insufficientPhotosensitivitySpec]
/// and an empty filter graph — it never emits a pass-through that
/// could be mistaken for a suppressed master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=photosensitivity` and Phase 30 plan §2):
/// `frames` 2–240 (default 30), `threshold` 0.1–filter upper bound
/// (default 1.0, smaller is stricter), `skip` 1–1024 (default 1).
/// The compiler writes long option names in the locked key order
/// `frames`, `threshold`, `skip`, then appends `format=yuv420p`.
/// It never writes timeline `enable=` expressions or `bypass`
/// (bypass=1 was confirmed to leave pixels identical to the source
/// and must not be used as `report_only`).
///
/// This planner does not replace `deflicker`, and must not be
/// substituted with `tblend`, `tmix`, `eq`, `hqdn3d`, or exposure
/// reduction. The planner itself never launches FFmpeg.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// and the `threshold` upper bound use `(1 << 53) - 1`.
///
/// Public type names ([DeliveryPhotosensitivityPlanner],
/// [DeliveryPhotosensitivityPlan], [DeliveryPhotosensitivityRequest],
/// [PlannedDeliveryPhotosensitivity], [DeliveryPhotosensitivityPreset],
/// [DeliveryPhotosensitivityConfig], [DeliveryPhotosensitivityIssue],
/// [DeliveryPhotosensitivityIssueCode],
/// [DeliveryPhotosensitivityIssueSeverity]) are chosen so they do
/// not collide with Master QC, deliverable matrix, letterbox crop,
/// privacy blur, delivery watermark, delivery orientation, delivery
/// flip, or interchange model types already exported by the package
/// barrel.
library;

export 'delivery_photosensitivity_config.dart';
export 'delivery_photosensitivity_models.dart';
export 'delivery_photosensitivity_plan.dart';
export 'delivery_photosensitivity_planner.dart';
