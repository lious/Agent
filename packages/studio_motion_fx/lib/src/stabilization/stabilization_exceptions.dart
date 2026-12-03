/// Typed errors for the video stabilization planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a stabilization failure.
enum StabilizationErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the four built-in stabilization profiles.
  unknownPreset,

  /// A kind, strategy, or filter wire id is not recognized.
  unknownKind,

  /// The input camera-motion trajectory failed validation.
  invalidTrajectory,

  /// A layout, aspect-ratio, or crop-budget request was invalid.
  invalidLayout,
}

/// Deterministic exception thrown by the video stabilization planner.
final class StabilizationException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const StabilizationException(this.code, this.message);

  /// Machine-readable reason.
  final StabilizationErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'StabilizationException(${code.name}): $message';
}
