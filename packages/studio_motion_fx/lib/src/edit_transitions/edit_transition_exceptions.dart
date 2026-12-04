/// Typed errors for the editorial xfade transition planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for an edit-transition failure.
enum EditTransitionErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in edit-transition presets.
  unknownPreset,

  /// Clip handles are too short to host even the minimum transition.
  insufficientHandle,
}

/// Deterministic exception thrown by the editorial xfade transition planner.
final class EditTransitionException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const EditTransitionException(this.code, this.message);

  /// Machine-readable reason.
  final EditTransitionErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'EditTransitionException(${code.name}): $message';
}
