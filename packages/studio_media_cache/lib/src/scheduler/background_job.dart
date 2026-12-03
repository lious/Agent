/// Background media job model, request and deterministic ordering.
/// Web-safe: this library does not import the dart IO library.
library;

import 'idle_throttle_policy.dart';
import 'json_fields.dart';
import 'media_job_priority.dart';
import 'scheduler_exceptions.dart';

/// Lifecycle of a background media job.
enum BackgroundMediaJobStatus {
  queued,
  running,
  paused,
  completed,
  failed,
  canceled;

  String get wireName => name;

  bool get isActive =>
      this == BackgroundMediaJobStatus.queued ||
      this == BackgroundMediaJobStatus.running ||
      this == BackgroundMediaJobStatus.paused;

  bool get isTerminal =>
      this == BackgroundMediaJobStatus.completed ||
      this == BackgroundMediaJobStatus.failed ||
      this == BackgroundMediaJobStatus.canceled;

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
  }) : metadata = unmodifiableSortedStringMap(metadata) {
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
  /// current [SchedulerRuntimeSignals.now] if signals have been applied.
  final DateTime? createdAt;

  /// Optional origin tag recorded on merge.
  final String? sourceId;
  final Map<String, String> metadata;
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
  }) : pauseReasons = List<SchedulerThrottleReason>.unmodifiable(
         List<SchedulerThrottleReason>.from(pauseReasons),
       ),
       mergeOrigins = unmodifiableStrings(mergeOrigins),
       metadata = unmodifiableSortedStringMap(metadata) {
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
    );
  }

  Map<String, Object?> toJson() => {
        'createdAt': createdAt.toUtc().toIso8601String(),
        'distanceToPlayheadMs': distanceToPlayheadMs,
        'enqueuedSeq': enqueuedSeq,
        'errorMessage': errorMessage,
        'estimatedBytes': estimatedBytes,
        'fingerprint': fingerprint,
        'jobId': jobId,
        'mergeOrigins': mergeOrigins,
        'metadata': metadata,
        'pauseReasons': [
          for (final reason in pauseReasons) reason.wireName,
        ],
        'priority': priority.wireName,
        'progress': progress,
        'status': status.wireName,
      };

  factory BackgroundMediaJob.fromJson(Object? json) {
    final map = asJsonObject(json, 'BackgroundMediaJob');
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
      _mapEquals(other.metadata, metadata);

  @override
  int get hashCode => Object.hash(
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
      );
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
/// [MediaJobPriority] (highest first), then closer
/// [BackgroundMediaJob.distanceToPlayheadMs], then earlier
/// [BackgroundMediaJob.enqueuedSeq], then lexicographic job id.
int compareBackgroundMediaJobs(BackgroundMediaJob a, BackgroundMediaJob b) {
  final byPriority = a.priority.compareTo(b.priority);
  if (byPriority != 0) {
    return byPriority;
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
