/// Enumerations for the deskew-rotate planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deskew_rotate_exceptions.dart';

/// Sign of the applied deskew, following the mathematical convention
/// that a positive angle is counterclockwise.
enum DeskewRotateDirection {
  /// Positive angle: counterclockwise (CCW).
  counterclockwise('counterclockwise'),

  /// Negative angle: clockwise (CW).
  clockwise('clockwise'),

  /// Zero angle or empty no-op / report-only graph.
  none('none');

  /// Creates a direction with its stable [id].
  const DeskewRotateDirection(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a direction by [id], trimming surrounding whitespace.
  static DeskewRotateDirection fromId(
    String id, [
    String name = 'direction',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeskewRotateDirection.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name "$trimmed" is not a supported deskew-rotate direction',
    );
  }
}

/// Whether [DeskewRotatePlan.filterGraph] is the preview or export graph.
enum DeskewRotateOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const DeskewRotateOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static DeskewRotateOutputIntent fromId(
    String id, [
    String name = 'intent',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeskewRotateOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name "$trimmed" is not a supported deskew-rotate output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled deskew plan.
enum DeskewRotateWarningCode {
  /// A requested angle was clamped into the inclusive `[-15, 15]` degree
  /// window.
  angleClamped('angle_clamped'),

  /// A 0° request emits an empty filter graph instead of `rotate=a=0`.
  zeroAngleEmpty('zero_angle_empty'),

  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// An illegal deskew combination. The plan emits an empty filter
  /// graph and surfaces [DeskewRotateErrorCode.invalidDeskewSpec].
  invalidDeskewSpec('invalidDeskewSpec');

  /// Creates a warning code with its stable [id].
  const DeskewRotateWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static DeskewRotateWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeskewRotateWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name "$trimmed" is not a supported deskew-rotate warning',
    );
  }
}
