/// Typed errors for the keystone-perspective planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a keystone-perspective failure.
enum KeystonePerspectiveErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in keystone-perspective presets.
  unknownPreset,

  /// The request is missing a complete, legal four-corner specification.
  ///
  /// The planner returns an empty filter graph with this code rather
  /// than silently emitting a default identity `perspective`.
  insufficientKeystoneSpec,

  /// The four corners are complete but not a legal source quad.
  ///
  /// Typical cases are a crossed (bow-tie) quad, a zero-length edge,
  /// or a non-positive source area. The planner returns an empty
  /// graph rather than sending the degenerate numbers to FFmpeg.
  invalidKeystoneSpec,
}

/// Deterministic exception thrown by the keystone-perspective planner.
final class KeystonePerspectiveException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const KeystonePerspectiveException(this.code, this.message);

  /// Machine-readable reason.
  final KeystonePerspectiveErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'KeystonePerspectiveException(${code.name}): $message';
}
