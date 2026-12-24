/// Exponential backoff retry policy for background task execution.
/// Web-safe: this library does not import the dart IO library.
library;

import 'scheduler_exceptions.dart';

/// Deterministic exponential backoff policy.
final class RetryPolicy {
  const RetryPolicy({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 500),
    this.backoffMultiplier = 2.0,
    this.maxDelay = const Duration(seconds: 30),
  });

  static const defaults = RetryPolicy();

  /// Total execution attempts including the initial run. Must be >= 1.
  final int maxAttempts;
  final Duration initialDelay;
  final double backoffMultiplier;
  final Duration maxDelay;

  void validate() {
    if (maxAttempts < 1) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'maxAttempts must be >= 1',
      );
    }
    if (initialDelay.isNegative || maxDelay.isNegative) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'retry delays must be >= 0',
      );
    }
    if (backoffMultiplier < 1.0 ||
        backoffMultiplier.isNaN ||
        backoffMultiplier.isInfinite) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'backoffMultiplier must be finite and >= 1.0',
      );
    }
  }

  /// Whether another attempt is allowed after [failedAttempts] failures.
  bool canRetry(int failedAttempts) => failedAttempts < maxAttempts;

  /// Backoff delay after the [failedAttempts]-th failure (1-indexed).
  Duration delayForAttempt(int failedAttempts) {
    if (failedAttempts <= 1) {
      return initialDelay > maxDelay ? maxDelay : initialDelay;
    }
    var ms = initialDelay.inMilliseconds.toDouble();
    for (var i = 1; i < failedAttempts; i++) {
      ms *= backoffMultiplier;
      if (ms >= maxDelay.inMilliseconds) {
        return maxDelay;
      }
    }
    final clamped = ms.round().clamp(0, maxDelay.inMilliseconds);
    return Duration(milliseconds: clamped);
  }
}
