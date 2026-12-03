/// Typed errors for the data-driven motion-graphics engine.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a data-graphics failure.
enum DataGraphicErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A time range, fade envelope, or countdown duration was invalid.
  invalidDuration,

  /// A kind-specific payload failed validation or did not match [kind].
  invalidPayload,

  /// A widget kind or wire id is not one of the four built-in kinds.
  unknownKind,

  /// A preset id is not one of the four built-in widget presets.
  unknownPreset,

  /// A layout, canvas size, or safe-area request was invalid.
  invalidLayout,
}

/// Deterministic exception thrown by the data-driven graphics engine.
final class DataGraphicException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const DataGraphicException(this.code, this.message);

  /// Machine-readable reason.
  final DataGraphicErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'DataGraphicException(${code.name}): $message';
}
