/// Background media job model, request and deterministic ordering.
/// Web-safe: this library does not import the dart IO library.
library;

import 'idle_throttle_policy.dart';
import 'json_fields.dart';
import 'media_job_priority.dart';
import 'resource_pool.dart';
import 'scheduler_exceptions.dart';
import 'task_kind.dart';

/// Lifecycle of a background media job.
enum BackgroundMediaJobStatus {
  queued,
  running,
  paused,
  completed,
  failed,
  canceled,
  blockedByDependency;

  String get wireName => name;

  bool get isActive =>
      this == BackgroundMediaJobStatus.queued ||
      this == BackgroundMediaJobStatus.running ||
      this == BackgroundMediaJobStatus.paused;

  bool get isTerminal =>
      this == BackgroundMediaJobStatus.completed ||
      this == BackgroundMediaJobStatus.failed ||
      this == BackgroundMediaJobStatus.canceled ||
      this == BackgroundMediaJobStatus.blockedByDependency;

  static BackgroundMediaJobStatus fromWire(String raw) {
    for (final value in BackgroundMediaJobStatus.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Unknown BackgroundMediaJobStatus: $raw',
    );
  }
}

/// Metadata key marking a job submitted through a caller-owned closure.
const String kBackgroundJobClosureOwnedMetaKey = '_closureOwned';

/// Caller-supplied description of work to enqueue.
final class BackgroundMediaJobRequest {
  BackgroundMediaJobRequest({
    this.jobId,
    required this.fingerprint,
    required this.priority,
    required this.estimatedBytes,
    this.distanceToPlayheadMs,
    this.createdAt,
    this.sourceId,
    Map<String, String> metadata = const {},
    this.kind,
    List<String> dependsOn = const [],
    Set<TaskResourceSlot>? requiredResources,
    Set<String> writeLocks = const {},
    this.targetClipId,
    this.userConfirmedWriteback = false,
    this.projectId,
    this.generation,
    this.progressIndeterminate = false,
    this.userInitiated = false,
  }) : metadata = unmodifiableSortedStringMap(metadata),
       dependsOn = unmodifiableStrings(dependsOn),
       requiredResources = Set<TaskResourceSlot>.unmodifiable(
         requiredResources ?? kind?.defaultResources ?? const <TaskResourceSlot>{},
       ),
       writeLocks = Set<String>.unmodifiable(
         writeLocks.toList()..sort(),
       ) {
    if (jobId != null && jobId!.isEmpty) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'jobId must not be empty',
      );
    }
    if (fingerprint.isEmpty) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'fingerprint must not be empty',
      );
    }
    if (estimatedBytes < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'estimatedBytes must be >= 0',
      );
    }
    if (distanceToPlayheadMs != null && distanceToPlayheadMs! < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'distanceToPlayheadMs must be >= 0',
      );
    }
    if (sourceId != null && sourceId!.isEmpty) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'sourceId must not be empty',
      );
    }
    for (final dep in this.dependsOn) {
      if (dep.isEmpty) {
        throw const BackgroundSchedulerException(
          BackgroundSchedulerErrorCode.invalidField,
          'dependsOn entries must not be empty',
        );
      }
    }
    if (targetClipId != null && targetClipId!.isEmpty) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'targetClipId must not be empty',
      );
    }
  }

  /// Optional explicit id. A new id is assigned when this is omitted.
  final String? jobId;

  /// Dedup key. Identical fingerprints merge while a job is still active.
  final String fingerprint;
  final MediaJobPriority priority;
  final int estimatedBytes;

  /// Distance from the playback head in milliseconds. Closer jobs win ties.
  final int? distanceToPlayheadMs;

  /// Optional creation timestamp. When omitted the scheduler uses the
  /// current [SchedulerRuntimeSignals.now] or injected clock if available.
  final DateTime? createdAt;

  /// Optional origin tag recorded on merge.
  final String? sourceId;
  final Map<String, String> metadata;

  /// Optional concrete task kind used for priority weights, default resource
  /// slots, and change-domain invalidation.
  final BackgroundTaskKind? kind;

  /// Upstream job IDs that must reach [BackgroundMediaJobStatus.completed]
  /// before this job can start.
  final List<String> dependsOn;

  /// Local resource slots required while running.
  final Set<TaskResourceSlot> requiredResources;

  /// Per-clip or per-range exclusive write lock keys (e.g. `clip:c1`).
  final Set<String> writeLocks;

  /// Optional clip identifier for change-domain invalidation matching.
  final String? targetClipId;

  /// True when an AI task output has already been confirmed/written back by
  /// the user and must never be overwritten automatically on idle reschedule.
  final bool userConfirmedWriteback;

  /// Optional owning project/draft id for project-switch isolation.
  final String? projectId;

  /// Optional project/session generation counter for stale-completion guard.
  final int? generation;

  /// Whether progress is currently indeterminate (e.g. probe/unknown duration).
  final bool progressIndeterminate;

  /// True when explicitly initiated by the user (e.g. user export / user archive).
  final bool userInitiated;
}

/// Immutable snapshot of one scheduled job.
final class BackgroundMediaJob {
  BackgroundMediaJob({
    required this.jobId,
    required this.fingerprint,
    required this.priority,
    required this.estimatedBytes,
    required this.createdAt,
    required this.enqueuedSeq,
    required this.status,
    required this.progress,
    this.distanceToPlayheadMs,
    this.errorMessage,
    List<SchedulerThrottleReason> pauseReasons = const [],
    List<String> mergeOrigins = const [],
    Map<String, String> metadata = const {},
    this.kind,
    List<String> dependsOn = const [],
    Set<TaskResourceSlot>? requiredResources,
    Set<String> writeLocks = const {},
    this.targetClipId,
    this.attempt = 0,
    this.stale = false,
    this.staleReason,
    this.userConfirmedWriteback = false,
    this.waitReason,
    this.nextRetryAt,
    this.projectId,
    this.generation,
    this.progressIndeterminate = false,
    this.runnableSince,
    this.userInitiated = false,
  }) : pauseReasons = List<SchedulerThrottleReason>.unmodifiable(
         List<SchedulerThrottleReason>.from(pauseReasons),
       ),
       mergeOrigins = unmodifiableStrings(mergeOrigins),
       metadata = unmodifiableSortedStringMap(metadata),
       dependsOn = unmodifiableStrings(dependsOn),
       requiredResources = Set<TaskResourceSlot>.unmodifiable(
         requiredResources ?? kind?.defaultResources ?? const <TaskResourceSlot>{},
       ),
       writeLocks = Set<String>.unmodifiable(
         writeLocks.toList()..sort(),
       ) {
    if (jobId.isEmpty) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'jobId must not be empty',
      );
    }
    if (fingerprint.isEmpty) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'fingerprint must not be empty',
      );
    }
    if (estimatedBytes < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'estimatedBytes must be >= 0',
      );
    }
    if (distanceToPlayheadMs != null && distanceToPlayheadMs! < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'distanceToPlayheadMs must be >= 0',
      );
    }
    if (enqueuedSeq < 1) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'enqueuedSeq must be >= 1',
      );
    }
    if (attempt < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'attempt must be >= 0',
      );
    }
    if (progress.isNaN || progress.isInfinite) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'progress must be a finite number',
      );
    }
    if (progress < 0.0 || progress > 1.0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'progress must be between 0.0 and 1.0',
      );
    }
  }

  final String jobId;
  final String fingerprint;
  final MediaJobPriority priority;
  final int estimatedBytes;
  final int? distanceToPlayheadMs;
  final DateTime createdAt;
  final int enqueuedSeq;
  final BackgroundMediaJobStatus status;

  /// Clamped to the closed interval `[0.0, 1.0]`.
  final double progress;
  final String? errorMessage;

  /// Reasons recorded when the job was auto-paused by throttle policy.
  final List<SchedulerThrottleReason> pauseReasons;

  /// Origin identifiers accumulated through fingerprint merges.
  final List<String> mergeOrigins;
  final Map<String, String> metadata;

  final BackgroundTaskKind? kind;
  final List<String> dependsOn;
  final Set<TaskResourceSlot> requiredResources;
  final Set<String> writeLocks;
  final String? targetClipId;
  final int attempt;
  final bool stale;
  final String? staleReason;
  final bool userConfirmedWriteback;
  final String? waitReason;
  final DateTime? nextRetryAt;
  final String? projectId;
  final int? generation;
  final bool progressIndeterminate;
  final DateTime? runnableSince;
  final bool userInitiated;

  /// True when this job was submitted with a caller-owned closure and cannot
  /// be replayed later from the task center.
  bool get isClosureOwned =>
      metadata[kBackgroundJobClosureOwnedMetaKey] == 'true';

  /// Effective priority weight for sorting & Task Center display.
  /// - User-initiated exportRender: 110 (display mirror & priority above archive/derived tasks)
  /// - User-initiated projectArchive: 105 (above sourceProbe 100, below user export 110)
  /// - All other tasks: [BackgroundTaskKind.priorityWeight] (or 0 if null).
  int get effectivePriorityWeight {
    final k = kind;
    if (k == null) return 0;
    if (userInitiated) {
      return k.userInitiatedPriorityWeight;
    }
    return k.priorityWeight;
  }

  /// True when this job is a user-initiated export or user-initiated archive
  /// that must never be overtaken by anti-starvation of background derived tasks.
  bool get isProtectedUserTask =>
      userInitiated &&
      (kind == BackgroundTaskKind.exportRender ||
          kind == BackgroundTaskKind.projectArchive);

  BackgroundMediaJob copyWith({
    MediaJobPriority? priority,
    int? estimatedBytes,
    int? distanceToPlayheadMs,
    bool clearDistance = false,
    BackgroundMediaJobStatus? status,
    double? progress,
    String? errorMessage,
    bool clearError = false,
    List<SchedulerThrottleReason>? pauseReasons,
    List<String>? mergeOrigins,
    Map<String, String>? metadata,
    BackgroundTaskKind? kind,
    List<String>? dependsOn,
    Set<TaskResourceSlot>? requiredResources,
    Set<String>? writeLocks,
    String? targetClipId,
    int? attempt,
    bool? stale,
    String? staleReason,
    bool clearStaleReason = false,
    bool? userConfirmedWriteback,
    String? waitReason,
    bool clearWaitReason = false,
    DateTime? nextRetryAt,
    bool clearNextRetryAt = false,
    String? projectId,
    int? generation,
    bool? progressIndeterminate,
    DateTime? runnableSince,
    bool clearRunnableSince = false,
    bool? userInitiated,
  }) {
    return BackgroundMediaJob(
      jobId: jobId,
      fingerprint: fingerprint,
      priority: priority ?? this.priority,
      estimatedBytes: estimatedBytes ?? this.estimatedBytes,
      distanceToPlayheadMs: clearDistance
          ? null
          : (distanceToPlayheadMs ?? this.distanceToPlayheadMs),
      createdAt: createdAt,
      enqueuedSeq: enqueuedSeq,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pauseReasons: pauseReasons ?? this.pauseReasons,
      mergeOrigins: mergeOrigins ?? this.mergeOrigins,
      metadata: metadata ?? this.metadata,
      kind: kind ?? this.kind,
      dependsOn: dependsOn ?? this.dependsOn,
      requiredResources: requiredResources ?? this.requiredResources,
      writeLocks: writeLocks ?? this.writeLocks,
      targetClipId: targetClipId ?? this.targetClipId,
      attempt: attempt ?? this.attempt,
      stale: stale ?? this.stale,
      staleReason: clearStaleReason ? null : (staleReason ?? this.staleReason),
      userConfirmedWriteback:
          userConfirmedWriteback ?? this.userConfirmedWriteback,
      waitReason: clearWaitReason ? null : (waitReason ?? this.waitReason),
      nextRetryAt:
          clearNextRetryAt ? null : (nextRetryAt ?? this.nextRetryAt),
      projectId: projectId ?? this.projectId,
      generation: generation ?? this.generation,
      progressIndeterminate:
          progressIndeterminate ?? this.progressIndeterminate,
      runnableSince:
          clearRunnableSince ? null : (runnableSince ?? this.runnableSince),
      userInitiated: userInitiated ?? this.userInitiated,
    );
  }

  Map<String, Object?> toJson() => {
        'attempt': attempt,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'dependsOn': dependsOn,
        'distanceToPlayheadMs': distanceToPlayheadMs,
        'enqueuedSeq': enqueuedSeq,
        'errorMessage': errorMessage,
        'estimatedBytes': estimatedBytes,
        'fingerprint': fingerprint,
        'jobId': jobId,
        'kind': kind?.wireName,
        'mergeOrigins': mergeOrigins,
        'metadata': metadata,
        'nextRetryAt': nextRetryAt?.toUtc().toIso8601String(),
        'pauseReasons': [
          for (final reason in pauseReasons) reason.wireName,
        ],
        'priority': priority.wireName,
        'progress': progress,
        'requiredResources': [
          for (final slot
              in (requiredResources.toList()
                ..sort((a, b) => a.index.compareTo(b.index))))
            slot.wireName,
        ],
        'stale': stale,
        'staleReason': staleReason,
        'status': status.wireName,
        'targetClipId': targetClipId,
        'userConfirmedWriteback': userConfirmedWriteback,
        'waitReason': waitReason,
        'writeLocks': writeLocks.toList()..sort(),
        if (projectId != null) 'projectId': projectId,
        if (generation != null) 'generation': generation,
        if (progressIndeterminate) 'progressIndeterminate': true,
        if (runnableSince != null)
          'runnableSince': runnableSince!.toUtc().toIso8601String(),
        if (userInitiated) 'userInitiated': true,
      };

  factory BackgroundMediaJob.fromJson(Object? json) {
    final map = asJsonObject(json, 'BackgroundMediaJob');
    final kindRaw = optionalString(map, 'kind');
    final kind = kindRaw == null ? null : BackgroundTaskKind.fromWire(kindRaw);
    final dependsOnRaw = map['dependsOn'];
    final dependsOn = dependsOnRaw == null
        ? const <String>[]
        : [
            for (final item in requireList(map, 'dependsOn')) '$item',
          ];
    final resourcesRaw = map['requiredResources'];
    final requiredResources = resourcesRaw == null
        ? null
        : {
            for (final item in requireList(map, 'requiredResources'))
              TaskResourceSlot.fromWire('$item'),
          };
    final writeLocksRaw = map['writeLocks'];
    final writeLocks = writeLocksRaw == null
        ? const <String>{}
        : {
            for (final item in requireList(map, 'writeLocks')) '$item',
          };
    final nextRetryRaw = optionalString(map, 'nextRetryAt');
    return BackgroundMediaJob(
      jobId: requireString(map, 'jobId'),
      fingerprint: requireString(map, 'fingerprint'),
      priority: MediaJobPriority.fromWire(requireString(map, 'priority')),
      estimatedBytes: requireInt(map, 'estimatedBytes'),
      distanceToPlayheadMs: optionalInt(map, 'distanceToPlayheadMs'),
      createdAt: requireDateTime(map, 'createdAt'),
      enqueuedSeq: requireInt(map, 'enqueuedSeq'),
      status: BackgroundMediaJobStatus.fromWire(requireString(map, 'status')),
      progress: requireDouble(map, 'progress'),
      errorMessage: optionalString(map, 'errorMessage'),
      pauseReasons: [
        for (final item in requireList(map, 'pauseReasons'))
          SchedulerThrottleReason.fromWire('$item'),
      ],
      mergeOrigins: [
        for (final item in requireList(map, 'mergeOrigins')) '$item',
      ],
      metadata: requireStringMap(map, 'metadata'),
      kind: kind,
      dependsOn: dependsOn,
      requiredResources: requiredResources,
      writeLocks: writeLocks,
      targetClipId: optionalString(map, 'targetClipId'),
      attempt: optionalInt(map, 'attempt') ?? 0,
      stale: map['stale'] is bool ? map['stale']! as bool : false,
      staleReason: optionalString(map, 'staleReason'),
      userConfirmedWriteback: map['userConfirmedWriteback'] is bool
          ? map['userConfirmedWriteback']! as bool
          : false,
      waitReason: optionalString(map, 'waitReason'),
      nextRetryAt:
          nextRetryRaw == null ? null : DateTime.parse(nextRetryRaw).toUtc(),
      projectId: optionalString(map, 'projectId'),
      generation: optionalInt(map, 'generation'),
      progressIndeterminate: map['progressIndeterminate'] is bool
          ? map['progressIndeterminate']! as bool
          : false,
      runnableSince: optionalString(map, 'runnableSince') == null
          ? null
          : DateTime.parse(optionalString(map, 'runnableSince')!).toUtc(),
      userInitiated: map['userInitiated'] is bool
          ? map['userInitiated']! as bool
          : false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BackgroundMediaJob &&
      other.jobId == jobId &&
      other.fingerprint == fingerprint &&
      other.priority == priority &&
      other.estimatedBytes == estimatedBytes &&
      other.distanceToPlayheadMs == distanceToPlayheadMs &&
      other.createdAt.toUtc() == createdAt.toUtc() &&
      other.enqueuedSeq == enqueuedSeq &&
      other.status == status &&
      other.progress == progress &&
      other.errorMessage == errorMessage &&
      listEquals(other.pauseReasons, pauseReasons) &&
      listEquals(other.mergeOrigins, mergeOrigins) &&
      _mapEquals(other.metadata, metadata) &&
      other.kind == kind &&
      listEquals(other.dependsOn, dependsOn) &&
      _setEquals(other.requiredResources, requiredResources) &&
      _setEquals(other.writeLocks, writeLocks) &&
      other.targetClipId == targetClipId &&
      other.attempt == attempt &&
      other.stale == stale &&
      other.staleReason == staleReason &&
      other.userConfirmedWriteback == userConfirmedWriteback &&
      other.waitReason == waitReason &&
      other.nextRetryAt?.toUtc() == nextRetryAt?.toUtc() &&
      other.projectId == projectId &&
      other.generation == generation &&
      other.progressIndeterminate == progressIndeterminate &&
      other.runnableSince?.toUtc() == runnableSince?.toUtc() &&
      other.userInitiated == userInitiated;

  @override
  int get hashCode => Object.hashAll([
        jobId,
        fingerprint,
        priority,
        estimatedBytes,
        distanceToPlayheadMs,
        createdAt.toUtc(),
        enqueuedSeq,
        status,
        progress,
        errorMessage,
        Object.hashAll(pauseReasons),
        Object.hashAll(mergeOrigins),
        Object.hashAll(
          metadata.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        kind,
        Object.hashAll(dependsOn),
        Object.hashAll(requiredResources),
        Object.hashAll(writeLocks),
        targetClipId,
        attempt,
        stale,
        staleReason,
        userConfirmedWriteback,
        waitReason,
        nextRetryAt?.toUtc(),
        projectId,
        generation,
        progressIndeterminate,
        runnableSince?.toUtc(),
        userInitiated,
      ]);
}

/// Result of [BackgroundMediaJobScheduler.enqueue].
final class EnqueueResult {
  const EnqueueResult({
    required this.job,
    required this.deduplicated,
    required this.priorityPromoted,
  });

  final BackgroundMediaJob job;

  /// True when an active job with the same fingerprint was merged.
  final bool deduplicated;

  /// True when a merge raised the existing job's priority.
  final bool priorityPromoted;
}

/// Deterministic total order used by the scheduler:
/// 1. [MediaJobPriority] (highest first — preserves existing 4-tier contract)
/// 2. [BackgroundTaskKind.priorityWeight] (higher weight first when both carry a kind)
/// 3. Closer [BackgroundMediaJob.distanceToPlayheadMs]
/// 4. Earlier [BackgroundMediaJob.enqueuedSeq]
/// 5. Lexicographic [BackgroundMediaJob.jobId]
/// Waiting duration in runnable state after which a task enters the
/// anti-starvation band (R4 §3.3).
const Duration kAntiStarvationThreshold = Duration(seconds: 120);

/// Deterministic total order used by the scheduler (R4 §3.3):
/// 1. Runnable waiting user-initiated export (110) and user-initiated archive (105)
///    rank BEFORE the starvation band and all background derived tasks (export before archive).
///    Background derived tasks NEVER overtake or tie them, even after waiting >= 120s.
/// 2. Starvation band: runnable tasks that have waited >= 120s since [runnableSince]
///    rank BEFORE all non-starving background tasks (crossing [MediaJobPriority] tiers).
///    Within the starvation band: earlier [runnableSince], then [jobId].
/// 3. Normal order: [MediaJobPriority] -> [effectivePriorityWeight] ->
///    [distanceToPlayheadMs] -> [enqueuedSeq] -> [jobId].
int compareBackgroundMediaJobsAt(
  BackgroundMediaJob a,
  BackgroundMediaJob b, {
  DateTime? now,
  bool aRunnable = true,
  bool bRunnable = true,
}) {
  // 1. Protected runnable user tasks (user export 110 > user archive 105)
  final aProtected = aRunnable && a.isProtectedUserTask;
  final bProtected = bRunnable && b.isProtectedUserTask;
  if (aProtected != bProtected) {
    return aProtected ? -1 : 1;
  }
  if (aProtected && bProtected) {
    final byUserWeight =
        b.effectivePriorityWeight.compareTo(a.effectivePriorityWeight);
    if (byUserWeight != 0) {
      return byUserWeight;
    }
    final bySeq = a.enqueuedSeq.compareTo(b.enqueuedSeq);
    if (bySeq != 0) {
      return bySeq;
    }
    return a.jobId.compareTo(b.jobId);
  }

  // 2. Anti-starvation band (>= 120s waiting in runnable state)
  if (now != null) {
    final aStarving = aRunnable &&
        a.runnableSince != null &&
        now.difference(a.runnableSince!) >= kAntiStarvationThreshold;
    final bStarving = bRunnable &&
        b.runnableSince != null &&
        now.difference(b.runnableSince!) >= kAntiStarvationThreshold;
    if (aStarving != bStarving) {
      return aStarving ? -1 : 1;
    }
    if (aStarving && bStarving) {
      final byRunnableSince =
          a.runnableSince!.toUtc().compareTo(b.runnableSince!.toUtc());
      if (byRunnableSince != 0) {
        return byRunnableSince;
      }
      return a.jobId.compareTo(b.jobId);
    }
  }

  // 3. Normal deterministic order
  final byPriority = a.priority.compareTo(b.priority);
  if (byPriority != 0) {
    return byPriority;
  }
  final kindA = a.kind;
  final kindB = b.kind;
  if (kindA != null && kindB != null && (kindA != kindB || a.userInitiated != b.userInitiated)) {
    final byWeight =
        b.effectivePriorityWeight.compareTo(a.effectivePriorityWeight);
    if (byWeight != 0) {
      return byWeight;
    }
  }
  final distanceA = a.distanceToPlayheadMs;
  final distanceB = b.distanceToPlayheadMs;
  if (distanceA != null && distanceB != null) {
    final byDistance = distanceA.compareTo(distanceB);
    if (byDistance != 0) {
      return byDistance;
    }
  } else if (distanceA != null) {
    return -1;
  } else if (distanceB != null) {
    return 1;
  }
  final bySeq = a.enqueuedSeq.compareTo(b.enqueuedSeq);
  if (bySeq != 0) {
    return bySeq;
  }
  return a.jobId.compareTo(b.jobId);
}

int compareBackgroundMediaJobs(BackgroundMediaJob a, BackgroundMediaJob b) =>
    compareBackgroundMediaJobsAt(a, b);

bool _mapEquals(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

bool _setEquals<T>(Set<T> a, Set<T> b) {
  if (a.length != b.length) {
    return false;
  }
  for (final item in a) {
    if (!b.contains(item)) {
      return false;
    }
  }
  return true;
}
