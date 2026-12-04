/// Typed errors for the expand-rotate planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for an expand-rotate failure.
enum ExpandRotateErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in expand-rotate presets.
  unknownPreset,

  /// The requested angle is a right angle or beyond, or is not finite.
  ///
  /// The planner returns an empty filter graph with this code surfaced
  /// on the plan rather than clamping to 89°, inventing `transpose`,
  /// a flipped pair, or a 90°-class swapped frame.
  rightAngleUseOrientationOrFlip,
}

/// Deterministic exception thrown by the expand-rotate planner.
final class ExpandRotateException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const ExpandRotateException(this.code, this.message);

  /// Machine-readable reason.
  final ExpandRotateErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'ExpandRotateException(${code.name}): $message';
}
