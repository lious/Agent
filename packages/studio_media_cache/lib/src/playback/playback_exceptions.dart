/// Structured errors for the playback frame-budget and prefetch engine.
/// Web-safe: this library does not import the dart IO library.
library;

/// Deterministic playback-budget failure with a stable machine code.
final class PlaybackBudgetException implements Exception {
  const PlaybackBudgetException(this.code, [this.message = '']);

  /// Stable machine code such as `INVALID_JSON` or `INVALID_FIELD`.
  final String code;

  /// Optional human-readable detail. Empty when the code is sufficient.
  final String message;

  @override
  String toString() => message.isEmpty
      ? 'PlaybackBudgetException($code)'
      : 'PlaybackBudgetException($code, $message)';
}

/// Common machine codes used by the playback codecs and validators.
abstract final class PlaybackBudgetErrorCode {
  static const invalidJson = 'INVALID_JSON';
  static const invalidField = 'INVALID_FIELD';
  static const missingField = 'MISSING_FIELD';
}
