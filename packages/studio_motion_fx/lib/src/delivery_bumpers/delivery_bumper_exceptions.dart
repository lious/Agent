/// Typed errors for the delivery-bumper planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a delivery-bumper failure.
enum DeliveryBumperErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in delivery-bumper presets.
  unknownPreset,
}

/// Deterministic exception thrown by the delivery-bumper planner.
final class DeliveryBumperException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const DeliveryBumperException(this.code, this.message);

  /// Machine-readable reason.
  final DeliveryBumperErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'DeliveryBumperException(${code.name}): $message';
}
