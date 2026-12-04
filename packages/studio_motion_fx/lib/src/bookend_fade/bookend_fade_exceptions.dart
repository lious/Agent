/// Typed errors for the bookend fade planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a bookend fade failure.
enum BookendFadeErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in bookend fade presets.
  unknownPreset,

  /// Fade-in plus fade-out exceeds the program duration after clamping.
  ///
  /// The planner returns an empty filter graph with this code surfaced on
  /// the plan rather than inventing overlapping fades.
  insufficientBookendRoom,
}

/// Deterministic exception thrown by the bookend fade planner.
final class BookendFadeException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const BookendFadeException(this.code, this.message);

  /// Machine-readable reason.
  final BookendFadeErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'BookendFadeException(${code.name}): $message';
}
