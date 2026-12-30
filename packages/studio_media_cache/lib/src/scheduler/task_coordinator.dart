/// Real execution layer wrapping [BackgroundMediaJobScheduler].
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:async';

import 'background_job.dart';
import 'background_scheduler.dart';
import 'idle_throttle_policy.dart';
import 'invalidation.dart';
import 'retry_policy.dart';
import 'scheduler_exceptions.dart';
import 'task_kind.dart';

/// Cooperative cancellation token handed to every [BackgroundTaskRunner].
final class BackgroundTaskCancellationToken {
  bool _isCanceled = false;
  String? _reason;
  final Completer<void> _completer = Completer<void>();
  final List<void Function()> _listeners = [];

  bool get isCanceled => _isCanceled;
  String? get reason => _reason;
  Future<void> get onCanceled => _completer.future;

  void addListener(void Function() callback) {
    if (_isCanceled) {
      callback();
      return;
    }
    _listeners.add(callback);
  }

  void cancel([String? reason]) {
    if (_isCanceled) {
      return;
    }
    _isCanceled = true;
    _reason = reason;
    if (!_completer.isCompleted) {
      _completer.complete();
    }
    final snapshot = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final listener in snapshot) {
      listener();
    }
  }
}

/// Execution context passed to [BackgroundTaskRunner.run].
final class BackgroundTaskContext {
  BackgroundTaskContext({
    required this.job,
    required this.cancellationToken,
    required void Function(
      double progress, {
      String? stage,
      bool indeterminate,
    })
    progressCallback,
  }) : _onProgress = progressCallback;

  final BackgroundMediaJob job;
  final BackgroundTaskCancellationToken cancellationToken;
  final void Function(double progress, {String? stage, bool indeterminate})
      _onProgress;

  void reportProgress(double progress, {String? stage}) {
    if (cancellationToken.isCanceled) {
      return;
    }
    _onProgress(progress, stage: stage, indeterminate: false);
  }

  void reportIndeterminateProgress({String? stage}) {
    if (cancellationToken.isCanceled) {
      return;
    }
    _onProgress(0.0, stage: stage, indeterminate: true);
  }
}

/// Result returned when a [BackgroundTaskRunner] finishes successfully.
final class BackgroundTaskRunResult {
  const BackgroundTaskRunResult({
    this.outputFingerprint,
    this.metadata = const {},
  });

  final String? outputFingerprint;
  final Map<String, String> metadata;
}

/// Pluggable task execution adapter for one or more [BackgroundTaskKind]s.
abstract interface class BackgroundTaskRunner {
  /// Whether this runner can suspend cooperatively on pause without being
  /// canceled and restarted from scratch on resume.
  bool get supportsCooperativePause;

  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context);
}

/// Thrown by [BackgroundTaskCoordinator.runScheduled] when the scheduled job
/// is canceled (or invalidated by a project switch) before finishing.
final class ScheduledTaskCanceledException implements Exception {
  const ScheduledTaskCanceledException(this.jobId, [this.reason]);

  final String jobId;
  final String? reason;

  @override
  String toString() =>
      'ScheduledTaskCanceledException($jobId${reason == null ? '' : ': $reason'})';
}

final class _ScheduledClosureRunner<T> implements BackgroundTaskRunner {
  _ScheduledClosureRunner({
    required this.execute,
    required this.supportsCooperativePause,
  });

  final Future<T> Function(BackgroundTaskContext context) execute;
  @override
  final bool supportsCooperativePause;

  T? lastValue;
  bool hasValue = false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    hasValue = false;
    final value = await execute(context);
    lastValue = value;
    hasValue = true;
    return BackgroundTaskRunResult(outputFingerprint: context.job.fingerprint);
  }
}

final class _InFlightTask {
  _InFlightTask({
    required this.jobId,
    required this.runner,
    required this.token,
  });

  final String jobId;
  final BackgroundTaskRunner runner;
  final BackgroundTaskCancellationToken token;
}

/// Coordinates [BackgroundMediaJobScheduler] state transitions with actual
/// asynchronous [BackgroundTaskRunner] execution, retries, and cancellation.
final class BackgroundTaskCoordinator {
  BackgroundTaskCoordinator({
    required this.scheduler,
    Map<BackgroundTaskKind, BackgroundTaskRunner> runners = const {},
    this.defaultRunner,
    RetryPolicy? retryPolicy,
    DateTime Function()? clock,
  }) : _runners = Map<BackgroundTaskKind, BackgroundTaskRunner>.of(runners),
       retryPolicy = retryPolicy ?? RetryPolicy.defaults,
       _clock = clock ?? DateTime.now {
    this.retryPolicy.validate();
    _syncWithScheduler();
  }

  final BackgroundMediaJobScheduler scheduler;
  final Map<BackgroundTaskKind, BackgroundTaskRunner> _runners;
  final BackgroundTaskRunner? defaultRunner;
  final RetryPolicy retryPolicy;
  final DateTime Function() _clock;

  final Map<String, _InFlightTask> _inFlight = {};
  final Set<Future<void>> _pendingFutures = {};
  final Map<String, BackgroundTaskRunner> _jobRunners = {};
  final Map<String, Completer<Object?>> _jobCompleters = {};
  final Set<String> _noRetryJobIds = {};
  final List<void Function(BackgroundMediaJob job, BackgroundTaskRunResult result)>
      _completionListeners = [];

  void addCompletionListener(
    void Function(BackgroundMediaJob job, BackgroundTaskRunResult result)
    listener,
  ) {
    _completionListeners.add(listener);
  }

  void removeCompletionListener(
    void Function(BackgroundMediaJob job, BackgroundTaskRunResult result)
    listener,
  ) {
    _completionListeners.remove(listener);
  }

  void registerRunner(BackgroundTaskKind kind, BackgroundTaskRunner runner) {
    _runners[kind] = runner;
    _syncWithScheduler();
  }

  bool hasRunnerFor(BackgroundTaskKind kind) =>
      _runners.containsKey(kind) || defaultRunner != null;

  EnqueueResult enqueue(BackgroundMediaJobRequest request) {
    final result = scheduler.enqueue(request);
    _syncWithScheduler();
    return result;
  }

  /// Enqueue [request] on the unified scheduler and run [execute] only once the
  /// scheduler admits the job to `running` (respecting dependencies, resource
  /// pools, playback throttle, and queued/running user-export blocking).
  Future<T> runScheduled<T>(
    BackgroundMediaJobRequest request,
    Future<T> Function(BackgroundTaskContext context) execute, {
    bool supportsCooperativePause = false,
    bool retryOnFailure = false,
    void Function(String jobId)? onJobEnqueued,
  }) {
    final taggedRequest = BackgroundMediaJobRequest(
      jobId: request.jobId,
      fingerprint: request.fingerprint,
      priority: request.priority,
      estimatedBytes: request.estimatedBytes,
      distanceToPlayheadMs: request.distanceToPlayheadMs,
      createdAt: request.createdAt,
      sourceId: request.sourceId,
      metadata: {
        ...request.metadata,
        kBackgroundJobClosureOwnedMetaKey: 'true',
      },
      kind: request.kind,
      dependsOn: request.dependsOn,
      requiredResources: request.requiredResources,
      writeLocks: request.writeLocks,
      targetClipId: request.targetClipId,
      userConfirmedWriteback: request.userConfirmedWriteback,
      projectId: request.projectId,
      generation: request.generation,
      progressIndeterminate: request.progressIndeterminate,
      userInitiated: request.userInitiated,
    );
    final result = scheduler.enqueue(taggedRequest);
    final jobId = result.job.jobId;
    onJobEnqueued?.call(jobId);
    if (result.deduplicated && _jobCompleters.containsKey(jobId)) {
      return _jobCompleters[jobId]!.future.then((v) => v as T);
    }
    final completer = Completer<Object?>();
    _jobCompleters[jobId] = completer;
    _jobRunners[jobId] = _ScheduledClosureRunner<T>(
      execute: execute,
      supportsCooperativePause: supportsCooperativePause,
    );
    if (!retryOnFailure) {
      _noRetryJobIds.add(jobId);
    }
    _syncWithScheduler();
    return completer.future.then((v) => v as T);
  }

  ThrottleDecision applySignals(SchedulerRuntimeSignals signals) {
    final decision = scheduler.applySignals(signals);
    _syncWithScheduler();
    return decision;
  }

  void updatePolicy(IdleThrottlePolicy policy) {
    scheduler.updatePolicy(policy);
    _syncWithScheduler();
  }

  bool get isManuallyPaused => scheduler.isManuallyPaused;

  void pauseAll() {
    scheduler.pauseScheduler();
    _syncWithScheduler();
  }

  void resumeAll() {
    scheduler.resumeScheduler();
    _syncWithScheduler();
  }

  BackgroundMediaJob retryFailed(String jobId) {
    final current = scheduler.job(jobId);
    if (current != null && current.isClosureOwned) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotRerunnable,
        'Closure-owned job $jobId cannot be retried from coordinator',
      );
    }
    final job = scheduler.retryFailed(jobId);
    _syncWithScheduler();
    return job;
  }

  int clearFinished() => scheduler.clearFinished();

  BackgroundMediaJob cancel(String jobId) {
    final active = _inFlight.remove(jobId);
    active?.token.cancel('CANCELED');
    final result = scheduler.cancel(jobId);
    _syncWithScheduler();
    return result;
  }

  List<BackgroundMediaJob> cancelAll() {
    for (final entry in _inFlight.values.toList()) {
      entry.token.cancel('CANCELED_ALL');
    }
    _inFlight.clear();
    final canceled = scheduler.cancelAll();
    _syncWithScheduler();
    return canceled;
  }

  InvalidationReport invalidateByDomain(ChangeEvent event) {
    final report = scheduler.invalidateByDomain(event);
    for (final id in report.lightweightCancelAndRequeueJobIds) {
      final job = scheduler.job(id);
      if (job != null && job.status.isActive) {
        cancel(id);
      }
    }
    _syncWithScheduler();
    return report;
  }

  EnqueueResult rerunStaleJob(
    String jobId, {
    String? newFingerprint,
    DateTime? now,
  }) {
    final current = scheduler.job(jobId);
    if (current != null && current.isClosureOwned) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotRerunnable,
        'Closure-owned job $jobId cannot be rerun from coordinator',
      );
    }
    final result = scheduler.rerunStaleJob(
      jobId,
      newFingerprint: newFingerprint,
      now: now ?? _clock().toUtc(),
    );
    _syncWithScheduler();
    return result;
  }

  /// Reconcile in-flight runners with the scheduler state after the scheduler
  /// was driven directly (e.g. workbench playback/idle signals calling
  /// [BackgroundMediaJobScheduler.applySignals]): runners whose job is no longer
  /// `running` are canceled so they yield, and newly `running` jobs get launched.
  void reconcileWithScheduler() {
    _syncWithScheduler();
  }

  /// Wait until all currently executing and cascading downstream tasks settle.
  Future<void> waitForIdle() async {
    while (_pendingFutures.isNotEmpty) {
      await Future.wait<void>(List<Future<void>>.of(_pendingFutures));
    }
  }

  BackgroundTaskRunner? _runnerFor(BackgroundMediaJob job) {
    final perJob = _jobRunners[job.jobId];
    if (perJob != null) {
      return perJob;
    }
    if (job.isClosureOwned) {
      return null;
    }
    if (job.kind != null && _runners.containsKey(job.kind)) {
      return _runners[job.kind];
    }
    return defaultRunner;
  }

  void _syncWithScheduler() {
    // 1. Stop in-flight runners that are no longer running in the scheduler.
    for (final jobId in _inFlight.keys.toList()) {
      final current = scheduler.job(jobId);
      final inFlight = _inFlight[jobId]!;
      if (current == null || current.status != BackgroundMediaJobStatus.running) {
        if (current?.status == BackgroundMediaJobStatus.paused &&
            inFlight.runner.supportsCooperativePause) {
          continue;
        }
        _inFlight.remove(jobId);
        inFlight.token.cancel(
          current?.status == BackgroundMediaJobStatus.paused
              ? 'PAUSED_BY_THROTTLE'
              : 'STOPPED',
        );
      }
    }

    // 1b. Clean up scheduled completers for jobs canceled or invalidated while queued/paused.
    for (final jobId in _jobCompleters.keys.toList()) {
      final current = scheduler.job(jobId);
      if (current == null ||
          current.status == BackgroundMediaJobStatus.canceled ||
          !scheduler.isJobCurrent(current)) {
        _jobRunners.remove(jobId);
        _noRetryJobIds.remove(jobId);
        final completer = _jobCompleters.remove(jobId);
        if (completer != null && !completer.isCompleted) {
          completer.completeError(
            ScheduledTaskCanceledException(jobId, 'CANCELED'),
          );
        }
      }
    }

        // 2. Launch runners for newly-running jobs.
    var failedOrphanClosure = false;
    final snap = scheduler.snapshot();
    for (final job in snap.jobs) {
      if (job.status != BackgroundMediaJobStatus.running) {
        continue;
      }
      if (_inFlight.containsKey(job.jobId)) {
        continue;
      }
      final runner = _runnerFor(job);
      if (runner == null) {
        if (job.isClosureOwned &&
            scheduler.job(job.jobId)?.status ==
                BackgroundMediaJobStatus.running) {
          scheduler.fail(job.jobId, '闭包型任务缺少原调用上下文');
          failedOrphanClosure = true;
        }
        continue;
      }
      _launch(job, runner);
    }
    if (failedOrphanClosure) {
      _syncWithScheduler();
    }
  }

  void _launch(BackgroundMediaJob job, BackgroundTaskRunner runner) {
    final token = BackgroundTaskCancellationToken();
    final handle = _InFlightTask(
      jobId: job.jobId,
      runner: runner,
      token: token,
    );
    _inFlight[job.jobId] = handle;

    final context = BackgroundTaskContext(
      job: job,
      cancellationToken: token,
      progressCallback: (progress, {String? stage, bool indeterminate = false}) {
        final current = scheduler.job(job.jobId);
        if (current != null &&
            current.status == BackgroundMediaJobStatus.running &&
            scheduler.isJobCurrent(current) &&
            !token.isCanceled) {
          scheduler.updateProgress(
            job.jobId,
            progress,
            indeterminate: indeterminate,
          );
        }
      },
    );

    late final Future<void> future;
    future = () async {
      try {
        final runResult = await runner.run(context);
        if (token.isCanceled) {
          final after = scheduler.job(job.jobId);
          if (after == null ||
              after.status == BackgroundMediaJobStatus.canceled ||
              !scheduler.isJobCurrent(after)) {
            _jobRunners.remove(job.jobId);
            _noRetryJobIds.remove(job.jobId);
            final completer = _jobCompleters.remove(job.jobId);
            if (completer != null && !completer.isCompleted) {
              completer.completeError(
                ScheduledTaskCanceledException(job.jobId, token.reason),
              );
            }
          }
          return;
        }
        final current = scheduler.job(job.jobId);
        if (current != null &&
            current.status == BackgroundMediaJobStatus.running &&
            scheduler.isJobCurrent(current)) {
          final completed = scheduler.complete(job.jobId);
          for (final listener in List.of(_completionListeners)) {
            listener(completed, runResult);
          }
          _jobRunners.remove(job.jobId);
          _noRetryJobIds.remove(job.jobId);
          final completer = _jobCompleters.remove(job.jobId);
          if (completer != null && !completer.isCompleted) {
            if (runner is _ScheduledClosureRunner && runner.hasValue) {
              completer.complete(runner.lastValue);
            } else {
              completer.complete(null);
            }
          }
        } else if (current == null ||
            current.status == BackgroundMediaJobStatus.canceled ||
            !scheduler.isJobCurrent(current)) {
          _jobRunners.remove(job.jobId);
          _noRetryJobIds.remove(job.jobId);
          final completer = _jobCompleters.remove(job.jobId);
          if (completer != null && !completer.isCompleted) {
            completer.completeError(
              ScheduledTaskCanceledException(job.jobId, 'STALE_OR_CANCELED'),
            );
          }
        }
      } catch (error, stackTrace) {
        if (token.isCanceled) {
          final after = scheduler.job(job.jobId);
          if (after == null ||
              after.status == BackgroundMediaJobStatus.canceled ||
              !scheduler.isJobCurrent(after)) {
            _jobRunners.remove(job.jobId);
            _noRetryJobIds.remove(job.jobId);
            final completer = _jobCompleters.remove(job.jobId);
            if (completer != null && !completer.isCompleted) {
              completer.completeError(
                ScheduledTaskCanceledException(job.jobId, token.reason),
              );
            }
          }
          return;
        }
        final current = scheduler.job(job.jobId);
        if (current == null ||
            current.status != BackgroundMediaJobStatus.running) {
          return;
        }
        final failedAttempts = current.attempt + 1;
        final allowRetry = !_noRetryJobIds.contains(job.jobId);
        if (allowRetry && retryPolicy.canRetry(failedAttempts)) {
          final delay = retryPolicy.delayForAttempt(failedAttempts);
          final now = (scheduler.signals?.now ?? _clock()).toUtc();
          scheduler.scheduleRetry(
            job.jobId,
            nextRetryAt: now.add(delay),
            errorMessage: '$error',
          );
        } else {
          scheduler.fail(job.jobId, '$error');
          _jobRunners.remove(job.jobId);
          _noRetryJobIds.remove(job.jobId);
          final completer = _jobCompleters.remove(job.jobId);
          if (completer != null && !completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
        }
      } finally {
        if (identical(_inFlight[job.jobId], handle)) {
          _inFlight.remove(job.jobId);
        }
        _pendingFutures.remove(future);
        _syncWithScheduler();
      }
    }();
    _pendingFutures.add(future);
  }
}
