/// Pure-Dart view model and snapshot builder for the Unified Background Task Center.
/// Web-safe: this library does not import the dart IO library.
library;

import 'background_job.dart';
import 'background_scheduler.dart';
import 'idle_throttle_policy.dart';
import 'task_kind.dart';

/// Filter tabs for the Unified Background Task Center.
enum TaskCenterFilter {
  all('全部'),
  running('进行中'),
  queued('排队中'),
  paused('已暂停'),
  stale('已失效'),
  failed('失败'),
  finished('已完成');

  const TaskCenterFilter(this.labelZh);
  final String labelZh;
}

/// Human-readable row state for display badges in the Task Center.
enum TaskCenterRowState {
  queued('排队中'),
  running('进行中'),
  playbackPaused('播放暂停'),
  manuallyPaused('已暂停'),
  throttledPaused('已暂停'),
  stale('已失效'),
  completed('已完成'),
  failed('失败'),
  canceled('已取消'),
  blockedByDependency('依赖失败');

  const TaskCenterRowState(this.labelZh);
  final String labelZh;

  bool get isPaused =>
      this == TaskCenterRowState.playbackPaused ||
      this == TaskCenterRowState.manuallyPaused ||
      this == TaskCenterRowState.throttledPaused;

  bool get isFinished =>
      this == TaskCenterRowState.completed ||
      this == TaskCenterRowState.canceled;
}

/// Read-only mirror of an export job from RenderQueueManager for Task Center display.
final class TaskCenterExportEntry {
  const TaskCenterExportEntry({
    required this.id,
    required this.outputName,
    required this.statusWire,
    required this.progress,
    required this.isStale,
    this.errorMessage,
    this.cacheHit = false,
  });

  final String id;
  final String outputName;
  final String statusWire;
  final double progress;
  final bool isStale;
  final String? errorMessage;
  final bool cacheHit;
}

/// Single task row view model in the Unified Task Center.
final class TaskCenterItem {
  const TaskCenterItem({
    required this.id,
    required this.titleZh,
    required this.kindLabelZh,
    required this.isExportJob,
    required this.state,
    required this.progress,
    required this.targetLabel,
    this.reasonZh,
    required this.canCancel,
    required this.canRetry,
    required this.canReenqueueStale,
    required this.canRerunStaleBackground,
    this.canPauseExport = false,
    this.canResumeExport = false,
    this.isProgressIndeterminate = false,
    this.isDemo = false,
  });

  final String id;
  final String titleZh;
  final String kindLabelZh;
  final bool isExportJob;
  final TaskCenterRowState state;
  final double progress;
  final String targetLabel;
  final String? reasonZh;
  final bool canCancel;
  final bool canRetry;
  final bool canReenqueueStale;
  final bool canRerunStaleBackground;
  final bool canPauseExport;
  final bool canResumeExport;
  final bool isProgressIndeterminate;
  final bool isDemo;

  int get progressPercent => (progress.clamp(0.0, 1.0) * 100).round();
}

/// Immutable summary & row list for the compact TaskBar pill and expanded Task Center.
final class TaskCenterSummary {
  const TaskCenterSummary({
    required this.runningCount,
    required this.queuedCount,
    required this.pausedForPlaybackCount,
    required this.pausedCount,
    required this.failedCount,
    required this.staleCount,
    required this.staleExportCount,
    required this.completedCount,
    required this.canceledCount,
    required this.overallProgress,
    required this.isManuallyPaused,
    required this.isPlaybackPaused,
    required this.hudSummaryZh,
    required this.items,
  });

  final int runningCount;
  final int queuedCount;
  final int pausedForPlaybackCount;
  final int pausedCount;
  final int failedCount;
  final int staleCount;
  final int staleExportCount;
  final int completedCount;
  final int canceledCount;
  final double overallProgress;
  final bool isManuallyPaused;
  final bool isPlaybackPaused;
  final String? hudSummaryZh;
  final List<TaskCenterItem> items;

  int get totalCount => items.length;
  int get overallProgressPercent => (overallProgress.clamp(0.0, 1.0) * 100).round();
  bool get hasFinishedItems => completedCount > 0 || canceledCount > 0;

  List<TaskCenterItem> filteredItems(TaskCenterFilter filter) {
    return switch (filter) {
      TaskCenterFilter.all => items,
      TaskCenterFilter.running =>
        items.where((e) => e.state == TaskCenterRowState.running).toList(),
      TaskCenterFilter.queued =>
        items.where((e) => e.state == TaskCenterRowState.queued).toList(),
      TaskCenterFilter.paused =>
        items.where((e) => e.state.isPaused).toList(),
      TaskCenterFilter.stale =>
        items.where((e) => e.state == TaskCenterRowState.stale).toList(),
      TaskCenterFilter.failed => items
          .where(
            (e) =>
                e.state == TaskCenterRowState.failed ||
                e.state == TaskCenterRowState.blockedByDependency,
          )
          .toList(),
      TaskCenterFilter.finished =>
        items.where((e) => e.state.isFinished).toList(),
    };
  }

  static TaskCenterSummary build({
    required BackgroundSchedulerSnapshot schedulerSnapshot,
    required bool isManuallyPaused,
    List<TaskCenterExportEntry> exportJobs = const [],
    bool showDemoJobs = false,
  }) {
    final items = <TaskCenterItem>[];
    final jobKindById = <String, String>{
      for (final j in schedulerSnapshot.jobs)
        j.jobId: _kindLabelForJob(j),
    };

    var runningCount = 0;
    var queuedCount = 0;
    var pausedForPlaybackCount = 0;
    var pausedCount = 0;
    var failedCount = 0;
    var staleCount = 0;
    var staleExportCount = 0;
    var completedCount = 0;
    var canceledCount = 0;

    var progressSum = 0.0;
    var progressCount = 0;

    for (final job in schedulerSnapshot.jobs) {
      final isDemoJob = job.metadata['demo'] == 'true' ||
          job.mergeOrigins.contains('workbench-demo');
      if (isDemoJob && !showDemoJobs) {
        continue;
      }
      final kindLabel = _kindLabelForJob(job);
      final targetLabel = job.targetClipId ?? job.metadata['target'] ?? job.jobId;
      final state = _stateForBackgroundJob(job);
      final reasonZh = _reasonForBackgroundJob(job, jobKindById);

      switch (state) {
        case TaskCenterRowState.running:
          runningCount++;
          progressSum += job.progress;
          progressCount++;
        case TaskCenterRowState.queued:
          queuedCount++;
          progressSum += job.progress;
          progressCount++;
        case TaskCenterRowState.playbackPaused:
          pausedForPlaybackCount++;
          pausedCount++;
          progressSum += job.progress;
          progressCount++;
        case TaskCenterRowState.manuallyPaused:
        case TaskCenterRowState.throttledPaused:
          pausedCount++;
          progressSum += job.progress;
          progressCount++;
        case TaskCenterRowState.stale:
          staleCount++;
        case TaskCenterRowState.failed:
        case TaskCenterRowState.blockedByDependency:
          failedCount++;
        case TaskCenterRowState.completed:
          completedCount++;
        case TaskCenterRowState.canceled:
          canceledCount++;
      }

      items.add(
        TaskCenterItem(
          id: job.jobId,
          titleZh: job.metadata['titleZh'] ?? '$kindLabel · $targetLabel',
          kindLabelZh: kindLabel,
          isExportJob: false,
          state: state,
          progress: job.progress,
          targetLabel: targetLabel,
          reasonZh: reasonZh,
          canCancel: job.status.isActive,
          canRetry: !job.isClosureOwned &&
              (job.status == BackgroundMediaJobStatus.failed ||
                  job.status == BackgroundMediaJobStatus.blockedByDependency),
          canReenqueueStale: false,
          canRerunStaleBackground:
              !job.isClosureOwned && job.stale && !job.status.isActive,
          isProgressIndeterminate: job.progressIndeterminate,
          isDemo: isDemoJob,
        ),
      );
    }

    for (final exp in exportJobs) {
      final state = _stateForExportJob(exp);
      final reasonZh = exp.isStale
          ? '工程已改，需重新入队（不会静默重导）'
          : (exp.errorMessage != null && exp.errorMessage!.isNotEmpty
              ? '导出失败：${exp.errorMessage}'
              : (exp.cacheHit ? '智能缓存命中' : null));

      switch (state) {
        case TaskCenterRowState.running:
          runningCount++;
          progressSum += exp.progress;
          progressCount++;
        case TaskCenterRowState.queued:
          queuedCount++;
          progressSum += exp.progress;
          progressCount++;
        case TaskCenterRowState.stale:
          staleCount++;
          staleExportCount++;
          if (exp.statusWire == 'queued') {
            queuedCount++;
          } else if (exp.statusWire == 'running') {
            runningCount++;
          }
        case TaskCenterRowState.failed:
          failedCount++;
        case TaskCenterRowState.completed:
          completedCount++;
        case TaskCenterRowState.canceled:
          canceledCount++;
        case TaskCenterRowState.playbackPaused:
        case TaskCenterRowState.manuallyPaused:
        case TaskCenterRowState.throttledPaused:
        case TaskCenterRowState.blockedByDependency:
          pausedCount++;
      }

      final isActiveExport = exp.statusWire == 'queued' ||
          exp.statusWire == 'running' ||
          exp.statusWire == 'paused';
      final canPauseExp =
          exp.statusWire == 'queued' || exp.statusWire == 'running';
      final canResumeExp = exp.statusWire == 'paused';
      items.add(
        TaskCenterItem(
          id: exp.id,
          titleZh: '导出渲染 · ${exp.outputName}',
          kindLabelZh: BackgroundTaskKind.exportRender.displayNameZh,
          isExportJob: true,
          state: state,
          progress: exp.progress,
          targetLabel: exp.outputName,
          reasonZh: reasonZh,
          canCancel: isActiveExport,
          canRetry: exp.statusWire == 'failed',
          canReenqueueStale: exp.isStale,
          canRerunStaleBackground: false,
          canPauseExport: canPauseExp,
          canResumeExport: canResumeExp,
        ),
      );
    }

    final overallProgress = progressCount > 0
        ? (progressSum / progressCount).clamp(0.0, 1.0)
        : (completedCount > 0 && items.isNotEmpty ? 1.0 : 0.0);

    final isPlaybackPaused = pausedForPlaybackCount > 0 ||
        schedulerSnapshot.primaryThrottleReason ==
            SchedulerThrottleReason.playbackActive;

    final hudSummaryZh = isManuallyPaused
        ? '已手动暂停后台任务'
        : schedulerSnapshot.hudThrottleSummaryZh;

    return TaskCenterSummary(
      runningCount: runningCount,
      queuedCount: queuedCount,
      pausedForPlaybackCount: pausedForPlaybackCount,
      pausedCount: pausedCount,
      failedCount: failedCount,
      staleCount: staleCount,
      staleExportCount: staleExportCount,
      completedCount: completedCount,
      canceledCount: canceledCount,
      overallProgress: overallProgress,
      isManuallyPaused: isManuallyPaused,
      isPlaybackPaused: isPlaybackPaused,
      hudSummaryZh: hudSummaryZh,
      items: List<TaskCenterItem>.unmodifiable(items),
    );
  }

  static String _kindLabelForJob(BackgroundMediaJob job) {
    if (job.kind != null) {
      return job.kind!.displayNameZh;
    }
    final metaKind = job.metadata['kindLabelZh'];
    if (metaKind != null && metaKind.isNotEmpty) {
      return metaKind;
    }
    return '后台任务';
  }

  static TaskCenterRowState _stateForBackgroundJob(BackgroundMediaJob job) {
    if (job.stale && !job.status.isActive) {
      return TaskCenterRowState.stale;
    }
    return switch (job.status) {
      BackgroundMediaJobStatus.queued => TaskCenterRowState.queued,
      BackgroundMediaJobStatus.running => TaskCenterRowState.running,
      BackgroundMediaJobStatus.paused =>
        job.waitReason == 'MANUALLY_PAUSED'
            ? TaskCenterRowState.manuallyPaused
            : (job.pauseReasons.contains(SchedulerThrottleReason.playbackActive)
                ? TaskCenterRowState.playbackPaused
                : TaskCenterRowState.throttledPaused),
      BackgroundMediaJobStatus.completed => TaskCenterRowState.completed,
      BackgroundMediaJobStatus.failed => TaskCenterRowState.failed,
      BackgroundMediaJobStatus.canceled => TaskCenterRowState.canceled,
      BackgroundMediaJobStatus.blockedByDependency =>
        TaskCenterRowState.blockedByDependency,
    };
  }

  static TaskCenterRowState _stateForExportJob(TaskCenterExportEntry exp) {
    if (exp.isStale) {
      return TaskCenterRowState.stale;
    }
    return switch (exp.statusWire) {
      'running' => TaskCenterRowState.running,
      'queued' => TaskCenterRowState.queued,
      'paused' => TaskCenterRowState.manuallyPaused,
      'completed' => TaskCenterRowState.completed,
      'failed' => TaskCenterRowState.failed,
      'canceled' || 'cancelled' => TaskCenterRowState.canceled,
      _ => TaskCenterRowState.queued,
    };
  }

  static String? _reasonForBackgroundJob(
    BackgroundMediaJob job,
    Map<String, String> jobKindById,
  ) {
    if (job.stale && !job.status.isActive) {
      if (job.isClosureOwned) {
        return job.staleReason != null && job.staleReason!.isNotEmpty
            ? '已失效（${job.staleReason}），请返回原功能重新触发'
            : '上游已变动，请返回原功能重新触发';
      }
      return job.staleReason != null && job.staleReason!.isNotEmpty
          ? '已失效（${job.staleReason}），可一键重跑'
          : '上游已变动，需一键重跑';
    }
    if (job.status == BackgroundMediaJobStatus.failed ||
        job.status == BackgroundMediaJobStatus.blockedByDependency) {
      final base = job.errorMessage != null && job.errorMessage!.isNotEmpty
          ? '失败：${job.errorMessage}'
          : '前置依赖失败，已阻断';
      if (job.isClosureOwned && !base.contains('请返回原功能重新触发')) {
        return '$base；请返回原功能重新触发';
      }
      return base;
    }
    if (job.waitReason == 'MANUALLY_PAUSED') {
      return '已手动暂停后台任务';
    }
    if (job.pauseReasons.isNotEmpty) {
      return job.pauseReasons.first.messageZh;
    }
    final wait = job.waitReason;
    if (wait != null && wait.isNotEmpty) {
      if (wait.startsWith('WAITING_DEPENDENCY:')) {
        final depId = wait.substring('WAITING_DEPENDENCY:'.length);
        final depLabel = jobKindById[depId] ?? depId;
        return '等待前置任务：$depLabel（$depId）';
      }
      if (wait.startsWith('RESOURCE_BUSY:')) {
        final slot = wait.substring('RESOURCE_BUSY:'.length);
        return '等待资源互斥：${_slotLabelZh(slot)}';
      }
      if (wait.startsWith('WRITE_LOCK_BUSY:')) {
        final lock = wait.substring('WRITE_LOCK_BUSY:'.length);
        return '等待片段写锁：$lock';
      }
      if (wait == 'RETRY_BACKOFF') {
        return '失败退避中，等待自动重试';
      }
      if (wait == 'INSUFFICIENT_DISK_BUDGET') {
        return SchedulerThrottleReason.insufficientDiskBudget.messageZh;
      }
      if (wait == 'EXPORT_ACTIVE_DEGRADED') {
        return '导出降级暂停：用户导出进行中';
      }
      if (wait.startsWith('BLOCKED_BY_DEPENDENCY:')) {
        final depId = wait.substring('BLOCKED_BY_DEPENDENCY:'.length);
        final depLabel = jobKindById[depId] ?? depId;
        return '等待依赖失败：$depLabel（$depId）';
      }
      if (wait.startsWith('RUNNER_UNAVAILABLE:')) {
        final detail = wait.substring('RUNNER_UNAVAILABLE:'.length);
        return '执行器不可用：$detail';
      }
      return wait;
    }
    return null;
  }

  static String _slotLabelZh(String slot) => switch (slot) {
        'cpuDecodeEncode' => 'CPU 编解码',
        'gpuOrNeural' => 'GPU / 神经网络',
        'diskIo' => '磁盘读写',
        'playbackExclusive' => '播放独占',
        'exportExclusive' => '导出独占',
        _ => slot,
      };
}
