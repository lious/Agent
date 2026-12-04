/// Typed errors for the inverse-telecine planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for an inverse-telecine failure.
enum InverseTelecineErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in inverse-telecine presets.
  unknownPreset,

  /// The request is missing a complete 2:3 telecine / field-order
  /// declaration.
  ///
  /// The planner returns an empty filter graph with this code rather
  /// than silently emitting `fieldmatch` with the default
  /// `order=auto`, or substituting `detelecine`.
  insufficientIvtcSpec,

  /// A field-order token was supplied but is not `tff` or `bff`.
  ///
  /// Typical cases are `auto` or an unknown identifier. The planner
  /// returns an empty graph rather than guessing parity.
  invalidIvtcSpec,
}

/// Deterministic exception thrown by the inverse-telecine planner.
final class InverseTelecineException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const InverseTelecineException(this.code, this.message);

  /// Machine-readable reason.
  final InverseTelecineErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'InverseTelecineException(${code.name}): $message';
}
