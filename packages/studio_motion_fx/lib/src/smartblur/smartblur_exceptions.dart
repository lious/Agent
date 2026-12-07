/// Typed errors for the keep-edge soft blur planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a keep-edge soft blur failure.
enum SmartblurErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in smartblur presets.
  unknownPreset,

  /// The request is missing a strength declaration, or `ls` is zero.
  ///
  /// The planner returns an empty filter graph with this code rather
  /// than silently emitting a bare `smartblur` or a `ls=0` graph
  /// and claiming the picture has been softened. `ls=0` is
  /// identity on this host and cannot be claimed as an applied blur.
  insufficientSmartblurSpec,

  /// A luma / chroma radius or strength is outside its closed
  /// interval, or a threshold is outside its closed interval.
  ///
  /// The planner returns an empty graph rather than clamping the
  /// value or rewriting the illegal option.
  invalidSmartblurSpec,
}

/// Deterministic exception thrown by the keep-edge soft blur planner.
final class SmartblurException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const SmartblurException(this.code, this.message);

  /// Machine-readable reason.
  final SmartblurErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'SmartblurException(${code.name}): $message';
}
