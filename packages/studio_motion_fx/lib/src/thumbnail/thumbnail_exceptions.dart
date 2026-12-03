/// Typed errors for the cross-platform thumbnail composer.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a thumbnail-composer failure.
enum ThumbnailComposerErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id or kind is not one of the four built-in platform covers.
  unknownPreset,

  /// A layout request was missing required subjects or copy.
  invalidLayout,
}

/// Deterministic exception thrown by the thumbnail composer.
final class ThumbnailComposerException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const ThumbnailComposerException(this.code, this.message);

  /// Machine-readable reason.
  final ThumbnailComposerErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'ThumbnailComposerException(${code.name}): $message';
}
