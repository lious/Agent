/// Typed errors for the motion finisher-bake planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a motion finisher-bake failure.
enum MotionFinisherBakeErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A bake preset id is not one of the built-in motion bake presets.
  unknownPreset,

  /// Every candidate segment was skipped (report_only / empty / insufficient).
  ///
  /// The planner returns an empty bake graph with this code rather than
  /// pretending a finisher bake was applied.
  insufficientBakeSpec,

  /// A segment id is unknown / forbidden, or the ordered combination is
  /// illegal for this domain.
  ///
  /// The planner returns an empty graph rather than inventing a substitute
  /// filter or silently dropping the illegal id.
  invalidBakeSpec,
}

/// Deterministic exception thrown by the motion finisher-bake planner.
final class MotionFinisherBakeException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const MotionFinisherBakeException(this.code, this.message);

  /// Machine-readable reason.
  final MotionFinisherBakeErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'MotionFinisherBakeException(${code.name}): $message';
}
