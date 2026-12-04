/// Phase 25.02 privacy blur / mosaic / solid-bar planner contracts
/// and the FFmpeg `crop` + `boxblur` / `geq` + `overlay` (with
/// `enable` time windows) command compiler.
///
/// This module only plans privacy covering for caller-provided
/// rectangles and time windows. It does not detect faces, license
/// plates, or any other objects, and never invents regions. When no
/// usable region is provided, the planner returns
/// [PrivacyBlurIssueCode.insufficientPrivacyRegions] and an empty
/// filter graph — it never emits a pass-through that could be
/// mistaken for a covered picture.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings use
/// `(1 << 53) - 1`.
///
/// Public type names ([PrivacyBlurPlanner], [PrivacyBlurPlan],
/// [PrivacyBlurRequest], [PrivacyBlurRegion], [PrivacyBlurRect],
/// [PlannedPrivacyBlurRegion], [PrivacyBlurPreset],
/// [PrivacyBlurConfig], [PrivacyBlurIssue], [PrivacyBlurIssueCode])
/// are chosen so they do not collide with Master QC, deliverable
/// matrix, or interchange model types already exported by the
/// package barrel.
library;

export 'privacy_blur_config.dart';
export 'privacy_blur_models.dart';
export 'privacy_blur_plan.dart';
export 'privacy_blur_planner.dart';
