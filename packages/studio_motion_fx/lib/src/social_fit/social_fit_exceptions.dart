/// Typed errors for the social-frame fit render planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a social-fit failure.
enum SocialFitErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in social-fit presets.
  unknownPreset,

  /// Output width/height does not match the selected admitted aspect.
  aspectMismatch,

  /// A caller-supplied reframe window shrank below a usable crop.
  invalidReframeWindow,
}

/// Deterministic exception thrown by the social-frame fit planner.
final class SocialFitException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const SocialFitException(this.code, this.message);

  /// Machine-readable reason.
  final SocialFitErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'SocialFitException(${code.name}): $message';
}
