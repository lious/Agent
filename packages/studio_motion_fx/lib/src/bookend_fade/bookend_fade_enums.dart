/// Enumerations for the bookend fade planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'bookend_fade_exceptions.dart';

/// FFmpeg 7.1.5 `fade` direction (`type` / `t`).
///
/// Verified against `/usr/bin/ffmpeg -h filter=fade` on
/// FFmpeg 7.1.5-0+deb13u1: `in` or `out` (default `in`).
enum BookendFadeDirection {
  /// Fade from the solid color into the picture (`t=in`).
  fadeIn('in'),

  /// Fade from the picture into the solid color (`t=out`).
  fadeOut('out');

  /// Creates a direction with its stable FFmpeg wire [id].
  const BookendFadeDirection(this.id);

  /// FFmpeg `t=` / `type=` identifier.
  final String id;

  /// Looks up a direction by [id], trimming surrounding whitespace.
  static BookendFadeDirection fromId(String id, [String name = 'direction']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw BookendFadeException(
        BookendFadeErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in BookendFadeDirection.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name "$trimmed" is not a supported bookend fade direction',
    );
  }
}

/// Whether [BookendFadePlan.filterGraph] is the preview or export graph.
enum BookendFadeOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const BookendFadeOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static BookendFadeOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw BookendFadeException(
        BookendFadeErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in BookendFadeOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name "$trimmed" is not a supported bookend fade output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled bookend plan.
enum BookendFadeWarningCode {
  /// A requested fade duration was clamped into the accepted range.
  fadeDurationClamped('fade_duration_clamped'),

  /// Fade-in plus fade-out exceeds the program duration. The plan emits
  /// an empty filter graph and surfaces
  /// [BookendFadeErrorCode.insufficientBookendRoom].
  insufficientBookendRoom('insufficientBookendRoom'),

  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// Caller overrode the preset fade color.
  colorOverride('color_override');

  /// Creates a warning code with its stable [id].
  const BookendFadeWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static BookendFadeWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw BookendFadeException(
        BookendFadeErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in BookendFadeWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name "$trimmed" is not a supported bookend fade warning',
    );
  }
}
