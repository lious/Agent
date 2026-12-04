/// Enumerations for the social-frame fit render planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import '../auto_reframe.dart';
import 'social_fit_exceptions.dart';

/// FFmpeg 7.1.5 spatial fit mode. Filter names used by each mode
/// (`scale`, `crop`, `pad`, `boxblur`, `split`, `overlay`, `format`)
/// were taken from `/usr/bin/ffmpeg -h filter=...` on FFmpeg
/// 7.1.5-0+deb13u1.
enum SocialFitMode {
  /// Scale the source (or reframe window) to fit inside the target
  /// and pad the remainder with a solid color (letterbox / pillarbox).
  letterbox('letterbox'),

  /// Scale-to-cover, then crop overflow from the center of the source
  /// (or of the caller-supplied reframe window).
  centerCrop('center_crop'),

  /// Scale the source (or reframe window) to fit as a sharp foreground
  /// and fill the remainder with a blurred cover of the same region.
  blurFill('blur_fill');

  /// Creates a mode with its stable JSON / plan [id].
  const SocialFitMode(this.id);

  /// Stable identifier, for example `blur_fill`.
  final String id;

  /// Looks up a mode by [id], trimming surrounding whitespace.
  static SocialFitMode fromId(String id, [String name = 'mode']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in SocialFitMode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw SocialFitException(
      SocialFitErrorCode.invalidField,
      '$name "$trimmed" is not a supported social-fit mode',
    );
  }
}

/// Admitted output aspects consumed from [AdmittedAspects] plus the
/// documented 16:9 source / YouTube landscape target.
enum SocialFitAspect {
  /// 16:9 landscape (`AdmittedAspects.source16x9`), default 1920×1080.
  landscape16x9('16:9', 16, 9, 1920, 1080),

  /// 9:16 portrait (`AdmittedAspects.nineBySixteen`), default 1080×1920.
  portrait9x16('9:16', 9, 16, 1080, 1920),

  /// 1:1 square (`AdmittedAspects.oneByOne`), default 1080×1080.
  square1x1('1:1', 1, 1, 1080, 1080),

  /// 4:5 portrait (`AdmittedAspects.fourByFive`), default 1080×1350.
  portrait4x5('4:5', 4, 5, 1080, 1350);

  /// Creates an aspect with its JSON [id], ratio components and
  /// default even output size.
  const SocialFitAspect(
    this.id,
    this.ratioWidth,
    this.ratioHeight,
    this.defaultWidth,
    this.defaultHeight,
  );

  /// Stable identifier such as `16:9`.
  final String id;

  /// Integer aspect width component.
  final int ratioWidth;

  /// Integer aspect height component.
  final int ratioHeight;

  /// Default even output width for this aspect (short side 1080).
  final int defaultWidth;

  /// Default even output height for this aspect (short side 1080).
  final int defaultHeight;

  /// The existing [AspectRatio] contract this aspect consumes.
  AspectRatio get admittedAspect => AspectRatio(ratioWidth, ratioHeight);

  /// Whether [width]×[height] is exactly this aspect.
  bool matchesSize(int width, int height) =>
      width > 0 && height > 0 && width * ratioHeight == height * ratioWidth;

  /// Looks up an aspect by [id], trimming surrounding whitespace.
  static SocialFitAspect fromId(String id, [String name = 'targetAspect']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in SocialFitAspect.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw SocialFitException(
      SocialFitErrorCode.invalidField,
      '$name "$trimmed" is not an admitted social-fit aspect '
      '(16:9, 9:16, 1:1 or 4:5)',
    );
  }
}

/// Whether [SocialFitPlan.filterGraph] is the preview or export graph.
enum SocialFitOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const SocialFitOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static SocialFitOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in SocialFitOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw SocialFitException(
      SocialFitErrorCode.invalidField,
      '$name "$trimmed" is not a supported social-fit output intent',
    );
  }
}

/// Structured warning attached to a compiled social-fit plan.
enum SocialFitWarningCode {
  /// The caller-supplied reframe window was clamped or even-snapped.
  reframeWindowClamped('reframe_window_clamped'),

  /// `boxblur` radius was reduced so it stays below half the short side.
  blurRadiusClamped('blur_radius_clamped'),

  /// A requested platform safe-zone aspect does not match the output.
  safeZoneAspectMismatch('safe_zone_aspect_mismatch');

  /// Creates a warning code with its stable [id].
  const SocialFitWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static SocialFitWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in SocialFitWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw SocialFitException(
      SocialFitErrorCode.invalidField,
      '$name "$trimmed" is not a supported social-fit warning',
    );
  }
}
