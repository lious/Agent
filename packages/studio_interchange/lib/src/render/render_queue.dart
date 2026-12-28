/// In-memory batch render queue (no dart IO library, no cloud upload).
library;

import 'export_parameter_options.dart';
import 'export_preset.dart';

enum RenderPriority implements Comparable<RenderPriority> {
  low,
  normal,
  high,
  urgent;

  @override
  int compareTo(RenderPriority other) => index.compareTo(other.index);
}

enum RenderJobStatus { queued, running, paused, completed, failed, cancelled }

/// Immutable snapshot of a render-queue job.
final class RenderJob {
  const RenderJob({
    required this.id,
    required this.timelineId,
    required this.outputName,
    required this.preset,
    required this.priority,
    required this.status,
    required this.progress,
    required this.enqueueSequence,
    required this.attemptCount,
    required this.maxAttempts,
    this.attemptOpen = false,
    this.revision,
    this.pinnedParameters = const {},
    this.errorMessage,
    this.outputSelection = const ExportOutputSelection.raw(),
  });

  final String id;
  final String timelineId;
  final String outputName;
  final ExportPreset preset;
  final RenderPriority priority;
  final RenderJobStatus status;
  final double progress;
  final int enqueueSequence;
  final int attemptCount;
  final int maxAttempts;
  final bool attemptOpen;
  final String? revision;
  final Map<String, String> pinnedParameters;
  final String? errorMessage;

  /// Design 3.10 export resolution / frame-rate / video-bitrate choices.
  final ExportOutputSelection outputSelection;

  bool get canRetry =>
      status == RenderJobStatus.failed && attemptCount < maxAttempts;

  RenderJob copyWith({
    RenderPriority? priority,
    RenderJobStatus? status,
    double? progress,
    int? attemptCount,
    bool? attemptOpen,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RenderJob(
      id: id,
      timelineId: timelineId,
      outputName: outputName,
      preset: preset,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      enqueueSequence: enqueueSequence,
      attemptCount: attemptCount ?? this.attemptCount,
      maxAttempts: maxAttempts,
      attemptOpen: attemptOpen ?? this.attemptOpen,
      revision: revision,
      pinnedParameters: pinnedParameters,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      outputSelection: outputSelection,
    );
  }
}

typedef RenderJobListener = void Function(RenderJob job);

/// Sequential render queue with priority + FIFO scheduling.
final class RenderQueueManager {
  RenderQueueManager({this.defaultMaxAttempts = 3});

  final int defaultMaxAttempts;
  final Map<String, RenderJob> _jobs = {};
  final List<RenderJobListener> _listeners = [];
  var _sequence = 0;
  var _id = 0;

  List<RenderJob> get jobs {
    final list = _jobs.values.toList()
      ..sort((a, b) {
        final byPriority = b.priority.compareTo(a.priority);
        if (byPriority != 0) {
          return byPriority;
        }
        return a.enqueueSequence.compareTo(b.enqueueSequence);
      });
    return List.unmodifiable(list);
  }

  RenderJob? job(String id) => _jobs[id];

  void addListener(RenderJobListener listener) => _listeners.add(listener);

  void removeListener(RenderJobListener listener) =>
      _listeners.remove(listener);

  /// Clears all queued/active/completed jobs and resets id/sequence counters
  /// without removing listeners or emitting change events (used on project
  /// switch so in-memory state resets without writing an empty queue to disk).
  void clear() {
    _jobs.clear();
    _sequence = 0;
    _id = 0;
  }

  String enqueue({
    String? id,
    required String timelineId,
    required String outputName,
    required ExportPreset preset,
    RenderPriority priority = RenderPriority.normal,
    int? maxAttempts,
    String? revision,
    Map<String, String> pinnedParameters = const {},
    ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  }) {
    final jobId = id ?? 'rq-${++_id}';
    if (_jobs.containsKey(jobId)) {
      throw StateError('render job $jobId already exists');
    }
    final attempts = maxAttempts ?? defaultMaxAttempts;
    if (attempts <= 0) {
      throw ArgumentError('maxAttempts must be positive');
    }
    final job = RenderJob(
      id: jobId,
      timelineId: timelineId,
      outputName: outputName,
      preset: preset,
      priority: priority,
      status: RenderJobStatus.queued,
      progress: 0,
      enqueueSequence: ++_sequence,
      attemptCount: 0,
      maxAttempts: attempts,
      revision: revision,
      outputSelection: outputSelection,
      pinnedParameters: Map.unmodifiable(
        Map<String, String>.fromEntries(
          (pinnedParameters.entries.toList()
                ..sort((a, b) => a.key.compareTo(b.key)))
              .map((entry) => MapEntry(entry.key, entry.value)),
        ),
      ),
    );
    _jobs[jobId] = job;
    _emit(job);
    return jobId;
  }

  /// Highest-priority queued job, or `null` if a job is already running
  /// or nothing is ready.
  RenderJob? peekNext() {
    if (_jobs.values.any((job) => job.status == RenderJobStatus.running)) {
      return null;
    }
    for (final job in jobs) {
      if (job.status == RenderJobStatus.queued) {
        return job;
      }
    }
    return null;
  }

  /// Mark the next executable job as running and increment its attempt count.
  RenderJob? startNext() {
    final next = peekNext();
    if (next == null) {
      return null;
    }
    final attemptCount = next.attemptOpen
        ? next.attemptCount
        : next.attemptCount + 1;
    final started = next.copyWith(
      status: RenderJobStatus.running,
      attemptCount: attemptCount,
      attemptOpen: true,
      clearError: true,
    );
    _jobs[next.id] = started;
    _emit(started);
    return started;
  }

  void updateProgress(String id, double progress) {
    final current = _require(id);
    if (current.status != RenderJobStatus.running) {
      throw StateError('progress can only be updated on a running job');
    }
    if (progress.isNaN || progress.isInfinite) {
      throw ArgumentError('progress must be a finite number');
    }
    final clamped = progress < 0.0 ? 0.0 : (progress > 1.0 ? 1.0 : progress);
    final updated = current.copyWith(progress: clamped);
    _jobs[id] = updated;
    _emit(updated);
  }

  void complete(String id) {
    final current = _require(id);
    if (current.status != RenderJobStatus.running) {
      throw StateError('only a running job can be completed');
    }
    final updated = current.copyWith(
      status: RenderJobStatus.completed,
      progress: 1,
      attemptOpen: false,
      clearError: true,
    );
    _jobs[id] = updated;
    _emit(updated);
  }

  void fail(String id, String errorMessage) {
    final current = _require(id);
    if (current.status != RenderJobStatus.running) {
      throw StateError('only a running job can fail');
    }
    final updated = current.copyWith(
      status: RenderJobStatus.failed,
      attemptOpen: false,
      errorMessage: errorMessage,
    );
    _jobs[id] = updated;
    _emit(updated);
  }

  void pause(String id) {
    final current = _require(id);
    if (current.status != RenderJobStatus.queued &&
        current.status != RenderJobStatus.running) {
      throw StateError('only queued or running jobs can be paused');
    }
    final updated = current.copyWith(status: RenderJobStatus.paused);
    _jobs[id] = updated;
    _emit(updated);
  }

  void resume(String id) {
    final current = _require(id);
    if (current.status != RenderJobStatus.paused) {
      throw StateError('only paused jobs can be resumed');
    }
    final updated = current.copyWith(status: RenderJobStatus.queued);
    _jobs[id] = updated;
    _emit(updated);
  }

  void cancel(String id) {
    final current = _require(id);
    if (current.status == RenderJobStatus.completed) {
      throw StateError('a completed job cannot be cancelled');
    }
    if (current.status == RenderJobStatus.cancelled) {
      throw StateError('job $id is already cancelled');
    }
    final updated = current.copyWith(
      status: RenderJobStatus.cancelled,
      attemptOpen: false,
    );
    _jobs[id] = updated;
    _emit(updated);
  }

  void retry(String id) {
    final current = _require(id);
    if (current.status != RenderJobStatus.failed) {
      throw StateError('only failed jobs can be retried');
    }
    if (current.attemptCount >= current.maxAttempts) {
      throw StateError('retry limit reached for job $id');
    }
    final updated = current.copyWith(
      status: RenderJobStatus.queued,
      progress: 0,
      attemptOpen: false,
      clearError: true,
    );
    _jobs[id] = updated;
    _emit(updated);
  }

  RenderJob _require(String id) {
    final job = _jobs[id];
    if (job == null) {
      throw StateError('unknown render job $id');
    }
    return job;
  }

  void _emit(RenderJob job) {
    for (final listener in List<RenderJobListener>.from(_listeners)) {
      listener(job);
    }
  }
}
