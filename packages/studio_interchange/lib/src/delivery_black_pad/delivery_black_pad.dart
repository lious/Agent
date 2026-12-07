/// Phase 35.02 delivery black-frame pad planner contracts and the
/// FFmpeg `tpad` command compiler.
///
/// This module only plans a delivery black-frame pad filter graph
/// from a caller-declared positive `stop_duration` (seconds) and
/// pad color (or a catalogued apply-preset duration and color). It
/// does not invent a pad duration, emit `stop_mode=clone`, modify
/// freeze_hold, or substitute `loop` / `fade` for a black pad. When
/// the pad duration is missing or `stop_duration=0`, the planner
/// returns [DeliveryBlackPadIssueCode.insufficientBlackPadSpec]
/// and an empty filter graph — bare `tpad` and `stop_duration=0`
/// keep the source frame count / SHA and must not count as a
/// successful pad. Negative, non-finite, or an attempt to emit
/// `stop_mode=clone` returns
/// [DeliveryBlackPadIssueCode.invalidBlackPadSpec] and an empty
/// graph. The planner never clamps and never emits a bare `tpad`.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=tpad`, plus Phase 35 plan §35.02). The
/// compiler always writes
/// `tpad=stop_mode=add:stop_duration=…:color=…,format=yuv420p`
/// with that key order. It never writes `enable=`, `start_mode`,
/// `start_duration`, or `clone`. This increment does not emit
/// other tpad options.
///
/// Apply presets that omit `stop_duration` use the preset's locked
/// duration. [DeliveryBlackPadPreset.reportOnly] does not invent a
/// pad. The workbench default suggestion is
/// [DeliveryBlackPadPreset.padBlack1s]. The planner itself never
/// launches FFmpeg.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// use `(1 << 53) - 1`.
///
/// Public type names ([DeliveryBlackPadPlanner],
/// [DeliveryBlackPadPlan], [DeliveryBlackPadRequest],
/// [PlannedDeliveryBlackPad], [DeliveryBlackPadPreset],
/// [DeliveryBlackPadConfig], [DeliveryBlackPadIssue],
/// [DeliveryBlackPadIssueCode], [DeliveryBlackPadIssueSeverity])
/// are chosen so they do not collide with Master QC, deliverable
/// matrix, letterbox crop, social fit, privacy blur, delivery
/// watermark, delivery orientation, delivery flip, delivery
/// photosensitivity, delivery delogo, delivery fillborders,
/// delivery scale, delivery crop, freeze hold, or interchange
/// model types already exported by the package barrel.
library;

export 'delivery_black_pad_config.dart';
export 'delivery_black_pad_models.dart';
export 'delivery_black_pad_plan.dart';
export 'delivery_black_pad_planner.dart';
