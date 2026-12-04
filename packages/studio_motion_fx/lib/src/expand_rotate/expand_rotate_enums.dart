/// Enumerations for the expand-rotate planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'expand_rotate_exceptions.dart';

/// Sign of the applied expand-rotate, following the mathematical
/// convention that a positive angle is counterclockwise.
enum ExpandRotateDirection {
  /// Positive angle: counterclockwise (CCW).
  counterclockwise('counterclockwise'),

  /// Negative angle: clockwise (CW).
  clockwise('clockwise'),

  /// Zero angle or empty no-op / report-only / rejected graph.
  none('none');

  /// Creates a direction with its stable [id].
  const ExpandRotateDirection(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a direction by [id], trimming surrounding whitespace.
  static ExpandRotateDirection fromId(String id, [String name = 'direction']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in ExpandRotateDirection.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      '$name "$trimmed" is not a supported expand-rotate direction',
    );
  }
}

/// Whether [ExpandRotatePlan.filterGraph] is the preview or export graph.
enum ExpandRotateOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const ExpandRotateOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static ExpandRotateOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in ExpandRotateOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      '$name "$trimmed" is not a supported expand-rotate output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled expand plan.
enum ExpandRotateWarningCode {
  /// A 0° request emits an empty filter graph instead of `rotate=a=0`.
  zeroAngleEmpty('zero_angle_empty'),

  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// An absolute angle of 90° or more (or a non-finite angle that
  /// reached the planner) is rejected with an empty graph rather
  /// than being clamped or swapped.
  rightAngleUseOrientationOrFlip('right_angle_use_orientation_or_flip');

  /// Creates a warning code with its stable [id].
  const ExpandRotateWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static ExpandRotateWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in ExpandRotateWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      '$name "$trimmed" is not a supported expand-rotate warning',
    );
  }
}
