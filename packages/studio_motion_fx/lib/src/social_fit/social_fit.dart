/// Deterministic social-frame fit render planner.
///
/// Compiles source and target pixel size, an admitted aspect (16:9 /
/// 9:16 / 1:1 / 4:5), a built-in or custom fit preset and an optional
/// caller-supplied reframe window into a reproducible FFmpeg `scale` /
/// `crop` / `pad` / `boxblur` graph. Letterbox, pillarbox, center-crop
/// and blur-fill are rendered from geometry alone. This module does
/// not invent subject tracking and is not a substitute for auto-reframe
/// window planning or the delivery matrix. Web-safe: no `dart:io`.
library;

export 'social_fit_color.dart';
export 'social_fit_enums.dart';
export 'social_fit_exceptions.dart';
export 'social_fit_plan.dart';
export 'social_fit_planner.dart';
export 'social_fit_preset.dart';
export 'social_fit_request.dart';
