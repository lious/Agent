/// Enumerations for the motion finisher-bake planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'finisher_bake_exceptions.dart';

/// Whether [MotionFinisherBakePlan.filterGraph] is compiled for export or preview.
enum MotionFinisherBakeOutputIntent {
  /// Labeled export graph ending in `format=yuv420p` on each applied segment.
  export('export'),

  /// Labeled preview graph ending in `format=rgb24` on each applied segment.
  preview('preview');

  /// Creates an output intent with its stable [id].
  const MotionFinisherBakeOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an output intent by [id], trimming surrounding whitespace.
  static MotionFinisherBakeOutputIntent fromId(
    String id, [
    String name = 'intent',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'intent must be a non-empty string',
      );
    }
    for (final value in MotionFinisherBakeOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name "$trimmed" is not a supported motion finisher-bake output intent',
    );
  }
}

/// Which in-package planner produced an applied bake segment.
enum MotionFinisherBakeSegmentFamily {
  /// Segment came from [SmartblurPlanner].
  smartblur('smartblur'),

  /// Segment came from [DblurPlanner].
  dblur('dblur');

  /// Creates a family with its stable [id].
  const MotionFinisherBakeSegmentFamily(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a family by [id], trimming surrounding whitespace.
  static MotionFinisherBakeSegmentFamily fromId(
    String id, [
    String name = 'family',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'family must be a non-empty string',
      );
    }
    for (final value in MotionFinisherBakeSegmentFamily.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name "$trimmed" is not a supported motion finisher-bake segment family',
    );
  }
}

/// Structured warning / soft-error attached to a compiled bake plan.
enum MotionFinisherBakeWarningCode {
  /// A report_only segment was skipped (empty contribution).
  reportOnlySkipped('report_only_skipped'),

  /// An empty / insufficient / failed segment plan was skipped.
  segmentSkipped('segment_skipped'),

  /// Every candidate segment was skipped; empty bake graph.
  insufficientBakeSpec('insufficient_bake_spec'),

  /// Unknown / forbidden segment id or illegal combination; empty graph.
  invalidBakeSpec('invalid_bake_spec');

  /// Creates a warning code with its stable [id].
  const MotionFinisherBakeWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static MotionFinisherBakeWarningCode fromId(
    String id, [
    String name = 'code',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'code must be a non-empty string',
      );
    }
    for (final value in MotionFinisherBakeWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name "$trimmed" is not a supported motion finisher-bake warning',
    );
  }
}
