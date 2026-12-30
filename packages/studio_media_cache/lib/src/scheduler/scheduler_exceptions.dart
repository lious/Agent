/// Structured errors for the background media job scheduler.
/// Web-safe: this library does not import the dart IO library.
library;

/// Deterministic scheduler failure with a stable machine code.
final class BackgroundSchedulerException implements Exception {
  const BackgroundSchedulerException(this.code, [this.message = '']);

  /// Stable machine code such as `JOB_NOT_FOUND` or `INVALID_JSON`.
  final String code;

  /// Optional human-readable detail. Empty when the code is sufficient.
  final String message;

  @override
  String toString() => message.isEmpty
      ? 'BackgroundSchedulerException($code)'
      : 'BackgroundSchedulerException($code, $message)';
}

/// Common machine codes used by the scheduler and its JSON codecs.
abstract final class BackgroundSchedulerErrorCode {
  static const invalidJson = 'INVALID_JSON';
  static const invalidField = 'INVALID_FIELD';
  static const missingField = 'MISSING_FIELD';
  static const jobNotFound = 'JOB_NOT_FOUND';
  static const jobNotRunning = 'JOB_NOT_RUNNING';
  static const jobAlreadyTerminal = 'JOB_ALREADY_TERMINAL';
  static const jobIdConflict = 'JOB_ID_CONFLICT';
  static const missingCreatedAt = 'MISSING_CREATED_AT';
  static const taskDependencyCycle = 'TASK_DEPENDENCY_CYCLE';
  static const dependencyNotFound = 'DEPENDENCY_NOT_FOUND';
  static const jobNotStale = 'JOB_NOT_STALE';
  static const jobNotFailed = 'JOB_NOT_FAILED';
  static const jobNotRerunnable = 'JOB_NOT_RERUNNABLE';
  static const jobBlockedByDependency = 'JOB_BLOCKED_BY_DEPENDENCY';
}
