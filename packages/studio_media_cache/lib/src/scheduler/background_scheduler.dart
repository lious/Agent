/// Background idle auto-proxy and pre-render scheduling queue.
/// Web-safe: this library does not import the dart IO library.
library;

import 'canonical_json.dart';
import 'background_job.dart';
import 'idle_throttle_policy.dart';
import 'json_fields.dart';
import 'scheduler_exceptions.dart';

/// Canonical schema token for a persisted scheduler document.
const String kBackgroundSchedulerSchema =
    'studio.backgroundMediaJobScheduler.v1';

/// Immutable view of the scheduler at one instant.
final class BackgroundSchedulerSnapshot {
  BackgroundSchedulerSnapshot({
    required this.policy,
    required this.signals,
    required this.throttle,
    required this.reservedBytes,
    required this.runningReservedBytes,
    required this.availableDiskBudgetBytes,
    required this.remainingRunningBudgetBytes,
    required Map<BackgroundMediaJobStatus, int> counts,
    required List<BackgroundMediaJob> jobs,
    required List<SchedulerThrottleReason> budgetBlockedReasons,
  }) : counts = Map<BackgroundMediaJobStatus, int>.unmodifiable(
         Map<BackgroundMediaJobStatus, int>.from(counts),
       ),
       jobs = List<BackgroundMediaJob>.unmodifiable(
         List<BackgroundMediaJob>.from(jobs),
       ),
       budgetBlockedReasons = List<SchedulerThrottleReason>.unmodifiable(
         List<SchedulerThrottleReason>.from(budgetBlockedReasons),
       );

  final IdleThrottlePolicy policy;
  final SchedulerRuntimeSignals? signals;
  final ThrottleDecision? throttle;

  /// Sum of [BackgroundMediaJob.estimatedBytes] for every active job.
  final int reservedBytes;

  /// Sum of [BackgroundMediaJob.estimatedBytes] for running jobs only.
  final int runningReservedBytes;
  final int? availableDiskBudgetBytes;
  final int? remainingRunningBudgetBytes;
  final Map<BackgroundMediaJobStatus, int> counts;

  /// All known jobs, sorted by [compareBackgroundMediaJobs].
  final List<BackgroundMediaJob> jobs;

  /// Extra scheduler-level reasons (currently disk packing pressure)
  /// that were not produced by [IdleThrottlePolicy.evaluate] alone.
  final List<SchedulerThrottleReason> budgetBlockedReasons;

  int countOf(BackgroundMediaJobStatus status) => counts[status] ?? 0;

  Map<String, Object?> toJson() => {
        'availableDiskBudgetBytes': availableDiskBudgetBytes,
        'budgetBlockedReasons': [
          for (final reason in budgetBlockedReasons) reason.wireName,
        ],
        'counts': {
          for (final status in BackgroundMediaJobStatus.values)
            status.wireName: countOf(status),
        },
        'jobs': [for (final job in jobs) job.toJson()],
        'policy': policy.toJson(),
        'remainingRunningBudgetBytes': remainingRunningBudgetBytes,
        'reservedBytes': reservedBytes,
        'runningReservedBytes': runningReservedBytes,
        'signals': signals?.toJson(),
        'throttle': throttle?.toJson(),
      };
}

/// In-memory background media job scheduler.
///
/// The scheduler never reads a wall clock or the filesystem; every
/// decision is a function of the last applied [SchedulerRuntimeSignals]
/// and the immutable [IdleThrottlePolicy].
final class BackgroundMediaJobScheduler {
  BackgroundMediaJobScheduler({IdleThrottlePolicy? policy})
      : _policy = policy ?? IdleThrottlePolicy.defaults;

  IdleThrottlePolicy _policy;
  final Map<String, BackgroundMediaJob> _jobs = {};
  final Map<String, String> _activeByFingerprint = {};
  var _nextEnqueueSeq = 0;
  var _nextJobNumber = 0;
  SchedulerRuntimeSignals? _signals;
  ThrottleDecision? _lastDecision;
  var _budgetBlocked = false;

  IdleThrottlePolicy get policy => _policy;
  SchedulerRuntimeSignals? get signals => _signals;
  ThrottleDecision? get lastThrottleDecision => _lastDecision;

  BackgroundMediaJob? job(String jobId) => _jobs[jobId];

  /// Active (queued / running / paused) job for [fingerprint], if any.
  BackgroundMediaJob? activeJobForFingerprint(String fingerprint) {
    final id = _activeByFingerprint[fingerprint];
    return id == null ? null : _jobs[id];
  }

  /// Replace the throttle policy and rebalance immediately.
  void updatePolicy(IdleThrottlePolicy policy) {
    _policy = policy;
    _rebalance();
  }

  /// Apply explicit runtime signals and rebalance running work.
  ThrottleDecision applySignals(SchedulerRuntimeSignals signals) {
    _signals = signals;
    _rebalance();
    return _lastDecision!;
  }

  /// Enqueue a new job, or merge it into the active job that already
  /// carries the same [BackgroundMediaJobRequest.fingerprint].
  EnqueueResult enqueue(BackgroundMediaJobRequest request) {
    final existingId = _activeByFingerprint[request.fingerprint];
    if (existingId != null) {
      final existing = _jobs[existingId]!;
      final promoted = request.priority.isHigherThan(existing.priority);
      final merged = _merge(existing, request);
      _jobs[existingId] = merged;
      _rebalance();
      return EnqueueResult(
        job: _jobs[existingId]!,
        deduplicated: true,
        priorityPromoted: promoted,
      );
    }

    final jobId = request.jobId ?? 'bmj-${_nextJobNumber + 1}';
    if (_jobs.containsKey(jobId)) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobIdConflict,
        'Job id $jobId already exists',
      );
    }
    final createdAt = request.createdAt ?? _signals?.now;
    if (createdAt == null) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.missingCreatedAt,
        'createdAt is required when no runtime signals have been applied',
      );
    }
    if (request.jobId == null) {
      _nextJobNumber += 1;
    } else {
      final parsed = _parseGeneratedJobNumber(request.jobId!);
      if (parsed != null && parsed > _nextJobNumber) {
        _nextJobNumber = parsed;
      }
    }

    final origins = <String>[
      if (request.sourceId != null) request.sourceId!,
    ];
    final job = BackgroundMediaJob(
      jobId: jobId,
      fingerprint: request.fingerprint,
      priority: request.priority,
      estimatedBytes: request.estimatedBytes,
      distanceToPlayheadMs: request.distanceToPlayheadMs,
      createdAt: createdAt.toUtc(),
      enqueuedSeq: _nextEnqueueSeq + 1,
      status: BackgroundMediaJobStatus.queued,
      progress: 0.0,
      mergeOrigins: origins,
      metadata: request.metadata,
    );
    _nextEnqueueSeq += 1;
    _jobs[jobId] = job;
    _activeByFingerprint[request.fingerprint] = jobId;
    _rebalance();
    return EnqueueResult(
      job: _jobs[jobId]!,
      deduplicated: false,
      priorityPromoted: false,
    );
  }

  /// Update progress for a running job. Values outside `[0, 1]` are
  /// clamped; non-finite values throw.
  BackgroundMediaJob updateProgress(String jobId, double progress) {
    final current = _require(jobId);
    if (current.status != BackgroundMediaJobStatus.running) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotRunning,
        'progress can only be updated on a running job',
      );
    }
    final updated = current.copyWith(progress: clampProgress(progress));
    _jobs[jobId] = updated;
    return updated;
  }

  /// Mark a running job as completed and release its reserved budget.
  BackgroundMediaJob complete(String jobId) {
    final current = _requireRunning(jobId);
    final updated = current.copyWith(
      status: BackgroundMediaJobStatus.completed,
      progress: 1.0,
      pauseReasons: const [],
      clearError: true,
    );
    _jobs[jobId] = updated;
    _activeByFingerprint.remove(current.fingerprint);
    _rebalance();
    return _jobs[jobId]!;
  }

  /// Mark a running job as failed and release its reserved budget.
  BackgroundMediaJob fail(String jobId, String errorMessage) {
    final current = _requireRunning(jobId);
    final updated = current.copyWith(
      status: BackgroundMediaJobStatus.failed,
      errorMessage: errorMessage,
      pauseReasons: const [],
    );
    _jobs[jobId] = updated;
    _activeByFingerprint.remove(current.fingerprint);
    _rebalance();
    return _jobs[jobId]!;
  }

  /// Cancel one job by id. Already-canceled jobs are returned as-is.
  BackgroundMediaJob cancel(String jobId) {
    final current = _require(jobId);
    if (current.status == BackgroundMediaJobStatus.canceled) {
      return current;
    }
    if (current.status == BackgroundMediaJobStatus.completed ||
        current.status == BackgroundMediaJobStatus.failed) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobAlreadyTerminal,
        'Job $jobId is already ${current.status.wireName}',
      );
    }
    _jobs[jobId] = current.copyWith(
      status: BackgroundMediaJobStatus.canceled,
      pauseReasons: const [],
    );
    _activeByFingerprint.remove(current.fingerprint);
    _rebalance();
    return _jobs[jobId]!;
  }

  /// Cancel the active job with [fingerprint], if any. Returns the
  /// canceled job or `null` when no active job matches.
  BackgroundMediaJob? cancelByFingerprint(String fingerprint) {
    final id = _activeByFingerprint[fingerprint];
    if (id == null) {
      return null;
    }
    return cancel(id);
  }

  /// Cancel every non-terminal job. Returns the canceled jobs in
  /// scheduling order at the moment of cancellation.
  List<BackgroundMediaJob> cancelAll() {
    final active = _jobs.values
        .where((job) => job.status.isActive)
        .toList()
      ..sort(compareBackgroundMediaJobs);
    final canceled = <BackgroundMediaJob>[];
    for (final job in active) {
      canceled.add(cancel(job.jobId));
    }
    return List<BackgroundMediaJob>.unmodifiable(canceled);
  }

  /// Immutable queue snapshot, including throttle state and counts.
  BackgroundSchedulerSnapshot snapshot() {
    final jobs = _jobs.values.toList()..sort(compareBackgroundMediaJobs);
    final counts = <BackgroundMediaJobStatus, int>{
      for (final status in BackgroundMediaJobStatus.values) status: 0,
    };
    var reserved = 0;
    var runningReserved = 0;
    for (final job in jobs) {
      counts[job.status] = (counts[job.status] ?? 0) + 1;
      if (job.status.isActive) {
        reserved += job.estimatedBytes;
      }
      if (job.status == BackgroundMediaJobStatus.running) {
        runningReserved += job.estimatedBytes;
      }
    }
    final available = _signals?.availableDiskBudgetBytes;
    final remaining = available == null ? null : available - runningReserved;
    return BackgroundSchedulerSnapshot(
      policy: _policy,
      signals: _signals,
      throttle: _lastDecision,
      reservedBytes: reserved,
      runningReservedBytes: runningReserved,
      availableDiskBudgetBytes: available,
      remainingRunningBudgetBytes: remaining,
      counts: counts,
      jobs: jobs,
      budgetBlockedReasons: _budgetBlocked
          ? const [SchedulerThrottleReason.insufficientDiskBudget]
          : const [],
    );
  }

  /// Canonical JSON document of the complete scheduler state.
  String toCanonicalJson() => canonicalJson(toJson());

  Map<String, Object?> toJson() => {
        'jobs': [
          for (final job
              in (_jobs.values.toList()..sort(compareBackgroundMediaJobs)))
            job.toJson(),
        ],
        'nextEnqueueSeq': _nextEnqueueSeq,
        'nextJobNumber': _nextJobNumber,
        'policy': _policy.toJson(),
        'schema': kBackgroundSchedulerSchema,
        'signals': _signals?.toJson(),
      };

  /// Restore a scheduler from a canonical (or any equivalent) JSON object.
  factory BackgroundMediaJobScheduler.fromJson(Object? json) {
    final map = asJsonObject(json, 'BackgroundMediaJobScheduler');
    final schema = optionalString(map, 'schema');
    if (schema != null && schema != kBackgroundSchedulerSchema) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'Unsupported scheduler schema: $schema',
      );
    }
    final scheduler = BackgroundMediaJobScheduler(
      policy: IdleThrottlePolicy.fromJson(map['policy']),
    );
    scheduler._nextEnqueueSeq = requireInt(map, 'nextEnqueueSeq');
    scheduler._nextJobNumber = requireInt(map, 'nextJobNumber');
    final signalsRaw = map['signals'];
    if (signalsRaw != null) {
      scheduler._signals = SchedulerRuntimeSignals.fromJson(signalsRaw);
    }
    for (final item in requireList(map, 'jobs')) {
      final job = BackgroundMediaJob.fromJson(item);
      if (scheduler._jobs.containsKey(job.jobId)) {
        throw BackgroundSchedulerException(
          BackgroundSchedulerErrorCode.jobIdConflict,
          'Duplicate job id ${job.jobId} in snapshot',
        );
      }
      scheduler._jobs[job.jobId] = job;
      if (job.status.isActive) {
        final existing = scheduler._activeByFingerprint[job.fingerprint];
        if (existing != null) {
          throw BackgroundSchedulerException(
            BackgroundSchedulerErrorCode.invalidField,
            'Duplicate active fingerprint ${job.fingerprint}',
          );
        }
        scheduler._activeByFingerprint[job.fingerprint] = job.jobId;
      }
    }
    scheduler._rebalance();
    return scheduler;
  }

  /// Parse a JSON document and restore scheduler state.
  factory BackgroundMediaJobScheduler.fromCanonicalJson(String source) {
    late final Object? decoded;
    try {
      decoded = decodeJsonValue(source);
    } on FormatException catch (error) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidJson,
        error.message,
      );
    }
    return BackgroundMediaJobScheduler.fromJson(decoded);
  }

  BackgroundMediaJob _require(String jobId) {
    final job = _jobs[jobId];
    if (job == null) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotFound,
        'Unknown job $jobId',
      );
    }
    return job;
  }

  BackgroundMediaJob _requireRunning(String jobId) {
    final job = _require(jobId);
    if (job.status != BackgroundMediaJobStatus.running) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotRunning,
        'Job $jobId is ${job.status.wireName}, expected running',
      );
    }
    return job;
  }

  BackgroundMediaJob _merge(
    BackgroundMediaJob existing,
    BackgroundMediaJobRequest request,
  ) {
    final priority = request.priority.isHigherThan(existing.priority)
        ? request.priority
        : existing.priority;
    var distance = existing.distanceToPlayheadMs;
    if (request.distanceToPlayheadMs != null) {
      if (distance == null || request.distanceToPlayheadMs! < distance) {
        distance = request.distanceToPlayheadMs;
      }
    }
    final estimated = request.estimatedBytes > existing.estimatedBytes
        ? request.estimatedBytes
        : existing.estimatedBytes;
    final metadata = unmodifiableSortedStringMap({
      ...existing.metadata,
      ...request.metadata,
    });
    final origins = [...existing.mergeOrigins];
    if (request.sourceId != null && !origins.contains(request.sourceId)) {
      origins.add(request.sourceId!);
    }
    return existing.copyWith(
      priority: priority,
      estimatedBytes: estimated,
      distanceToPlayheadMs: distance,
      clearDistance: existing.distanceToPlayheadMs != null && distance == null
          ? true
          : false,
      metadata: metadata,
      mergeOrigins: origins,
    );
  }

  void _rebalance() {
    _budgetBlocked = false;
    final signals = _signals;
    if (signals == null) {
      _lastDecision = null;
      return;
    }
    final decision = _policy.evaluate(signals);
    _lastDecision = decision;

    final active = _jobs.values.where((job) => job.status.isActive).toList()
      ..sort(compareBackgroundMediaJobs);

    final selected = <String>{};
    var runningReserved = 0;
    if (decision.allowedConcurrency > 0) {
      for (final job in active) {
        if (selected.length >= decision.allowedConcurrency) {
          break;
        }
        final remaining =
            signals.availableDiskBudgetBytes - runningReserved;
        if (job.estimatedBytes > remaining) {
          _budgetBlocked = true;
          continue;
        }
        selected.add(job.jobId);
        runningReserved += job.estimatedBytes;
      }
    }

    for (final job in active) {
      if (selected.contains(job.jobId)) {
        if (job.status != BackgroundMediaJobStatus.running ||
            job.pauseReasons.isNotEmpty) {
          _jobs[job.jobId] = job.copyWith(
            status: BackgroundMediaJobStatus.running,
            pauseReasons: const [],
            clearError: true,
          );
        }
      } else if (decision.reasons.isNotEmpty) {
        if (job.status != BackgroundMediaJobStatus.paused ||
            !_sameReasons(job.pauseReasons, decision.reasons)) {
          _jobs[job.jobId] = job.copyWith(
            status: BackgroundMediaJobStatus.paused,
            pauseReasons: decision.reasons,
          );
        }
      } else if (job.status != BackgroundMediaJobStatus.queued ||
          job.pauseReasons.isNotEmpty) {
        _jobs[job.jobId] = job.copyWith(
          status: BackgroundMediaJobStatus.queued,
          pauseReasons: const [],
        );
      }
    }
  }

  bool _sameReasons(
    List<SchedulerThrottleReason> left,
    List<SchedulerThrottleReason> right,
  ) {
    if (left.length != right.length) {
      return false;
    }
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) {
        return false;
      }
    }
    return true;
  }

  int? _parseGeneratedJobNumber(String jobId) {
    const prefix = 'bmj-';
    if (!jobId.startsWith(prefix)) {
      return null;
    }
    return int.tryParse(jobId.substring(prefix.length));
  }
}

