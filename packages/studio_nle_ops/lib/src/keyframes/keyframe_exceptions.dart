/// Typed errors for the keyframe curve engine.
/// Web-safe: this library does not import the dart IO library.
library;

/// Stable machine-readable reason for a keyframe curve failure.
enum KeyframeErrorCode {
  /// A handle coordinate was non-finite or [KeyframeHandle.strict] saw
  /// an `x` outside `[0, 1]`.
  invalidHandle,

  /// A numeric, identifier, or enumeration field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// Two keyframes in the same track share an id.
  duplicateId,

  /// Two keyframes in the same track share a `timeUs`.
  duplicateTime,

  /// An edit or range scale would place two keyframes on the same
  /// microsecond, or move a keyframe to a negative time.
  timeConflict,

  /// A requested keyframe id or index does not exist on the track.
  keyframeNotFound,

  /// A time range was inverted or otherwise illegal.
  invalidTimeRange,

  /// A scale factor was non-finite, not strictly positive, or otherwise
  /// unusable.
  invalidScale,

  /// A required identifier (keyframe id or property id) was empty.
  emptyIdentifier,
}

/// Deterministic exception thrown by the keyframe curve engine.
final class KeyframeCurveException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const KeyframeCurveException(this.code, this.message);

  /// Machine-readable reason.
  final KeyframeErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'KeyframeCurveException(${code.name}): $message';
}
