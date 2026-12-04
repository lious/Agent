/// Typed errors for the keep-size directional blur planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a directional blur failure.
enum DblurErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in dblur presets.
  unknownPreset,

  /// The request is missing a radius, or `radius` is zero.
  ///
  /// The planner returns an empty filter graph with this code rather
  /// than silently emitting a bare `dblur` or a `radius=0` graph
  /// and claiming the picture has been blurred. `radius=0` is
  /// identity on this host and cannot be claimed as an applied blur.
  insufficientDblurSpec,

  /// An angle is outside the closed interval [0, 360], or a radius
  /// is outside the closed interval [0, 8192].
  ///
  /// The planner returns an empty graph rather than clamping the
  /// value or rewriting the illegal option.
  invalidDblurSpec,
}

/// Deterministic exception thrown by the keep-size directional blur planner.
final class DblurException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const DblurException(this.code, this.message);

  /// Machine-readable reason.
  final DblurErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'DblurException(${code.name}): $message';
}
