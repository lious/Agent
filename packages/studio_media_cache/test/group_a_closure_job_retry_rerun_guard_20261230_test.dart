import 'dart:async';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

final class _CountingRunner implements BackgroundTaskRunner {
  int runCount = 0;
  final List<String> ranJobIds = [];

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    runCount++;
    ranJobIds.add(context.job.jobId);
    return BackgroundTaskRunResult(
      outputFingerprint: 'out:${context.job.fingerprint}',
    );
  }
}

SchedulerRuntimeSignals _idleSignals(DateTime now) => SchedulerRuntimeSignals(
      isPlaying: false,
      lastActivityAt: now.subtract(const Duration(seconds: 30)),
      now: now,
      batteryLevelPercent: 90,
      isCharging: true,
      thermalState: SchedulerThermalState.nominal,
      availableDiskBudgetBytes: 8 * 1024 * 1024 * 1024,
    );

TaskCenterItem _itemFor(BackgroundTaskCoordinator coordinator, String jobId) {
  final summary = TaskCenterSummary.build(
    schedulerSnapshot: coordinator.scheduler.snapshot(),
    isManuallyPaused: coordinator.isManuallyPaused,
  );
  return summary.items.singleWhere((item) => item.id == jobId);
}

void main() {
  final baseNow = DateTime.utc(2026, 12, 30, 10, 0, 0);

  BackgroundTaskCoordinator makeCoordinator({
    BackgroundTaskRunner? defaultRunner,
    Map<BackgroundTaskKind, BackgroundTaskRunner> runners = const {},
    IdleThrottlePolicy? policy,
  }) {
    final scheduler = BackgroundMediaJobScheduler(
      policy: policy,
      clock: () => baseNow,
    );
    final coordinator = BackgroundTaskCoordinator(
      scheduler: scheduler,
      runners: runners,
      defaultRunner: defaultRunner,
      clock: () => baseNow,
    );
    coordinator.applySignals(_idleSignals(baseNow));
    return coordinator;
  }

  group('T1 runScheduled tags closure ownership', () {
    test('writes _closureOwned without mutating caller metadata and keeps all 18 fields', () async {
      final coordinator = makeCoordinator();
      for (var i = 0; i < 7; i++) {
        coordinator.scheduler.advanceProjectGeneration(
          projectId: 'proj-1',
          cancelPrevious: false,
        );
      }
      final callerMeta = <String, String>{'titleZh': '胶片条', 'note': 'keep'};
      final hold = Completer<void>();
      String? seenId;
      final future = coordinator.runScheduled<String>(
        BackgroundMediaJobRequest(
          jobId: 'closure-fields',
          fingerprint: 'fp-closure-fields',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 2048,
          distanceToPlayheadMs: 120,
          createdAt: baseNow,
          sourceId: 'src-a',
          metadata: callerMeta,
          kind: BackgroundTaskKind.filmstrip,
          requiredResources: {TaskResourceSlot.diskIo},
          writeLocks: {'clip:clip-a'},
          targetClipId: 'clip-a',
          userConfirmedWriteback: true,
          projectId: 'proj-1',
          generation: 7,
          progressIndeterminate: true,
          userInitiated: true,
        ),
        (context) async {
          await hold.future;
          return 'ok';
        },
        onJobEnqueued: (id) => seenId = id,
      );

      expect(seenId, 'closure-fields');
      expect(callerMeta.containsKey(kBackgroundJobClosureOwnedMetaKey), isFalse);
      expect(callerMeta, {'titleZh': '胶片条', 'note': 'keep'});

      final job = coordinator.scheduler.job('closure-fields')!;
      expect(job.isClosureOwned, isTrue);
      expect(job.metadata[kBackgroundJobClosureOwnedMetaKey], 'true');
      expect(job.metadata['titleZh'], '胶片条');
      expect(job.metadata['note'], 'keep');
      expect(job.jobId, 'closure-fields');
      expect(job.fingerprint, 'fp-closure-fields');
      expect(job.priority, MediaJobPriority.selectedHighResProxy);
      expect(job.estimatedBytes, 2048);
      expect(job.distanceToPlayheadMs, 120);
      expect(job.createdAt.toUtc(), baseNow);
      expect(job.mergeOrigins, contains('src-a'));
      expect(job.kind, BackgroundTaskKind.filmstrip);
      expect(job.dependsOn, isEmpty);
      expect(job.requiredResources, {TaskResourceSlot.diskIo});
      expect(job.writeLocks, {'clip:clip-a'});
      expect(job.targetClipId, 'clip-a');
      expect(job.userConfirmedWriteback, isTrue);
      expect(job.projectId, 'proj-1');
      expect(job.generation, 7);
      expect(job.progressIndeterminate, isTrue);
      expect(job.userInitiated, isTrue);

      hold.complete();
      expect(await future, 'ok');
      expect(coordinator.scheduler.job('closure-fields')!.isClosureOwned, isTrue);
    });

    test('deduplicates a second runScheduled with the same fingerprint', () async {
      final coordinator = makeCoordinator();
      final hold = Completer<void>();
      var runs = 0;
      final first = coordinator.runScheduled<String>(
        BackgroundMediaJobRequest(
          jobId: 'dedup-1',
          fingerprint: 'fp-dedup',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.waveform,
        ),
        (context) async {
          runs++;
          await hold.future;
          return 'first';
        },
      );
      String? secondId;
      final second = coordinator.runScheduled<String>(
        BackgroundMediaJobRequest(
          fingerprint: 'fp-dedup',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.waveform,
        ),
        (context) async {
          runs++;
          return 'second';
        },
        onJobEnqueued: (id) => secondId = id,
      );
      expect(secondId, 'dedup-1');
      expect(
        coordinator.scheduler.snapshot().jobs.where((j) => j.fingerprint == 'fp-dedup'),
        hasLength(1),
      );
      hold.complete();
      expect(await first, 'first');
      expect(await second, 'first');
      expect(runs, 1);
    });
  });

  group('T2 failed closure job cannot be retried', () {
    test('hides retry and coordinator.retryFailed throws JOB_NOT_RERUNNABLE', () async {
      final coordinator = makeCoordinator();
      final future = coordinator.runScheduled<void>(
        BackgroundMediaJobRequest(
          jobId: 'closure-fail',
          fingerprint: 'fp-closure-fail',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.localAsr,
        ),
        (context) async {
          throw StateError('ASR_FAILED');
        },
      );
      await expectLater(future, throwsA(isA<StateError>()));
      final failed = coordinator.scheduler.job('closure-fail')!;
      expect(failed.status, BackgroundMediaJobStatus.failed);
      expect(failed.isClosureOwned, isTrue);

      final item = _itemFor(coordinator, 'closure-fail');
      expect(item.canRetry, isFalse);
      expect(item.reasonZh, contains('请返回原功能重新触发'));

      expect(
        () => coordinator.retryFailed('closure-fail'),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (e) => e.code,
            'code',
            BackgroundSchedulerErrorCode.jobNotRerunnable,
          ),
        ),
      );
      final after = coordinator.scheduler.job('closure-fail')!;
      expect(after.status, BackgroundMediaJobStatus.failed);
      expect(after.status, isNot(BackgroundMediaJobStatus.running));
    });
  });

  group('T3 stale closure job cannot be rerun', () {
    test('hides rerun and coordinator.rerunStaleJob throws without creating a job', () async {
      final coordinator = makeCoordinator();
      await coordinator.runScheduled<String>(
        BackgroundMediaJobRequest(
          jobId: 'closure-stale',
          fingerprint: 'fp-closure-stale',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.filmstrip,
          targetClipId: 'clip-a',
        ),
        (context) async => 'done',
      );
      coordinator.scheduler.markStale('closure-stale', reason: '素材已替换');
      final stale = coordinator.scheduler.job('closure-stale')!;
      expect(stale.stale, isTrue);
      expect(stale.status, BackgroundMediaJobStatus.completed);

      final item = _itemFor(coordinator, 'closure-stale');
      expect(item.canRerunStaleBackground, isFalse);
      expect(item.reasonZh, '已失效（素材已替换），请返回原功能重新触发');

      final beforeCount = coordinator.scheduler.snapshot().jobs.length;
      expect(
        () => coordinator.rerunStaleJob('closure-stale'),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (e) => e.code,
            'code',
            BackgroundSchedulerErrorCode.jobNotRerunnable,
          ),
        ),
      );
      expect(coordinator.scheduler.job('closure-stale')!.stale, isTrue);
      expect(coordinator.scheduler.snapshot().jobs.length, beforeCount);
    });
  });

  group('T4 bypassing coordinator cannot leave a closure job running', () {
    test('direct scheduler.retryFailed falls to failed and later jobs still run', () async {
      final generic = _CountingRunner();
      final coordinator = makeCoordinator(
        runners: {BackgroundTaskKind.highResProxy: generic},
        policy: IdleThrottlePolicy(idleConcurrency: 1),
      );
      final future = coordinator.runScheduled<void>(
        BackgroundMediaJobRequest(
          jobId: 'closure-bypass',
          fingerprint: 'fp-closure-bypass',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.highResProxy,
        ),
        (context) async {
          throw StateError('PROXY_CLOSURE_FAILED');
        },
      );
      await expectLater(future, throwsA(isA<StateError>()));
      expect(generic.runCount, 0);
      expect(
        coordinator.scheduler.job('closure-bypass')!.status,
        BackgroundMediaJobStatus.failed,
      );

      coordinator.scheduler.retryFailed('closure-bypass');
      coordinator.reconcileWithScheduler();
      await coordinator.waitForIdle();

      final orphan = coordinator.scheduler.job('closure-bypass')!;
      expect(orphan.status, BackgroundMediaJobStatus.failed);
      expect(orphan.status, isNot(BackgroundMediaJobStatus.running));
      expect(orphan.errorMessage, '闭包型任务缺少原调用上下文');
      expect(generic.runCount, 0);
      expect(generic.ranJobIds, isNot(contains('closure-bypass')));

      final item = _itemFor(coordinator, 'closure-bypass');
      expect(item.canRetry, isFalse);
      expect(item.reasonZh, contains('请返回原功能重新触发'));
      expect(
        '请返回原功能重新触发'.allMatches(item.reasonZh!).length,
        1,
      );

      final next = coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'normal-after-orphan',
          fingerprint: 'fp-normal-after-orphan',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.highResProxy,
        ),
      );
      await coordinator.waitForIdle();
      expect(
        coordinator.scheduler.job(next.job.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );
      expect(generic.ranJobIds, contains('normal-after-orphan'));
    });
  });

  group('T5 invalidation bridge skips closure lightweight requeue', () {
    test('active closure filmstrip is canceled and not requeued, regular enqueue still requeues', () async {
      final generic = _CountingRunner();
      final coordinator = makeCoordinator(
        runners: {BackgroundTaskKind.filmstrip: generic},
      );
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
      );

      final hold = Completer<void>();
      final closureFuture = coordinator.runScheduled<String>(
        BackgroundMediaJobRequest(
          jobId: 'closure-film',
          fingerprint: 'film-closure-v1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.filmstrip,
          targetClipId: 'clip-1',
        ),
        (context) async {
          await Future.any<void>([
            hold.future,
            context.cancellationToken.onCanceled,
          ]);
          return 'held';
        },
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        coordinator.scheduler.job('closure-film')!.status,
        BackgroundMediaJobStatus.running,
      );

      final closureChange = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: const {'clip-1'},
          projectRevision: 2,
          newFingerprintForJob: (job) => '${job.fingerprint}-rev2',
        ),
      );
      hold.complete();
      try {
        await closureFuture;
      } catch (_) {}
      await coordinator.waitForIdle();

      expect(
        coordinator.scheduler.job('closure-film')!.status,
        BackgroundMediaJobStatus.canceled,
      );
      expect(closureChange.requeuedLightweightJobIds, isEmpty);
      expect(
        coordinator.scheduler.snapshot().jobs.where(
          (j) => j.status == BackgroundMediaJobStatus.running,
        ),
        isEmpty,
      );
      expect(
        coordinator.scheduler.snapshot().jobs.where((j) => j.isClosureOwned),
        hasLength(1),
      );

      final regular = coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'regular-film',
          fingerprint: 'film-regular-v1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.filmstrip,
          targetClipId: 'clip-2',
        ),
      );
      await coordinator.waitForIdle();
      expect(
        coordinator.scheduler.job(regular.job.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );
      expect(coordinator.scheduler.job(regular.job.jobId)!.isClosureOwned, isFalse);

      final regularChange = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: const {'clip-2'},
          projectRevision: 3,
          newFingerprintForJob: (job) => '${job.fingerprint}-rev3',
        ),
      );
      await coordinator.waitForIdle();
      expect(regularChange.requeuedLightweightJobIds, hasLength(1));
      final requeued = coordinator.scheduler.job(
        regularChange.requeuedLightweightJobIds.single,
      )!;
      expect(requeued.fingerprint, 'film-regular-v1-rev3');
      expect(requeued.isClosureOwned, isFalse);
      expect(requeued.status, BackgroundMediaJobStatus.completed);
    });

    test('undo cache reuse still clears stale on a completed closure job', () async {
      final coordinator = makeCoordinator();
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
      );
      await coordinator.runScheduled<String>(
        BackgroundMediaJobRequest(
          jobId: 'closure-undo',
          fingerprint: 'film-undo-v1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.filmstrip,
          targetClipId: 'clip-undo',
        ),
        (context) async => 'cached',
      );
      expect(bridge.hasCachedArtifact('film-undo-v1'), isTrue);

      final invalidated = bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: {'clip-undo'},
          projectRevision: 2,
        ),
      );
      expect(invalidated.requeuedLightweightJobIds, isEmpty);
      expect(coordinator.scheduler.job('closure-undo')!.stale, isTrue);

      final reused = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: const {'clip-undo'},
          projectRevision: 1,
          newFingerprintForJob: (job) => 'film-undo-v1',
        ),
      );
      expect(reused.reusedFromCacheJobIds, contains('closure-undo'));
      expect(reused.requeuedLightweightJobIds, isEmpty);
      expect(coordinator.scheduler.job('closure-undo')!.stale, isFalse);
      expect(
        coordinator.scheduler.snapshot().jobs.where(
          (j) => j.status == BackgroundMediaJobStatus.running,
        ),
        isEmpty,
      );
    });
  });

  group('T6 non-closure jobs keep retry and rerun behavior', () {
    test('failed and stale regular jobs keep buttons, actions, and Chinese reasons', () async {
      final generic = _CountingRunner();
      final coordinator = makeCoordinator(defaultRunner: generic);
      final failedJob = coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'regular-fail',
          fingerprint: 'fp-regular-fail',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.highResProxy,
        ),
      );
      coordinator.scheduler.fail(failedJob.job.jobId, 'CODEC_INIT_FAILED');
      final failedItem = _itemFor(coordinator, 'regular-fail');
      expect(failedItem.canRetry, isTrue);
      expect(failedItem.reasonZh, '失败：CODEC_INIT_FAILED');

      final retried = coordinator.retryFailed('regular-fail');
      await coordinator.waitForIdle();
      expect(retried.jobId, 'regular-fail');
      expect(
        coordinator.scheduler.job('regular-fail')!.status,
        BackgroundMediaJobStatus.completed,
      );

      final staleJob = coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'regular-stale',
          fingerprint: 'fp-regular-stale',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.filmstrip,
          targetClipId: 'clip-stale',
        ),
      );
      await coordinator.waitForIdle();
      coordinator.scheduler.markStale(staleJob.job.jobId, reason: '上游已改');
      final staleItem = _itemFor(coordinator, 'regular-stale');
      expect(staleItem.canRerunStaleBackground, isTrue);
      expect(staleItem.reasonZh, '已失效（上游已改），可一键重跑');

      final rerun = coordinator.rerunStaleJob('regular-stale');
      await coordinator.waitForIdle();
      expect(coordinator.scheduler.job('regular-stale')!.stale, isFalse);
      expect(rerun.job.isClosureOwned, isFalse);
      expect(
        coordinator.scheduler.job(rerun.job.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );

      final noReason = coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'regular-stale-noreason',
          fingerprint: 'fp-regular-stale-noreason',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 512,
          kind: BackgroundTaskKind.waveform,
        ),
      );
      await coordinator.waitForIdle();
      coordinator.scheduler.markStale(noReason.job.jobId);
      final noReasonItem = _itemFor(coordinator, 'regular-stale-noreason');
      expect(noReasonItem.canRerunStaleBackground, isTrue);
      expect(noReasonItem.reasonZh, '上游已变动，需一键重跑');
    });
  });
}
