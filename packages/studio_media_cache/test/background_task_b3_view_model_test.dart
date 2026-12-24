import 'dart:io';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

SchedulerRuntimeSignals _idleSignals(DateTime now) => SchedulerRuntimeSignals(
      now: now,
      isPlaying: false,
      lastActivityAt: now.subtract(const Duration(seconds: 10)),
      batteryLevelPercent: 85,
      isCharging: true,
      thermalState: SchedulerThermalState.nominal,
      availableDiskBudgetBytes: 1024 * 1024 * 1024,
    );

SchedulerRuntimeSignals _playingSignals(DateTime now) => SchedulerRuntimeSignals(
      now: now,
      isPlaying: true,
      lastActivityAt: now,
      batteryLevelPercent: 85,
      isCharging: true,
      thermalState: SchedulerThermalState.nominal,
      availableDiskBudgetBytes: 1024 * 1024 * 1024,
    );

void main() {
  final t0 = DateTime.utc(2026, 12, 24, 12, 0, 0);

  group('BackgroundMediaJobScheduler B3 interactive controls', () {
    test('pauseScheduler and resumeScheduler pause/resume active jobs with MANUALLY_PAUSED reason', () {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      scheduler.applySignals(_idleSignals(t0));
      final r = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-thumb',
          fingerprint: 'fp-thumb-1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.filmstrip,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(r.job.status, BackgroundMediaJobStatus.running);
      expect(scheduler.isManuallyPaused, isFalse);

      scheduler.pauseScheduler();
      expect(scheduler.isManuallyPaused, isTrue);
      final paused = scheduler.job('job-thumb')!;
      expect(paused.status, BackgroundMediaJobStatus.paused);
      expect(paused.waitReason, 'MANUALLY_PAUSED');

      scheduler.resumeScheduler();
      expect(scheduler.isManuallyPaused, isFalse);
      final resumed = scheduler.job('job-thumb')!;
      expect(resumed.status, BackgroundMediaJobStatus.running);
      expect(resumed.waitReason, isNull);
    });

    test('retryFailed moves a failed job back to active scheduling and clears error', () {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      scheduler.applySignals(_idleSignals(t0));
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-proxy',
          fingerprint: 'fp-proxy-1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.highResProxy,
          estimatedBytes: 2048,
          createdAt: t0,
        ),
      );
      scheduler.fail('job-proxy', 'TRANSCODE_ERROR');
      expect(scheduler.job('job-proxy')!.status, BackgroundMediaJobStatus.failed);

      final retried = scheduler.retryFailed('job-proxy');
      expect(retried.status, BackgroundMediaJobStatus.running);
      expect(retried.errorMessage, isNull);
      expect(retried.progress, 0.0);
    });

    test('clearFinished removes completed and canceled jobs while preserving active dependency targets', () {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      scheduler.applySignals(_idleSignals(t0));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-done-orphan',
          fingerprint: 'fp-done-orphan',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.waveform,
          estimatedBytes: 512,
          createdAt: t0,
        ),
      );
      scheduler.complete('job-done-orphan');

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-canceled',
          fingerprint: 'fp-canceled',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.filmstrip,
          estimatedBytes: 512,
          createdAt: t0,
        ),
      );
      scheduler.cancel('job-canceled');

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-upstream-done',
          fingerprint: 'fp-up-done',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.aiStemSplit,
          estimatedBytes: 512,
          createdAt: t0,
        ),
      );
      scheduler.complete('job-upstream-done');

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-downstream-active',
          fingerprint: 'fp-down-active',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.localAsr,
          dependsOn: const ['job-upstream-done'],
          estimatedBytes: 512,
          createdAt: t0,
        ),
      );

      final removed = scheduler.clearFinished();
      expect(removed, 2);
      expect(scheduler.job('job-done-orphan'), isNull);
      expect(scheduler.job('job-canceled'), isNull);
      expect(scheduler.job('job-upstream-done'), isNotNull);
      expect(scheduler.job('job-downstream-active'), isNotNull);
    });
  });

  group('TaskCenterSummary view model', () {
    test('builds counts, CapCut Chinese labels, dependency/mutex reasons, playback pause and stale export flags', () {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      scheduler.applySignals(_idleSignals(t0));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-stem',
          fingerprint: 'fp-stem',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.aiStemSplit,
          targetClipId: 'clip-1',
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.updateProgress('job-stem', 0.5);

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-asr',
          fingerprint: 'fp-asr',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.localAsr,
          dependsOn: const ['job-stem'],
          targetClipId: 'clip-1',
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-archive',
          fingerprint: 'fp-archive',
          priority: MediaJobPriority.projectBackgroundProxy,
          kind: BackgroundTaskKind.projectArchive,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );

      final summary = TaskCenterSummary.build(
        schedulerSnapshot: scheduler.snapshot(),
        isManuallyPaused: scheduler.isManuallyPaused,
        exportJobs: const [
          TaskCenterExportEntry(
            id: 'exp-1',
            outputName: 'final_cut.mp4',
            statusWire: 'queued',
            progress: 0.0,
            isStale: true,
          ),
        ],
      );

      expect(summary.runningCount, 2);
      expect(summary.queuedCount, 2);
      expect(summary.staleExportCount, 1);
      expect(summary.totalCount, 4);

      final asrItem = summary.items.firstWhere((e) => e.id == 'job-asr');
      expect(asrItem.kindLabelZh, '本地字幕识别');
      expect(asrItem.state, TaskCenterRowState.queued);
      expect(asrItem.state.labelZh, '排队中');
      expect(asrItem.reasonZh, contains('等待前置任务'));

      final archiveItem = summary.items.firstWhere((e) => e.id == 'job-archive');
      expect(archiveItem.kindLabelZh, '工程归档');

      final exportItem = summary.items.firstWhere((e) => e.id == 'exp-1');
      expect(exportItem.kindLabelZh, '导出渲染');
      expect(exportItem.state, TaskCenterRowState.stale);
      expect(exportItem.state.labelZh, '已失效');
      expect(exportItem.canReenqueueStale, isTrue);
      expect(exportItem.reasonZh, contains('工程已改，需重新入队'));

      expect(summary.filteredItems(TaskCenterFilter.stale).map((e) => e.id), ['exp-1']);
      expect(summary.filteredItems(TaskCenterFilter.running).length, 2);

      // Switch to playback active -> pausedForPlaybackCount > 0 and HUD summary set
      scheduler.applySignals(_playingSignals(t0.add(const Duration(seconds: 1))));
      final pausedSummary = TaskCenterSummary.build(
        schedulerSnapshot: scheduler.snapshot(),
        isManuallyPaused: scheduler.isManuallyPaused,
      );
      expect(pausedSummary.isPlaybackPaused, isTrue);
      expect(pausedSummary.pausedForPlaybackCount, 3);
      expect(pausedSummary.hudSummaryZh, '播放中已暂停后台任务');
      expect(
        pausedSummary.items.every((e) => e.state == TaskCenterRowState.playbackPaused),
        isTrue,
      );
    });

    test('scheduler directory remains strictly Web-safe pure Dart', () {
      final dir = Directory('lib/src/scheduler');
      final dartFiles = dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();
      expect(dartFiles, isNotEmpty);
      final forbidden = RegExp(
        r"dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/|Timer.",
      );
      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        expect(
          forbidden.hasMatch(content),
          isFalse,
          reason: 'Forbidden import/Timer in ${file.path}',
        );
      }
    });
  });
}
