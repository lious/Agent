/// Typed errors for the deinterlace planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a deinterlace failure.
enum DeinterlaceErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in deinterlace presets.
  unknownPreset,

  /// A requested mode is not valid for the selected engine.
  unsupportedMode,
}

/// Deterministic exception thrown by the deinterlace planner.
final class DeinterlaceException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const DeinterlaceException(this.code, this.message);

  /// Machine-readable reason.
  final DeinterlaceErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'DeinterlaceException(${code.name}): $message';
}
