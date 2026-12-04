/// Phase 34.02 delivery even-crop planner contracts and the
/// FFmpeg `crop` command compiler.
///
/// This module only plans a delivery crop filter graph from a
/// caller-declared even target width and height plus an optional
/// origin `x` / `y` (or a catalogued apply-preset size and origin).
/// It does not invent a target size, auto-fit a delivery platform,
/// detect a letterbox, or substitute `scale` / `pad` /
/// `letterbox_crop` / `social_fit` for a crop. When width or height
/// is missing (including a partial pair), the planner returns
/// [DeliveryCropIssueCode.insufficientCropSpec] and an empty filter
/// graph — it never mixes a partial caller spec with preset
/// defaults and never invents a centered TARGET. Illegal targets
/// or origins return [DeliveryCropIssueCode.invalidCropSpec] and
/// an empty graph. The planner never emits a bare `crop` or a
/// `crop=W:H` token without `X:Y` (a bare `crop` and same-size
/// `crop=320:180` are bit-level identity on the 320×180 FFmpeg
/// 7.1.5 board and must not count as a successful crop).
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=crop`, plus Phase 34 plan §34.02). The
/// compiler first resolves a missing origin as integer literals
/// (centered, or the catalogued topleft origin) and always writes
/// `crop=W:H:X:Y,format=yuv420p`. It never writes expressions
/// such as `iw`, `ih`, or `(in_w-out_w)/2`, never writes
/// `keep_aspect=1`, and never writes timeline `enable=`
/// expressions. Odd, non-positive, non-integer, or out-of-bounds
/// windows are rejected here — local FFmpeg 7.1.5 silently shrinks
/// `crop=161:91` to 160×90 (and may even share the centered
/// 160×90 pixel SHA), so the planner must not rely on the binary
/// to reject odd targets. Oversized windows such as `crop=640:360`
/// on a 320×180 source fail filter init (exit −22); the planner
/// rejects them itself. This increment does not emit other crop
/// options.
///
/// Apply presets that omit target width and height use the
/// preset's locked size. [DeliveryCropPreset.reportOnly] does
/// not invent a target. The workbench default suggestion is
/// [DeliveryCropPreset.crop160x90]. The planner itself never
/// launches FFmpeg.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// use `(1 << 53) - 1`.
///
/// Public type names ([DeliveryCropPlanner],
/// [DeliveryCropPlan], [DeliveryCropRequest],
/// [PlannedDeliveryCrop], [DeliveryCropPreset],
/// [DeliveryCropConfig], [DeliveryCropIssue],
/// [DeliveryCropIssueCode], [DeliveryCropIssueSeverity]) are
/// chosen so they do not collide with Master QC, deliverable
/// matrix, letterbox crop, social fit, privacy blur, delivery
/// watermark, delivery orientation, delivery flip, delivery
/// photosensitivity, delivery delogo, delivery fillborders,
/// delivery scale, or interchange model types already exported
/// by the package barrel.
library;

export 'delivery_crop_config.dart';
export 'delivery_crop_models.dart';
export 'delivery_crop_plan.dart';
export 'delivery_crop_planner.dart';
