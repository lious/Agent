/// Typed errors for the 3D camera path, shutter, and transition-shader engine.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a camera / transition-shader failure.
enum CameraFxErrorCode {
  /// A numeric, identifier, or enumeration field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A keyframe failed a documented guard-rail (time, FOV, focus, aperture,
  /// or Euler range).
  invalidKeyframe,

  /// A camera path was empty, not strictly time-monotonic, or had
  /// invalid clip / aspect parameters.
  invalidPath,

  /// A transition shader id or kind is not one of the six built-in presets.
  unknownPreset,
}

/// Deterministic exception thrown by the camera path and transition
/// shader engine.
final class CameraFxException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const CameraFxException(this.code, this.message);

  /// Machine-readable reason.
  final CameraFxErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'CameraFxException(${code.name}): $message';
}
