/// Typed errors for the deskew-rotate planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a deskew-rotate failure.
enum DeskewRotateErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in deskew-rotate presets.
  unknownPreset,

  /// An illegal deskew combination that a same-size `rotate` graph
  /// cannot express.
  ///
  /// The planner returns an empty filter graph with this code surfaced
  /// on the plan rather than inventing `transpose`, a flipped pair, or
  /// an expanded `ow` / `oh`.
  invalidDeskewSpec,
}

/// Deterministic exception thrown by the deskew-rotate planner.
final class DeskewRotateException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const DeskewRotateException(this.code, this.message);

  /// Machine-readable reason.
  final DeskewRotateErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'DeskewRotateException(${code.name}): $message';
}
