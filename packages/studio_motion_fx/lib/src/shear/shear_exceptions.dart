/// Typed errors for the keep-size shear planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a shear failure.
enum ShearErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in shear presets.
  unknownPreset,

  /// The request is missing a complete shear declaration, or both
  /// `shx` and `shy` are zero.
  ///
  /// The planner returns an empty filter graph with this code rather
  /// than silently emitting a bare `shear` or a zero-factor graph
  /// and claiming the picture has been sheared. A zero-factor
  /// `shear` is not identity on this host.
  insufficientShearSpec,

  /// A shear factor is outside the closed interval [-2, 2], or
  /// `interp` / `fillcolor` is not a legal FFmpeg value.
  ///
  /// The planner returns an empty graph rather than clamping the
  /// factor or rewriting the illegal option.
  invalidShearSpec,
}

/// Deterministic exception thrown by the keep-size shear planner.
final class ShearException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const ShearException(this.code, this.message);

  /// Machine-readable reason.
  final ShearErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'ShearException(${code.name}): $message';
}
