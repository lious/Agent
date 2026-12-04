/// Typed errors for the freeze-hold planner.
/// Web-safe pure Dart: no dart IO imports.
library;

/// Stable machine-readable reason for a freeze-hold failure.
enum FreezeHoldErrorCode {
  /// A numeric, identifier, enumeration, or text field failed validation.
  invalidField,

  /// JSON was not an object, list, or value of the expected type.
  invalidJson,

  /// A required JSON field was missing or null.
  missingField,

  /// A preset id is not one of the built-in freeze-hold presets.
  unknownPreset,

  /// The source is too short to clone a frame, or no hold room remains
  /// under the output-duration cap.
  ///
  /// The planner returns an empty filter graph with this code surfaced
  /// on the plan rather than inventing a hold.
  insufficientFreezeRoom,

  /// An illegal hold combination, such as a mid-timeline in-point that
  /// single-stream `tpad` cannot express, or an in-point that contradicts
  /// the requested head / tail sides.
  ///
  /// The planner returns an empty filter graph with this code surfaced
  /// on the plan rather than inventing `trim` / `concat` / `loop`.
  invalidFreezeSpec,
}

/// Deterministic exception thrown by the freeze-hold planner.
final class FreezeHoldException implements Exception {
  /// Creates an exception with a stable [code] and human-readable [message].
  const FreezeHoldException(this.code, this.message);

  /// Machine-readable reason.
  final FreezeHoldErrorCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  @override
  String toString() => 'FreezeHoldException(${code.name}): $message';
}
