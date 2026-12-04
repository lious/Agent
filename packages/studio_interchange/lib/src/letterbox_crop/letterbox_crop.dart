/// Phase 26.02 known-matte delivery crop planner contracts and the
/// FFmpeg `crop` (+ optional even-edge `scale` / `setsar=1`) command
/// compiler.
///
/// This module only plans delivery crops for caller-provided crop
/// rectangles or insets (or catalogued preset inset ratios × frame
/// size). It does not run `cropdetect`, invent letterbox / pillarbox
/// detection boxes, or substitute for `social_fit` (letterbox pad /
/// blurred fill), safe-zone geometry, or auto-reframe windows. When
/// no usable crop geometry remains, the planner returns
/// [LetterboxCropIssueCode.insufficientCropGeometry] and an empty
/// filter graph — it never emits a pass-through that could be
/// mistaken for a cropped master.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings use
/// `(1 << 53) - 1`.
///
/// Public type names ([LetterboxCropPlanner], [LetterboxCropPlan],
/// [LetterboxCropRequest], [LetterboxCropInsets],
/// [LetterboxCropRect], [PlannedLetterboxCrop], [LetterboxCropPreset],
/// [LetterboxCropConfig], [LetterboxCropIssue],
/// [LetterboxCropIssueCode]) are chosen so they do not collide with
/// Master QC, deliverable matrix, privacy blur, or interchange model
/// types already exported by the package barrel.
library;

export 'letterbox_crop_config.dart';
export 'letterbox_crop_models.dart';
export 'letterbox_crop_plan.dart';
export 'letterbox_crop_planner.dart';
