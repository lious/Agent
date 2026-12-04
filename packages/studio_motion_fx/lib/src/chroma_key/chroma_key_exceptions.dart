/// Typed errors for the chroma-key / despill planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a chroma-key failure.
enum ChromaKeyErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in chroma-key presets.
  unknownPreset,
}

/// Deterministic exception thrown by the chroma-key / despill planner.
final class ChromaKeyException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const ChromaKeyException(this.code, this.message);

  /// Machine-readable reason.
  final ChromaKeyErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'ChromaKeyException(${code.name}): $message';
}
