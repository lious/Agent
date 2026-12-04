/// Enumerations for the freeze-hold planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'freeze_hold_exceptions.dart';

/// Where a caller-driven `tpad` clone hold is applied.
///
/// Single-stream `tpad` can clone the first frame at the head and/or
/// the last frame at the tail. Mid-timeline in-points are rejected
/// with [FreezeHoldErrorCode.invalidFreezeSpec]; they are never
/// invented with `trim` / `concat` / `loop`.
enum FreezeHoldPosition {
  /// Clone the first frame (`start_mode=clone`).
  head('head'),

  /// Clone the last frame (`stop_mode=clone`).
  tail('tail'),

  /// Clone both ends in one `tpad` filter.
  headAndTail('head_and_tail'),

  /// No hold (report-only or empty no-op).
  none('none');

  /// Creates a position with its stable [id].
  const FreezeHoldPosition(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a position by [id], trimming surrounding whitespace.
  static FreezeHoldPosition fromId(String id, [String name = 'position']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in FreezeHoldPosition.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name "$trimmed" is not a supported freeze-hold position',
    );
  }
}

/// FFmpeg 7.1.5 `tpad` pad mode (`start_mode` / `stop_mode`).
///
/// Verified against `/usr/bin/ffmpeg -h filter=tpad` on
/// FFmpeg 7.1.5-0+deb13u1. This planner only emits `clone`; `add`
/// (solid-color pad) is never used as a freeze-hold substitute.
enum FreezeHoldPadMode {
  /// Clone the first (head) or last (tail) frame.
  clone('clone');

  /// Creates a pad mode with its stable FFmpeg wire [id].
  const FreezeHoldPadMode(this.id);

  /// FFmpeg `start_mode=` / `stop_mode=` identifier.
  final String id;

  /// Looks up a pad mode by [id], trimming surrounding whitespace.
  static FreezeHoldPadMode fromId(String id, [String name = 'padMode']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    if (trimmed == clone.id) {
      return clone;
    }
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name "$trimmed" is not a supported freeze-hold pad mode '
      '(only clone is accepted)',
    );
  }
}

/// Whether [FreezeHoldPlan.filterGraph] is the preview or export graph.
enum FreezeHoldOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const FreezeHoldOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static FreezeHoldOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in FreezeHoldOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name "$trimmed" is not a supported freeze-hold output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled freeze-hold plan.
enum FreezeHoldWarningCode {
  /// A requested hold duration was clamped into the accepted range.
  holdDurationClamped('hold_duration_clamped'),

  /// The source is too short to clone a frame, or no hold room remains
  /// under the output-duration cap. The plan emits an empty filter
  /// graph and surfaces [FreezeHoldErrorCode.insufficientFreezeRoom].
  insufficientFreezeRoom('insufficientFreezeRoom'),

  /// An illegal hold combination (for example a mid-timeline in-point).
  /// The plan emits an empty filter graph and surfaces
  /// [FreezeHoldErrorCode.invalidFreezeSpec].
  invalidFreezeSpec('invalidFreezeSpec'),

  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty');

  /// Creates a warning code with its stable [id].
  const FreezeHoldWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static FreezeHoldWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in FreezeHoldWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name "$trimmed" is not a supported freeze-hold warning',
    );
  }
}
