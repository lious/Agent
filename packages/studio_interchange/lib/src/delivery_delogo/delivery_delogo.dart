/// Phase 31.02 delivery delogo planner contracts and the FFmpeg
/// `delogo` command compiler.
///
/// This module only plans a delivery delogo filter graph from a
/// caller-declared `x` / `y` / `w` / `h` rectangle (or a catalogued
/// fixture rectangle on an apply preset). It does not analyze
/// frames, invent logo or bug detection, or read a cover bitmap.
/// When no legal rectangle remains, the planner returns
/// [DeliveryDelogoIssueCode.insufficientDelogoSpec] and an empty
/// filter graph — it never emits a pass-through that could be
/// mistaken for a delogo'd master, and it never hands FFmpeg the
/// filter's default sentinel `x=-1` (or `y`/`w`/`h` = `-1`), which
/// fails at filter initialization on FFmpeg 7.1.5.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=delogo` and Phase 31 plan §2): options are
/// `x`/`y`/`w`/`h` (string defaults `"-1"`) and `show` (default
/// false). The compiler writes long option names in the locked key
/// order `x:y:w:h`, then appends `format=yuv420p`. It never writes
/// `show=1` or timeline `enable=` expressions.
///
/// Padding presets expand the legal source rectangle by 2 or 4 px
/// on all four sides and then clamp the expanded rectangle to the
/// frame; a legal source rect is not rejected solely because the
/// expansion overflowed the frame. This planner must not be
/// substituted with `cover_rect`, privacy `boxblur` / `geq`, solid
/// `drawbox` fill, or `fillborders`. Keys are isolated from
/// `privacyBlur*`. The planner itself never launches FFmpeg.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// use `(1 << 53) - 1`.
///
/// Public type names ([DeliveryDelogoPlanner], [DeliveryDelogoPlan],
/// [DeliveryDelogoRequest], [DeliveryDelogoRect],
/// [PlannedDeliveryDelogo], [DeliveryDelogoPreset],
/// [DeliveryDelogoConfig], [DeliveryDelogoIssue],
/// [DeliveryDelogoIssueCode], [DeliveryDelogoIssueSeverity]) are
/// chosen so they do not collide with Master QC, deliverable
/// matrix, letterbox crop, privacy blur, delivery watermark,
/// delivery orientation, delivery flip, delivery photosensitivity,
/// or interchange model types already exported by the package
/// barrel.
library;

export 'delivery_delogo_config.dart';
export 'delivery_delogo_models.dart';
export 'delivery_delogo_plan.dart';
export 'delivery_delogo_planner.dart';
