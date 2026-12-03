/// Normalized cubic-bezier handle for a keyframe segment.
/// Web-safe: this library does not import the dart IO library.
library;

import 'keyframe_exceptions.dart';
import 'keyframe_json.dart';

/// Immutable unit-time handle `(x, y)` on a cubic Bezier segment.
///
/// [x] is always in `[0.0, 1.0]` after construction. [y] may leave
/// `[0.0, 1.0]` so overshoot / undershoot curves can be represented, but
/// both coordinates must be finite (`NaN` / `Infinity` are rejected).
/// Negative zero is folded to `0.0`.
final class KeyframeHandle {
  /// Clamps a finite [x] into `[0.0, 1.0]` and keeps a finite [y].
  ///
  /// This is the default, normalizing constructor: out-of-range but
  /// finite `x` values are clamped rather than rejected.
  factory KeyframeHandle(double x, double y) => KeyframeHandle.clamped(x, y);

  /// Same as the default constructor: finite [x] is clamped to `[0, 1]`.
  factory KeyframeHandle.clamped(double x, double y) {
    final finiteX = canonicalDouble(x, 'x');
    final finiteY = canonicalDouble(y, 'y');
    final clampedX = finiteX < 0.0 ? 0.0 : (finiteX > 1.0 ? 1.0 : finiteX);
    return KeyframeHandle._(clampedX, finiteY);
  }

  /// Rejects a non-finite coordinate or an [x] outside `[0.0, 1.0]`.
  ///
  /// Use this when a caller must be told that a handle was illegal
  /// rather than silently normalized.
  factory KeyframeHandle.strict(double x, double y) {
    final finiteX = canonicalDouble(x, 'x');
    final finiteY = canonicalDouble(y, 'y');
    if (finiteX < 0.0 || finiteX > 1.0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidHandle,
        'Handle x must be in [0.0, 1.0], got $x',
      );
    }
    return KeyframeHandle._(finiteX, finiteY);
  }

  const KeyframeHandle._(this.x, this.y);

  /// Normalized time coordinate, always in `[0.0, 1.0]`.
  final double x;

  /// Value-axis coordinate. May be outside `[0.0, 1.0]`.
  final double y;

  /// Canonical JSON object with keys `x` and `y`.
  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a handle object `{"x": ..., "y": ...}`.
  ///
  /// [x] is clamped into `[0, 1]` when finite but out of range, matching
  /// the default constructor. Non-finite values are rejected.
  factory KeyframeHandle.fromJson(Object? json) {
    final map = requireObject(json, 'handle');
    return KeyframeHandle.clamped(
      requireFinite(requireField(map, 'x'), 'x'),
      requireFinite(requireField(map, 'y'), 'y'),
    );
  }

  /// Parses a handle and rejects an `x` outside `[0, 1]`.
  factory KeyframeHandle.fromJsonStrict(Object? json) {
    final map = requireObject(json, 'handle');
    return KeyframeHandle.strict(
      requireFinite(requireField(map, 'x'), 'x'),
      requireFinite(requireField(map, 'y'), 'y'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeyframeHandle && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'KeyframeHandle(x: $x, y: $y)';
}
