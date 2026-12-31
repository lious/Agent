/// Background idle auto-proxy and pre-render scheduling queue.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:async';
import 'dart:collection';

import 'background_job.dart';
import 'canonical_json.dart';
import 'idle_throttle_policy.dart';
import 'invalidation.dart';
import 'json_fields.dart';
import 'resource_pool.dart';
import 'scheduler_exceptions.dart';
import 'task_kind.dart';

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

  /// Primary active throttle reason, or [SchedulerThrottleReason.none] when ready.
  SchedulerThrottleReason get primaryThrottleReason {
    final decisionReason = throttle?.primaryReason;
    if (decisionReason != null &&
        decisionReason != SchedulerThrottleReason.none) {
      return decisionReason;
    }
    if (budgetBlockedReasons.isNotEmpty) {
      return budgetBlockedReasons.first;
    }
    return SchedulerThrottleReason.none;
  }

  /// Concise one-line Chinese HUD summary for the active throttle reason,
  /// or `null` when the scheduler is not throttled.
  String? get hudThrottleSummaryZh => switch (primaryThrottleReason) {
        SchedulerThrottleReason.none => null,
        SchedulerThrottleReason.playbackActive => '播放中已暂停后台任务',
        SchedulerThrottleReason.waitingIdleWindow => '等待空闲后恢复后台任务',
        SchedulerThrottleReason.lowBattery => '电量较低已暂停后台任务',
        SchedulerThrottleReason.thermalThrottled => '设备过热已暂停后台任务',
        SchedulerThrottleReason.thermalFairReduced => '设备较热已降低后台并发',
        SchedulerThrottleReason.insufficientDiskBudget => '磁盘空间不足已暂停后台任务',
      };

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

/// In-memory background media job scheduler with DAG dependencies,
/// resource mutual exclusion, per-clip write locks, retry backoff,
/// and change-domain invalidation.
///
/// The scheduler never reads a wall clock or the filesystem directly;
/// time comes from [SchedulerRuntimeSignals.now] or an explicitly
/// injected [clock] callback.
final class BackgroundMediaJobScheduler {
  BackgroundMediaJobScheduler({
    IdleThrottlePolicy? policy,
    ResourcePoolConfig? resourcePoolConfig,
    InvalidationPolicy? invalidationPolicy,
    this.clock,
  }) : _policy = policy ?? IdleThrottlePolicy.defaults,
       _resourcePool = ResourcePool(config: resourcePoolConfig),
       _invalidationPolicy = invalidationPolicy ?? InvalidationPolicy.defaults;

  IdleThrottlePolicy _policy;
  final ResourcePool _resourcePool;
  final InvalidationPolicy _invalidationPolicy;
  final DateTime Function()? clock;

  late final Map<String, BackgroundMediaJob> _jobs = _ObservableJobMap(
    onChanged: _notifyChangeListeners,
  );
  final List<void Function()> _changeListeners = [];
  bool _changeNotificationScheduled = false;

  /// Registers a read-only listener notified (coalesced into a microtask)
  /// whenever scheduler jobs or pause/throttle state change.
  void addChangeListener(void Function() listener) {
    if (!_changeListeners.contains(listener)) {
      _changeListeners.add(listener);
    }
  }

  /// Removes a previously registered change listener.
  void removeChangeListener(void Function() listener) {
    _changeListeners.remove(listener);
  }

  void _notifyChangeListeners() {
    if (_changeListeners.isEmpty || _changeNotificationScheduled) return;
    _changeNotificationScheduled = true;
    scheduleMicrotask(() {
      _changeNotificationScheduled = false;
      final snapshot = List<void Function()>.of(_changeListeners);
      for (final listener in snapshot) {
        try {
          listener();
        } catch (_) {
          // Listener exceptions must never interrupt scheduling.
        }
      }
    });
  }
  final Map<String, String> _activeByFingerprint = {};
  var _nextEnqueueSeq = 0;
  var _nextJobNumber = 0;
  SchedulerRuntimeSignals? _signals;
  ThrottleDecision? _lastDecision;
  var _budgetBlocked = false;
  var _manuallyPaused = false;
  var _externalUserExportActive = false;
  String? _currentProjectId;
  int _currentGeneration = 0;

  bool get isManuallyPaused => _manuallyPaused;
  bool get isUserExportActive => _externalUserExportActive;
  String? get currentProjectId => _currentProjectId;
  int get currentGeneration => _currentGeneration;

  void setUserExportActive(bool active) {
    if (_externalUserExportActive == active) {
      return;
    }
    _externalUserExportActive = active;
    _rebalance();
    _notifyChangeListeners();
  }

  List<BackgroundMediaJob> advanceProjectGeneration({
    String? projectId,
    bool cancelPrevious = true,
  }) {
    _currentGeneration += 1;
    _currentProjectId = projectId;
    if (!cancelPrevious) {
      return const [];
    }
    return cancelAll();
  }

  bool isJobCurrent(BackgroundMediaJob job) {
    if (_currentProjectId != null &&
        job.projectId != null &&
        job.projectId != _currentProjectId) {
      return false;
    }
    if (job.generation != null && job.generation != _currentGeneration) {
      return false;
    }
    return true;
  }

  List<String> rewireDependents(
    String oldUpstreamJobId,
    String newUpstreamJobId,
  ) {
    if (oldUpstreamJobId == newUpstreamJobId) return const [];
    _require(newUpstreamJobId);
    final rewired = <String>[];
    for (final entry in _jobs.entries.toList()) {
      final job = entry.value;
      if (!job.dependsOn.contains(oldUpstreamJobId)) continue;
      final nextDeps = <String>[
        for (final dep in job.dependsOn)
          if (dep == oldUpstreamJobId) newUpstreamJobId else dep,
      ];
      final dedupedDeps = <String>[];
      for (final d in nextDeps) {
        if (!dedupedDeps.contains(d)) dedupedDeps.add(d);
      }
      var nextJob = job.copyWith(dependsOn: dedupedDeps);
      if (job.status == BackgroundMediaJobStatus.blockedByDependency) {
        nextJob = nextJob.copyWith(
          status: BackgroundMediaJobStatus.queued,
          clearWaitReason: true,
          clearError: true,
          pauseReasons: const [],
        );
        _activeByFingerprint.putIfAbsent(nextJob.fingerprint, () => nextJob.jobId);
      }
      _jobs[job.jobId] = nextJob;
      rewired.add(job.jobId);
    }
    if (rewired.isNotEmpty) {
      _rebalance();
    }
    return List<String>.unmodifiable(rewired);
  }

  IdleThrottlePolicy get policy => _policy;
  ResourcePool get resourcePool => _resourcePool;
  InvalidationPolicy get invalidationPolicy => _invalidationPolicy;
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
    _notifyChangeListeners();
    return _lastDecision!;
  }

  /// Add a dependency edge (`jobId` waits for `upstreamJobId`).
  /// Rejects missing jobs or any cycle with [BackgroundSchedulerErrorCode.taskDependencyCycle].
  BackgroundMediaJob addDependency(String jobId, String upstreamJobId) {
    final job = _require(jobId);
    if (jobId == upstreamJobId) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.taskDependencyCycle,
        'Job $jobId cannot depend on itself',
      );
    }
    if (!_jobs.containsKey(upstreamJobId)) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.dependencyNotFound,
        'Unknown upstream job $upstreamJobId',
      );
    }
    if (job.dependsOn.contains(upstreamJobId)) {
      return job;
    }
    if (_wouldCreateCycle(jobId, upstreamJobId)) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.taskDependencyCycle,
        'Adding dependency $jobId -> $upstreamJobId creates a cycle',
      );
    }
    final updated = job.copyWith(
      dependsOn: [...job.dependsOn, upstreamJobId],
    );
    _jobs[jobId] = updated;
    _rebalance();
    return _jobs[jobId]!;
  }

  /// Enqueue a new job, or merge it into the active job that already
  /// carries the same [BackgroundMediaJobRequest.fingerprint].
  EnqueueResult enqueue(BackgroundMediaJobRequest request) {
    final existingId = _activeByFingerprint[request.fingerprint];
    if (existingId != null) {
      final existing = _jobs[existingId]!;
      _validateDependencies(existingId, request.dependsOn);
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
    _validateDependencies(jobId, request.dependsOn);

    final createdAt = request.createdAt ?? _signals?.now ?? clock?.call();
    if (createdAt == null) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.missingCreatedAt,
        'createdAt is required when no runtime signals or clock have been provided',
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
    final effectivePriority =
        (request.userInitiated && request.kind != null)
            ? (request.kind!.userInitiatedPriority.isHigherThan(request.priority)
                ? request.kind!.userInitiatedPriority
                : request.priority)
            : request.priority;
    final effectiveWriteLocks = <String>{
      ...request.writeLocks,
      if (request.kind == BackgroundTaskKind.projectArchive) 'archive:write',
    };
    final job = BackgroundMediaJob(
      jobId: jobId,
      fingerprint: request.fingerprint,
      priority: effectivePriority,
      estimatedBytes: request.estimatedBytes,
      distanceToPlayheadMs: request.distanceToPlayheadMs,
      createdAt: createdAt.toUtc(),
      enqueuedSeq: _nextEnqueueSeq + 1,
      status: BackgroundMediaJobStatus.queued,
      progress: 0.0,
      mergeOrigins: origins,
      metadata: request.metadata,
      kind: request.kind,
      dependsOn: request.dependsOn,
      requiredResources: request.requiredResources,
      writeLocks: effectiveWriteLocks,
      targetClipId: request.targetClipId,
      userConfirmedWriteback: request.userConfirmedWriteback,
      projectId: request.projectId ?? _currentProjectId,
      generation: request.generation ?? _currentGeneration,
      progressIndeterminate: request.progressIndeterminate,
      userInitiated: request.userInitiated,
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
  BackgroundMediaJob updateProgress(
    String jobId,
    double progress, {
    bool? indeterminate,
  }) {
    final current = _require(jobId);
    if (current.status != BackgroundMediaJobStatus.running) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotRunning,
        'progress can only be updated on a running job',
      );
    }
    final updated = current.copyWith(
      progress: clampProgress(progress),
      progressIndeterminate: indeterminate ?? false,
    );
    _jobs[jobId] = updated;
    return updated;
  }

  /// Mark a running job as completed and release its reserved budget and slots.
  BackgroundMediaJob complete(String jobId) {
    final current = _requireRunning(jobId);
    final updated = current.copyWith(
      status: BackgroundMediaJobStatus.completed,
      progress: 1.0,
      pauseReasons: const [],
      clearError: true,
      clearWaitReason: true,
      clearNextRetryAt: true,
    );
    _jobs[jobId] = updated;
    _activeByFingerprint.remove(current.fingerprint);
    _rebalance();
    return _jobs[jobId]!;
  }

  /// Move a failed running job back into `queued` with exponential backoff.
  BackgroundMediaJob scheduleRetry(
    String jobId, {
    required DateTime nextRetryAt,
    required String errorMessage,
  }) {
    final current = _requireRunning(jobId);
    final updated = current.copyWith(
      status: BackgroundMediaJobStatus.queued,
      attempt: current.attempt + 1,
      progress: 0.0,
      errorMessage: errorMessage,
      pauseReasons: const [],
      waitReason: 'RETRY_BACKOFF',
      nextRetryAt: nextRetryAt.toUtc(),
    );
    _jobs[jobId] = updated;
    _rebalance();
    return _jobs[jobId]!;
  }

  /// Mark a running job as failed and propagate `blockedByDependency` downstream.
  BackgroundMediaJob fail(String jobId, String errorMessage) {
    final current = _requireRunning(jobId);
    final updated = current.copyWith(
      status: BackgroundMediaJobStatus.failed,
      attempt: current.attempt + 1,
      errorMessage: errorMessage,
      pauseReasons: const [],
      clearWaitReason: true,
      clearNextRetryAt: true,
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
    if (current.status.isTerminal) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobAlreadyTerminal,
        'Job $jobId is already ${current.status.wireName}',
      );
    }
    _jobs[jobId] = current.copyWith(
      status: BackgroundMediaJobStatus.canceled,
      pauseReasons: const [],
      clearWaitReason: true,
      clearNextRetryAt: true,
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
      if (_jobs[job.jobId]!.status.isActive) {
        canceled.add(cancel(job.jobId));
      }
    }
    return List<BackgroundMediaJob>.unmodifiable(canceled);
  }

  /// Manually pause all active scheduling until [resumeScheduler] is called.
  void pauseScheduler() {
    if (_manuallyPaused) {
      return;
    }
    _manuallyPaused = true;
    _rebalance();
    _notifyChangeListeners();
  }

  /// Resume scheduling after [pauseScheduler].
  void resumeScheduler() {
    if (!_manuallyPaused) {
      return;
    }
    _manuallyPaused = false;
    _rebalance();
    _notifyChangeListeners();
  }

  /// Retry a failed or dependency-blocked job by moving it back into active scheduling.
  BackgroundMediaJob retryFailed(String jobId) {
    final current = _require(jobId);
    if (current.status != BackgroundMediaJobStatus.failed &&
        current.status != BackgroundMediaJobStatus.blockedByDependency) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotFailed,
        'Job $jobId is ${current.status.wireName}, not failed',
      );
    }
    final updated = current.copyWith(
      status: BackgroundMediaJobStatus.queued,
      progress: 0.0,
      clearError: true,
      pauseReasons: const [],
      clearWaitReason: true,
      clearNextRetryAt: true,
    );
    _jobs[jobId] = updated;
    _activeByFingerprint.putIfAbsent(current.fingerprint, () => jobId);
    _rebalance();
    return _jobs[jobId]!;
  }

  /// Remove completed and canceled jobs that are not referenced as an upstream
  /// dependency by any remaining active job. Returns the number of jobs removed.
  int clearFinished() {
    final protectedIds = <String>{};
    for (final job in _jobs.values) {
      if (job.status.isActive) {
        protectedIds.addAll(job.dependsOn);
      }
    }
    final toRemove = <String>[];
    for (final job in _jobs.values) {
      if ((job.status == BackgroundMediaJobStatus.completed ||
              job.status == BackgroundMediaJobStatus.canceled) &&
          !protectedIds.contains(job.jobId)) {
        toRemove.add(job.jobId);
      }
    }
    for (final id in toRemove) {
      _jobs.remove(id);
    }
    return toRemove.length;
  }

  /// Mark a single job as stale.
  BackgroundMediaJob markStale(String jobId, {String? reason}) {
    final current = _require(jobId);
    final updated = current.copyWith(
      stale: true,
      staleReason: reason ?? current.staleReason,
    );
    _jobs[jobId] = updated;
    return updated;
  }

  /// Clear stale state on a job (e.g. after undo restores matching fingerprint).
  BackgroundMediaJob clearStale(String jobId) {
    final current = _require(jobId);
    final updated = current.copyWith(
      stale: false,
      clearStaleReason: true,
    );
    _jobs[jobId] = updated;
    return updated;
  }

  /// Propagate a [ChangeEvent] across jobs matching the domain & clip scope,
  /// plus their transitive DAG dependents.
  InvalidationReport invalidateByDomain(ChangeEvent event) {
    final directlyAffected = <String>{};
    for (final job in _jobs.values) {
      if (job.status == BackgroundMediaJobStatus.canceled) {
        continue;
      }
      final kind = job.kind;
      if (kind == null) {
        continue;
      }
      if (!InvalidationPolicy.doesDomainAffectJob(event.domain, job)) {
        continue;
      }
      if (event.affectedClipIds.isNotEmpty &&
          job.targetClipId != null &&
          !event.affectedClipIds.contains(job.targetClipId)) {
        continue;
      }
      directlyAffected.add(job.jobId);
    }

    // Propagate downstream through DAG edges (respecting zero-burn-in for captionTextOrStyle).
    final allAffected = <String>{...directlyAffected};
    final propagationSeeds = <String>{
      ...directlyAffected,
      ...event.upstreamChangedJobIds,
    };
    if (event.domain != ChangeDomain.captionTextOrStyle) {
      var changed = true;
      while (changed) {
        changed = false;
        for (final job in _jobs.values) {
          if (allAffected.contains(job.jobId)) continue;
          if (job.status == BackgroundMediaJobStatus.canceled) continue;
          if (job.dependsOn.any(propagationSeeds.contains)) {
            allAffected.add(job.jobId);
            propagationSeeds.add(job.jobId);
            changed = true;
          }
        }
      }
    }

    final sortedIds = allAffected.toList()..sort();
    final staleIds = <String>[];
    final lightweightCancelAndRequeue = <String>[];
    final autoReschedule = <String>[];
    final exportStale = <String>[];

    final reason = event.reason ?? 'CHANGE_DOMAIN:${event.domain.wireName}';
    for (final id in sortedIds) {
      final job = _jobs[id]!;
      _jobs[id] = job.copyWith(stale: true, staleReason: reason);
      staleIds.add(id);

      final tier = job.kind?.costTier ?? BackgroundTaskCostTier.medium;
      switch (tier) {
        case BackgroundTaskCostTier.lightweight:
          if (_invalidationPolicy.lightweightAutoCancelAndRequeue) {
            lightweightCancelAndRequeue.add(id);
          }
        case BackgroundTaskCostTier.medium:
          if (_invalidationPolicy.autoRescheduleMediumOnIdle &&
              !job.userConfirmedWriteback) {
            autoReschedule.add(id);
          }
        case BackgroundTaskCostTier.highCostExport:
          exportStale.add(id);
      }
    }

    return InvalidationReport(
      domain: event.domain,
      staleJobIds: staleIds,
      lightweightCancelAndRequeueJobIds: lightweightCancelAndRequeue,
      autoRescheduleJobIds: autoReschedule,
      exportStaleJobIds: exportStale,
    );
  }

  /// One-click rerun for a stale job: clears stale on the old job and enqueues
  /// a fresh job with [newFingerprint] (or a deterministic rerun fingerprint).
  EnqueueResult rerunStaleJob(
    String jobId, {
    String? newFingerprint,
    DateTime? now,
  }) {
    final original = _require(jobId);
    if (!original.stale) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.jobNotStale,
        'Job $jobId is not marked stale',
      );
    }
    if (original.status.isActive) {
      cancel(jobId);
    }
    clearStale(jobId);

    final rerunFp =
        newFingerprint ?? '${original.fingerprint}#rerun-${_nextJobNumber + 1}';
    final res = enqueue(
      BackgroundMediaJobRequest(
        fingerprint: rerunFp,
        priority: original.priority,
        estimatedBytes: original.estimatedBytes,
        distanceToPlayheadMs: original.distanceToPlayheadMs,
        createdAt: now ?? _signals?.now ?? clock?.call(),
        metadata: original.metadata,
        kind: original.kind,
        dependsOn: original.dependsOn,
        requiredResources: original.requiredResources,
        writeLocks: original.writeLocks,
        targetClipId: original.targetClipId,
        userConfirmedWriteback: original.userConfirmedWriteback,
        projectId: original.projectId,
        generation: original.generation,
        userInitiated: original.userInitiated,
      ),
    );
    rewireDependents(jobId, res.job.jobId);
    return res;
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

  void _validateDependencies(String jobId, List<String> dependsOn) {
    for (final dep in dependsOn) {
      if (dep == jobId) {
        throw BackgroundSchedulerException(
          BackgroundSchedulerErrorCode.taskDependencyCycle,
          'Job $jobId cannot depend on itself',
        );
      }
      if (!_jobs.containsKey(dep)) {
        throw BackgroundSchedulerException(
          BackgroundSchedulerErrorCode.dependencyNotFound,
          'Unknown upstream job $dep',
        );
      }
      if (_wouldCreateCycle(jobId, dep)) {
        throw BackgroundSchedulerException(
          BackgroundSchedulerErrorCode.taskDependencyCycle,
          'Dependency $jobId -> $dep creates a cycle',
        );
      }
    }
  }

  /// True if adding edge `jobId -> upstreamJobId` creates a directed cycle
  /// (i.e. `jobId` is already reachable from `upstreamJobId`).
  bool _wouldCreateCycle(String jobId, String upstreamJobId) {
    final visited = <String>{};
    final stack = <String>[upstreamJobId];
    while (stack.isNotEmpty) {
      final current = stack.removeLast();
      if (current == jobId) {
        return true;
      }
      if (!visited.add(current)) {
        continue;
      }
      final node = _jobs[current];
      if (node != null) {
        stack.addAll(node.dependsOn);
      }
    }
    return false;
  }

  void _propagateDependencyBlocks() {
    var changed = true;
    while (changed) {
      changed = false;
      for (final job in _jobs.values.toList()) {
        if (!job.status.isActive || job.dependsOn.isEmpty) {
          continue;
        }
        String? failedUpstream;
        for (final depId in job.dependsOn) {
          final upstream = _jobs[depId];
          if (upstream != null &&
              (upstream.status == BackgroundMediaJobStatus.failed ||
                  upstream.status == BackgroundMediaJobStatus.canceled ||
                  upstream.status ==
                      BackgroundMediaJobStatus.blockedByDependency)) {
            failedUpstream = depId;
            break;
          }
        }
        if (failedUpstream != null) {
          _jobs[job.jobId] = job.copyWith(
            status: BackgroundMediaJobStatus.blockedByDependency,
            pauseReasons: const [],
            waitReason: 'BLOCKED_BY_DEPENDENCY:$failedUpstream',
            clearNextRetryAt: true,
          );
          _activeByFingerprint.remove(job.fingerprint);
          changed = true;
        }
      }
    }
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
    final mergedDeps = <String>[...existing.dependsOn];
    for (final dep in request.dependsOn) {
      if (!mergedDeps.contains(dep)) {
        mergedDeps.add(dep);
      }
    }
    final mergedLocks = <String>{...existing.writeLocks, ...request.writeLocks};
    final mergedResources = <TaskResourceSlot>{
      ...existing.requiredResources,
      ...request.requiredResources,
    };
    return existing.copyWith(
      priority: priority,
      estimatedBytes: estimated,
      distanceToPlayheadMs: distance,
      clearDistance: existing.distanceToPlayheadMs != null && distance == null
          ? true
          : false,
      metadata: metadata,
      mergeOrigins: origins,
      kind: existing.kind ?? request.kind,
      dependsOn: mergedDeps,
      requiredResources: mergedResources,
      writeLocks: mergedLocks,
      targetClipId: existing.targetClipId ?? request.targetClipId,
      userConfirmedWriteback:
          existing.userConfirmedWriteback || request.userConfirmedWriteback,
    );
  }

  void _rebalance() {
    _budgetBlocked = false;
    _resourcePool.reset();
    _propagateDependencyBlocks();

    final signals = _signals;
    if (signals == null) {
      _lastDecision = null;
      return;
    }
    final decision = _policy.evaluate(signals);
    _lastDecision = decision;

    // Determine runnable state for each active job (excludes dependency-blocked,
    // retry-backoff, manually paused, playback/throttle-paused, and export-degraded).
    final rawActive = _jobs.values.where((job) => job.status.isActive).toList();
    final runnableById = <String, bool>{};
    final preBlockedReasons = <String, String>{};
    final active = <BackgroundMediaJob>[];

    for (var job in rawActive) {
      String? preBlock;
      if (_manuallyPaused || decision.allowedConcurrency <= 0) {
        preBlock = _manuallyPaused ? 'MANUALLY_PAUSED' : 'THROTTLED';
      } else if (job.nextRetryAt != null && signals.now.isBefore(job.nextRetryAt!)) {
        preBlock = 'RETRY_BACKOFF';
      } else {
        for (final depId in job.dependsOn) {
          final upstream = _jobs[depId];
          if (upstream == null ||
              upstream.status != BackgroundMediaJobStatus.completed) {
            preBlock = 'WAITING_DEPENDENCY:$depId';
            break;
          }
        }
        if (preBlock == null &&
            _externalUserExportActive &&
            job.kind != BackgroundTaskKind.exportRender) {
          preBlock = 'EXPORT_ACTIVE_DEGRADED';
        }
      }

      final isRunnable = preBlock == null;
      runnableById[job.jobId] = isRunnable;
      if (preBlock != null) {
        preBlockedReasons[job.jobId] = preBlock;
      }

      if (isRunnable) {
        if (job.runnableSince == null) {
          job = job.copyWith(runnableSince: signals.now.toUtc());
          _jobs[job.jobId] = job;
        }
      } else {
        if (job.runnableSince != null) {
          job = job.copyWith(clearRunnableSince: true);
          _jobs[job.jobId] = job;
        }
      }
      active.add(job);
    }

    active.sort(
      (a, b) => compareBackgroundMediaJobsAt(
        a,
        b,
        now: signals.now,
        aRunnable: runnableById[a.jobId] ?? false,
        bRunnable: runnableById[b.jobId] ?? false,
      ),
    );

    final selected = <String>{};
    final waitReasons = <String, String>{};
    var runningReserved = 0;

    if (!_manuallyPaused && decision.allowedConcurrency > 0) {
      for (final job in active) {
        final preBlock = preBlockedReasons[job.jobId];
        if (preBlock != null) {
          if (preBlock != 'THROTTLED' && preBlock != 'MANUALLY_PAUSED') {
            waitReasons[job.jobId] = preBlock;
          }
          continue;
        }

        // 3. Check global concurrency
        if (selected.length >= decision.allowedConcurrency) {
          continue;
        }

        // 4. Check resource slots & per-clip write locks
        final resourceCheck = _resourcePool.canAcquire(
          slots: job.requiredResources,
          writeLocks: job.writeLocks,
          priority: job.priority,
          isExportJob: job.kind == BackgroundTaskKind.exportRender,
        );
        if (!resourceCheck.allowed) {
          waitReasons[job.jobId] = resourceCheck.blockedReason!;
          continue;
        }

        // 5. Check disk budget
        final remaining = signals.availableDiskBudgetBytes - runningReserved;
        if (job.estimatedBytes > remaining) {
          _budgetBlocked = true;
          waitReasons[job.jobId] = 'INSUFFICIENT_DISK_BUDGET';
          continue;
        }

        selected.add(job.jobId);
        runningReserved += job.estimatedBytes;
        _resourcePool.acquire(
          job.jobId,
          slots: job.requiredResources,
          writeLocks: job.writeLocks,
        );
      }
    }

    for (final job in active) {
      if (selected.contains(job.jobId)) {
        if (job.status != BackgroundMediaJobStatus.running ||
            job.pauseReasons.isNotEmpty ||
            job.waitReason != null ||
            job.nextRetryAt != null) {
          _jobs[job.jobId] = job.copyWith(
            status: BackgroundMediaJobStatus.running,
            pauseReasons: const [],
            clearError: true,
            clearWaitReason: true,
            clearNextRetryAt: true,
          );
        }
      } else if (_manuallyPaused) {
        if (job.status != BackgroundMediaJobStatus.paused ||
            !_sameReasons(job.pauseReasons, decision.reasons) ||
            job.waitReason != 'MANUALLY_PAUSED') {
          _jobs[job.jobId] = job.copyWith(
            status: BackgroundMediaJobStatus.paused,
            pauseReasons: decision.reasons,
            waitReason: 'MANUALLY_PAUSED',
          );
        }
      } else if (decision.reasons.isNotEmpty) {
        if (job.status != BackgroundMediaJobStatus.paused ||
            !_sameReasons(job.pauseReasons, decision.reasons) ||
            job.waitReason != null) {
          _jobs[job.jobId] = job.copyWith(
            status: BackgroundMediaJobStatus.paused,
            pauseReasons: decision.reasons,
            clearWaitReason: true,
          );
        }
      } else {
        final reason = waitReasons[job.jobId];
        if (job.status != BackgroundMediaJobStatus.queued ||
            job.pauseReasons.isNotEmpty ||
            job.waitReason != reason) {
          _jobs[job.jobId] = job.copyWith(
            status: BackgroundMediaJobStatus.queued,
            pauseReasons: const [],
            waitReason: reason,
            clearWaitReason: reason == null,
          );
        }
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


final class _ObservableJobMap extends MapBase<String, BackgroundMediaJob> {
  _ObservableJobMap({required this.onChanged});

  final void Function() onChanged;
  final Map<String, BackgroundMediaJob> _inner = {};

  @override
  BackgroundMediaJob? operator [](Object? key) => _inner[key];

  @override
  void operator []=(String key, BackgroundMediaJob value) {
    _inner[key] = value;
    onChanged();
  }

  @override
  void clear() {
    if (_inner.isEmpty) return;
    _inner.clear();
    onChanged();
  }

  @override
  Iterable<String> get keys => _inner.keys;

  @override
  BackgroundMediaJob? remove(Object? key) {
    final removed = _inner.remove(key);
    if (removed != null) onChanged();
    return removed;
  }

  @override
  void addAll(Map<String, BackgroundMediaJob> other) {
    if (other.isEmpty) return;
    _inner.addAll(other);
    onChanged();
  }

  @override
  void addEntries(Iterable<MapEntry<String, BackgroundMediaJob>> newEntries) {
    var mutated = false;
    for (final entry in newEntries) {
      _inner[entry.key] = entry.value;
      mutated = true;
    }
    if (mutated) onChanged();
  }

  @override
  BackgroundMediaJob putIfAbsent(
    String key,
    BackgroundMediaJob Function() ifAbsent,
  ) {
    if (_inner.containsKey(key)) return _inner[key]!;
    final value = ifAbsent();
    _inner[key] = value;
    onChanged();
    return value;
  }

  @override
  BackgroundMediaJob update(
    String key,
    BackgroundMediaJob Function(BackgroundMediaJob value) update, {
    BackgroundMediaJob Function()? ifAbsent,
  }) {
    final value = _inner.update(key, update, ifAbsent: ifAbsent);
    onChanged();
    return value;
  }

  @override
  void updateAll(
    BackgroundMediaJob Function(String key, BackgroundMediaJob value) update,
  ) {
    if (_inner.isEmpty) return;
    _inner.updateAll(update);
    onChanged();
  }

  @override
  void removeWhere(bool Function(String key, BackgroundMediaJob value) test) {
    final before = _inner.length;
    _inner.removeWhere(test);
    if (_inner.length != before) onChanged();
  }
}
