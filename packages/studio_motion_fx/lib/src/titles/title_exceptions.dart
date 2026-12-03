/// Typed errors for the kinetic title and 3D subtitle engine.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a kinetic-title failure.
enum KineticTitleErrorCode {
  /// A numeric, identifier, or enumeration field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A phase duration was negative, or the total duration was not
  /// strictly positive.
  invalidDuration,

  /// A stagger step was negative or a unit-active duration was not
  /// strictly positive.
  invalidStagger,

  /// A transform component was non-finite or failed a strict guard-rail.
  invalidTransform,

  /// A template id or kind is not one of the six built-in presets.
  unknownTemplate,
}

/// Deterministic exception thrown by the kinetic title engine.
final class KineticTitleException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const KineticTitleException(this.code, this.message);

  /// Machine-readable reason.
  final KineticTitleErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'KineticTitleException(${code.name}): $message';
}
