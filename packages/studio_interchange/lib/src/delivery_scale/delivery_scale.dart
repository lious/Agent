/// Phase 33.02 delivery even-scale planner contracts and the
/// FFmpeg `scale` + `setsar=1` command compiler.
///
/// This module only plans a delivery stretch-scale filter graph
/// from a caller-declared even target width and height (or a
/// catalogued apply-preset size) plus an allowed libswscale
/// `flags` value. It does not invent a target size, auto-fit a
/// delivery platform, detect a letterbox, or change SAR and claim
/// that pixels changed. When no complete legal even target
/// remains, the planner returns
/// [DeliveryScaleIssueCode.insufficientScaleSpec] or
/// [DeliveryScaleIssueCode.invalidScaleSpec] and an empty filter
/// graph — it never emits a bare `scale` or a `scale=W:H` token
/// without `flags=` (both of which are bit-level identity on a
/// same-size FFmpeg 7.1.5 board and must not count as a successful
/// scale).
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=scale` and `ffmpeg -h filter=setsar`, plus
/// Phase 33 plan §33.02). The compiler always writes
/// `scale=W:H:flags=…,setsar=1,format=yuv420p`. Allowed flags are
/// only `lanczos`, `bilinear`, and `bicubic`; apply presets lock
/// `lanczos`. It never writes `force_original_aspect_ratio`,
/// timeline `enable=` expressions, `fps=`, `setpts`, or
/// `zoompan`, and it never substitutes `crop` or `pad` for a
/// stretch. Odd, non-positive, or non-integer targets are
/// rejected here — local FFmpeg 7.1.5 will happily write odd
/// `yuv420p` (`scale=1921:1080:flags=lanczos,format=yuv420p`), so
/// the planner must not rely on the binary to reject them. This
/// increment does not emit other scale options beyond the allowed
/// flags.
///
/// Apply presets that omit target width and height use the
/// preset's locked size. [DeliveryScalePreset.reportOnly] does
/// not invent a target. The workbench default suggestion is
/// [DeliveryScalePreset.scale1920x1080]. The planner itself never
/// launches FFmpeg.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// use `(1 << 53) - 1`.
///
/// Public type names ([DeliveryScalePlanner],
/// [DeliveryScalePlan], [DeliveryScaleRequest],
/// [PlannedDeliveryScale], [DeliveryScalePreset],
/// [DeliveryScaleFlags], [DeliveryScaleConfig],
/// [DeliveryScaleIssue], [DeliveryScaleIssueCode],
/// [DeliveryScaleIssueSeverity]) are chosen so they do not
/// collide with Master QC, deliverable matrix, letterbox crop,
/// privacy blur, delivery watermark, delivery orientation,
/// delivery flip, delivery photosensitivity, delivery delogo,
/// delivery fillborders, or interchange model types already
/// exported by the package barrel.
library;

export 'delivery_scale_config.dart';
export 'delivery_scale_models.dart';
export 'delivery_scale_plan.dart';
export 'delivery_scale_planner.dart';
