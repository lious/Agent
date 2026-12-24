import 'dart:async';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

void main() {
  DateTime t(int seconds) => DateTime.utc(2026, 12, 24, 12, 0, 0).add(
        Duration(seconds: seconds),
      );

  SchedulerRuntimeSignals idleSignals({
    required DateTime now,
    bool isPlaying = false,
    DateTime? lastActivityAt,
    int availableDiskBudgetBytes = 10 * 1024 * 1024,
  }) {
    return SchedulerRuntimeSignals(
      isPlaying: isPlaying,
      lastActivityAt: lastActivityAt ?? now.subtract(const Duration(seconds: 10)),
      now: now,
      batteryLevelPercent: 85,
      isCharging: true,
      thermalState: SchedulerThermalState.nominal,
      availableDiskBudgetBytes: availableDiskBudgetBytes,
    );
  }

  group('B1 Task Kind -> Priority Weight Mapping', () {
    test('preserves existing 4 MediaJobPriority tiers and wireNames', () {
      expect(
        MediaJobPriority.values.map((e) => e.wireName).toList(),
        [
          'playheadDirtyPrerender',
          'selectedHighResProxy',
          'projectBackgroundProxy',
          'remotePrerender',
        ],
      );
    });

    test('breaks ties within the same MediaJobPriority by BackgroundTaskKind weight', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 1),
        clock: () => now,
      );

      // Enqueue lower-weight kinds first, higher-weight kind last in the same tier.
      final aiJob = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'ai-1',
          fingerprint: 'fp-ai',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.aiCutout,
          estimatedBytes: 100,
        ),
      );
      final proxyJob = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'proxy-1',
          fingerprint: 'fp-proxy',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.highResProxy,
          estimatedBytes: 100,
        ),
      );
      final prerenderJob = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'pre-1',
          fingerprint: 'fp-pre',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.smartPreRender,
          estimatedBytes: 100,
        ),
      );

      expect(
        BackgroundTaskKind.smartPreRender.priorityWeight,
        greaterThan(BackgroundTaskKind.highResProxy.priorityWeight),
      );
      expect(
        BackgroundTaskKind.highResProxy.priorityWeight,
        greaterThan(BackgroundTaskKind.aiCutout.priorityWeight),
      );

      // Apply signals: smartPreRender (weight 90) runs first despite being enqueued last.
      scheduler.applySignals(idleSignals(now: now));
      expect(
        scheduler.job(prerenderJob.job.jobId)!.status,
        BackgroundMediaJobStatus.running,
      );
      expect(
        scheduler.job(proxyJob.job.jobId)!.status,
        BackgroundMediaJobStatus.queued,
      );
      expect(
        scheduler.job(aiJob.job.jobId)!.status,
        BackgroundMediaJobStatus.queued,
      );

      // Complete smartPreRender -> highResProxy (weight 70) runs next.
      scheduler.complete(prerenderJob.job.jobId);
      expect(
        scheduler.job(proxyJob.job.jobId)!.status,
        BackgroundMediaJobStatus.running,
      );
      expect(
        scheduler.job(aiJob.job.jobId)!.status,
        BackgroundMediaJobStatus.queued,
      );

      // Complete highResProxy -> aiCutout (weight 50) runs last.
      scheduler.complete(proxyJob.job.jobId);
      expect(
        scheduler.job(aiJob.job.jobId)!.status,
        BackgroundMediaJobStatus.running,
      );
    });
  });

  group('B1 DAG Dependencies & Cycle Detection', () {
    test('holds downstream queued until upstream completes in topological order', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      final stem = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'stem-1',
          fingerprint: 'fp-stem',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.aiStemSplit,
          estimatedBytes: 100,
        ),
      );
      final asr = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'asr-1',
          fingerprint: 'fp-asr',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.localAsr,
          dependsOn: const ['stem-1'],
          estimatedBytes: 100,
        ),
      );

      expect(scheduler.job(stem.job.jobId)!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job(asr.job.jobId)!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job(asr.job.jobId)!.waitReason, 'WAITING_DEPENDENCY:stem-1');

      scheduler.complete('stem-1');
      expect(scheduler.job('asr-1')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('asr-1')!.waitReason, isNull);
    });

    test('rejects unknown dependency and dependency cycles with stable error codes', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      // Unknown dependency
      expect(
        () => scheduler.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'j-bad',
            fingerprint: 'fp-bad',
            priority: MediaJobPriority.selectedHighResProxy,
            dependsOn: const ['does-not-exist'],
            estimatedBytes: 10,
          ),
        ),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (e) => e.code,
            'code',
            BackgroundSchedulerErrorCode.dependencyNotFound,
          ),
        ),
      );

      // Self-cycle
      expect(
        () => scheduler.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'self-1',
            fingerprint: 'fp-self',
            priority: MediaJobPriority.selectedHighResProxy,
            dependsOn: const ['self-1'],
            estimatedBytes: 10,
          ),
        ),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (e) => e.code,
            'code',
            BackgroundSchedulerErrorCode.taskDependencyCycle,
          ),
        ),
      );

      // Multi-hop cycle: A -> B -> C -> A via addDependency
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'A',
          fingerprint: 'fp-A',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 10,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'B',
          fingerprint: 'fp-B',
          priority: MediaJobPriority.selectedHighResProxy,
          dependsOn: const ['A'],
          estimatedBytes: 10,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'C',
          fingerprint: 'fp-C',
          priority: MediaJobPriority.selectedHighResProxy,
          dependsOn: const ['B'],
          estimatedBytes: 10,
        ),
      );

      expect(
        () => scheduler.addDependency('A', 'C'),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (e) => e.code,
            'code',
            BackgroundSchedulerErrorCode.taskDependencyCycle,
          ),
        ),
      );
    });

    test('propagates blockedByDependency when upstream fails or is canceled', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'up',
          fingerprint: 'fp-up',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 10,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'mid',
          fingerprint: 'fp-mid',
          priority: MediaJobPriority.selectedHighResProxy,
          dependsOn: const ['up'],
          estimatedBytes: 10,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'leaf',
          fingerprint: 'fp-leaf',
          priority: MediaJobPriority.selectedHighResProxy,
          dependsOn: const ['mid'],
          estimatedBytes: 10,
        ),
      );

      scheduler.fail('up', 'decode failed');
      expect(scheduler.job('up')!.status, BackgroundMediaJobStatus.failed);
      expect(scheduler.job('mid')!.status, BackgroundMediaJobStatus.blockedByDependency);
      expect(scheduler.job('leaf')!.status, BackgroundMediaJobStatus.blockedByDependency);
    });
  });

  group('B1 Resource Mutex, Write Locks & Export Degradation', () {
    test('serializes gpuOrNeural AI jobs by queueing instead of rejecting', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'ai-asr',
          fingerprint: 'fp-asr',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.localAsr,
          estimatedBytes: 100,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'ai-cutout',
          fingerprint: 'fp-cutout',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.aiCutout,
          estimatedBytes: 100,
        ),
      );

      expect(scheduler.job('ai-asr')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('ai-cutout')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('ai-cutout')!.waitReason, 'RESOURCE_BUSY:gpuOrNeural');

      scheduler.complete('ai-asr');
      expect(scheduler.job('ai-cutout')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('ai-cutout')!.waitReason, isNull);
    });

    test('enforces per-clip write locks while allowing concurrent read-only tasks', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      // Two read-only tasks on same clip run concurrently.
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'film-1',
          fingerprint: 'fp-film',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.filmstrip,
          targetClipId: 'clip-1',
          estimatedBytes: 100,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'wave-1',
          fingerprint: 'fp-wave',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.waveform,
          targetClipId: 'clip-1',
          estimatedBytes: 100,
        ),
      );
      expect(scheduler.job('film-1')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('wave-1')!.status, BackgroundMediaJobStatus.running);
      scheduler.complete('film-1');
      scheduler.complete('wave-1');

      // Two writers on same clip are mutually exclusive.
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'write-a',
          fingerprint: 'fp-wa',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          writeLocks: const {'clip:clip-1'},
          estimatedBytes: 100,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'write-b',
          fingerprint: 'fp-wb',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.aiCutout,
          writeLocks: const {'clip:clip-1'},
          estimatedBytes: 100,
        ),
      );
      expect(scheduler.job('write-a')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('write-b')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('write-b')!.waitReason, 'WRITE_LOCK_BUSY:clip:clip-1');

      scheduler.complete('write-a');
      expect(scheduler.job('write-b')!.status, BackgroundMediaJobStatus.running);
    });

    test('degrades low-priority background work while exportExclusive is active and restores after', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'bg-proxy',
          fingerprint: 'fp-bg',
          priority: MediaJobPriority.projectBackgroundProxy,
          kind: BackgroundTaskKind.highResProxy,
          estimatedBytes: 100,
        ),
      );
      expect(scheduler.job('bg-proxy')!.status, BackgroundMediaJobStatus.running);

      // Enqueue high-priority export job
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'exp-1',
          fingerprint: 'fp-exp',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.exportRender,
          estimatedBytes: 100,
        ),
      );
      expect(scheduler.job('exp-1')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('bg-proxy')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('bg-proxy')!.waitReason, 'EXPORT_ACTIVE_DEGRADED');

      scheduler.complete('exp-1');
      expect(scheduler.job('bg-proxy')!.status, BackgroundMediaJobStatus.running);
    });

    test('remotePrerender does not consume local cpuDecodeEncode or gpuOrNeural slots', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'cpu-1',
          fingerprint: 'fp-c1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.filmstrip,
          estimatedBytes: 50,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'cpu-2',
          fingerprint: 'fp-c2',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.waveform,
          estimatedBytes: 50,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'remote-1',
          fingerprint: 'fp-r1',
          priority: MediaJobPriority.remotePrerender,
          kind: BackgroundTaskKind.remotePrerender,
          estimatedBytes: 0,
        ),
      );

      expect(scheduler.job('cpu-1')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('cpu-2')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('remote-1')!.status, BackgroundMediaJobStatus.running);
    });
  });

  group('B1 Change-Domain Invalidation & Stale Marking', () {
    test('captionTextOrStyle does NOT invalidate video prerender/proxy/export caches (zero burn-in)', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'pre-1',
          fingerprint: 'fp-pre',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          targetClipId: 'clip-1',
          estimatedBytes: 100,
        ),
      );
      scheduler.complete('pre-1');

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'cap-1',
          fingerprint: 'fp-cap',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.captionDelivery,
          targetClipId: 'clip-1',
          estimatedBytes: 10,
        ),
      );
      scheduler.complete('cap-1');

      final report = scheduler.invalidateByDomain(
        const ChangeEvent(
          domain: ChangeDomain.captionTextOrStyle,
          affectedClipIds: {'clip-1'},
        ),
      );

      expect(report.staleJobIds, ['cap-1']);
      expect(scheduler.job('pre-1')!.stale, isFalse);
      expect(scheduler.job('cap-1')!.stale, isTrue);
    });

    test('audioGain does NOT invalidate waveform, only prerender and export', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'wave-1',
          fingerprint: 'fp-wave',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.waveform,
          targetClipId: 'clip-1',
          estimatedBytes: 10,
        ),
      );
      scheduler.complete('wave-1');

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'pre-1',
          fingerprint: 'fp-pre',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          targetClipId: 'clip-1',
          estimatedBytes: 10,
        ),
      );
      scheduler.complete('pre-1');

      final report = scheduler.invalidateByDomain(
        const ChangeEvent(
          domain: ChangeDomain.audioGain,
          affectedClipIds: {'clip-1'},
        ),
      );

      expect(report.staleJobIds, contains('pre-1'));
      expect(report.staleJobIds, isNot(contains('wave-1')));
      expect(scheduler.job('wave-1')!.stale, isFalse);
      expect(scheduler.job('pre-1')!.stale, isTrue);
    });

    test('medium tasks default to stale + one-click rerun; export never auto-reruns', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'proxy-1',
          fingerprint: 'fp-proxy-v1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.highResProxy,
          targetClipId: 'clip-1',
          estimatedBytes: 100,
        ),
      );
      scheduler.complete('proxy-1');

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'exp-1',
          fingerprint: 'fp-exp-v1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.exportRender,
          targetClipId: 'clip-1',
          estimatedBytes: 100,
        ),
      );
      scheduler.complete('exp-1');

      final report = scheduler.invalidateByDomain(
        const ChangeEvent(
          domain: ChangeDomain.videoEffect,
          affectedClipIds: {'clip-1'},
        ),
      );

      expect(report.staleJobIds, containsAll(['proxy-1', 'exp-1']));
      expect(report.autoRescheduleJobIds, isEmpty);
      expect(report.exportStaleJobIds, ['exp-1']);
      expect(scheduler.job('proxy-1')!.stale, isTrue);
      expect(scheduler.job('exp-1')!.stale, isTrue);

      // One-click rerun creates fresh active job with new fingerprint and clears old stale flag
      now = t(5);
      final rerun = scheduler.rerunStaleJob(
        'proxy-1',
        newFingerprint: 'fp-proxy-v2',
      );
      expect(rerun.job.fingerprint, 'fp-proxy-v2');
      expect(rerun.job.stale, isFalse);
      expect(rerun.job.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('proxy-1')!.stale, isFalse);
    });

    test('optional autoRescheduleMediumOnIdle skips userConfirmedWriteback AI jobs', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        invalidationPolicy: const InvalidationPolicy(
          autoRescheduleMediumOnIdle: true,
        ),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'asr-confirmed',
          fingerprint: 'fp-asr-c',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.localAsr,
          targetClipId: 'clip-1',
          userConfirmedWriteback: true,
          estimatedBytes: 100,
        ),
      );
      scheduler.complete('asr-confirmed');

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'proxy-auto',
          fingerprint: 'fp-proxy-a',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.highResProxy,
          targetClipId: 'clip-1',
          estimatedBytes: 100,
        ),
      );
      scheduler.complete('proxy-auto');

      final report = scheduler.invalidateByDomain(
        const ChangeEvent(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: {'clip-1'},
        ),
      );

      expect(report.staleJobIds, containsAll(['asr-confirmed', 'proxy-auto']));
      expect(report.autoRescheduleJobIds, ['proxy-auto']);
      expect(report.autoRescheduleJobIds, isNot(contains('asr-confirmed')));
    });
  });

  group('B1 Structured Throttle Reason Reporting & Injectable Clock', () {
    test('reports structured Chinese throttle summary during playback and clears after 5s idle', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 2),
        clock: () => now,
      );

      // Enqueue works without explicit createdAt or prior signals when clock is injected!
      final enq = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-1',
          fingerprint: 'fp-1',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 100,
        ),
      );
      expect(enq.job.createdAt, t(0));

      scheduler.applySignals(idleSignals(now: now, isPlaying: true, lastActivityAt: now));
      final playingSnap = scheduler.snapshot();
      expect(playingSnap.jobs.first.status, BackgroundMediaJobStatus.paused);
      expect(playingSnap.primaryThrottleReason, SchedulerThrottleReason.playbackActive);
      expect(playingSnap.hudThrottleSummaryZh, '播放中已暂停后台任务');

      // Stop playback, wait 5s idle
      now = t(5);
      scheduler.applySignals(idleSignals(now: now, isPlaying: false, lastActivityAt: t(0)));
      final idleSnap = scheduler.snapshot();
      expect(idleSnap.jobs.first.status, BackgroundMediaJobStatus.running);
      expect(idleSnap.primaryThrottleReason, SchedulerThrottleReason.none);
      expect(idleSnap.hudThrottleSummaryZh, isNull);
    });
  });

  group('B1 BackgroundTaskCoordinator Real Execution Layer', () {
    test('executes runners in DAG order, updates progress, and completes chain', () async {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      final executionOrder = <String>[];
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        clock: () => now,
        defaultRunner: _FakeTaskRunner((ctx) async {
          executionOrder.add('start:${ctx.job.jobId}');
          ctx.reportProgress(0.5);
          await Future<void>.delayed(Duration.zero);
          executionOrder.add('end:${ctx.job.jobId}');
          return const BackgroundTaskRunResult();
        }),
      );

      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'step-1',
          fingerprint: 'fp-1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.aiStemSplit,
          estimatedBytes: 100,
        ),
      );
      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'step-2',
          fingerprint: 'fp-2',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.localAsr,
          dependsOn: const ['step-1'],
          estimatedBytes: 100,
        ),
      );

      await coordinator.waitForIdle();

      expect(executionOrder, ['start:step-1', 'end:step-1', 'start:step-2', 'end:step-2']);
      expect(scheduler.job('step-1')!.status, BackgroundMediaJobStatus.completed);
      expect(scheduler.job('step-1')!.progress, 1.0);
      expect(scheduler.job('step-2')!.status, BackgroundMediaJobStatus.completed);
      expect(scheduler.job('step-2')!.progress, 1.0);
    });

    test('retries failures with exponential backoff up to maxAttempts then fails and blocks downstream', () async {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 2),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      var attempts = 0;
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        clock: () => now,
        retryPolicy: const RetryPolicy(
          maxAttempts: 3,
          initialDelay: Duration(seconds: 2),
          backoffMultiplier: 2.0,
          maxDelay: Duration(seconds: 30),
        ),
        defaultRunner: _FakeTaskRunner((ctx) async {
          attempts += 1;
          throw StateError('transient failure #$attempts');
        }),
      );

      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'flaky',
          fingerprint: 'fp-flaky',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 50,
        ),
      );
      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'after-flaky',
          fingerprint: 'fp-after',
          priority: MediaJobPriority.selectedHighResProxy,
          dependsOn: const ['flaky'],
          estimatedBytes: 50,
        ),
      );

      // Attempt 1 fails -> queued with backoff 2s
      await coordinator.waitForIdle();
      expect(attempts, 1);
      expect(scheduler.job('flaky')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('flaky')!.attempt, 1);
      expect(scheduler.job('flaky')!.waitReason, 'RETRY_BACKOFF');
      expect(scheduler.job('flaky')!.nextRetryAt, t(2));

      // Advance 1s: still waiting backoff
      now = t(1);
      coordinator.applySignals(idleSignals(now: now));
      await coordinator.waitForIdle();
      expect(attempts, 1);

      // Advance to t(2): Attempt 2 runs and fails -> backoff 4s (t(6))
      now = t(2);
      coordinator.applySignals(idleSignals(now: now));
      await coordinator.waitForIdle();
      expect(attempts, 2);
      expect(scheduler.job('flaky')!.attempt, 2);
      expect(scheduler.job('flaky')!.nextRetryAt, t(6));

      // Advance to t(6): Attempt 3 runs and fails -> terminal failed + downstream blockedByDependency
      now = t(6);
      coordinator.applySignals(idleSignals(now: now));
      await coordinator.waitForIdle();
      expect(attempts, 3);
      expect(scheduler.job('flaky')!.status, BackgroundMediaJobStatus.failed);
      expect(scheduler.job('after-flaky')!.status, BackgroundMediaJobStatus.blockedByDependency);
    });

    test('triggers cancellation token cleanup on cancel and never retries canceled job', () async {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 2),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      final started = Completer<void>();
      var cleanupCalled = false;
      var runCount = 0;

      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        clock: () => now,
        retryPolicy: const RetryPolicy(maxAttempts: 3),
        defaultRunner: _FakeTaskRunner((ctx) async {
          runCount += 1;
          ctx.cancellationToken.addListener(() {
            cleanupCalled = true;
          });
          if (!started.isCompleted) started.complete();
          await ctx.cancellationToken.onCanceled;
          throw StateError('canceled');
        }),
      );

      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'cancel-me',
          fingerprint: 'fp-cancel',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 50,
        ),
      );

      await started.future;
      coordinator.cancel('cancel-me');
      await coordinator.waitForIdle();

      expect(cleanupCalled, isTrue);
      expect(runCount, 1);
      expect(scheduler.job('cancel-me')!.status, BackgroundMediaJobStatus.canceled);
    });

    test('pauses in-flight non-cooperative runner on playback and restarts on idle resume', () async {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 2),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      final firstStarted = Completer<void>();
      var runCount = 0;
      var firstCanceled = false;

      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        clock: () => now,
        defaultRunner: _FakeTaskRunner((ctx) async {
          runCount += 1;
          if (runCount == 1) {
            ctx.cancellationToken.addListener(() => firstCanceled = true);
            firstStarted.complete();
            await ctx.cancellationToken.onCanceled;
            return const BackgroundTaskRunResult();
          }
          ctx.reportProgress(1.0);
          return const BackgroundTaskRunResult();
        }),
      );

      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'pausable',
          fingerprint: 'fp-pause',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 50,
        ),
      );

      await firstStarted.future;
      // Playback starts -> pause in-flight runner
      now = t(1);
      coordinator.applySignals(idleSignals(now: now, isPlaying: true, lastActivityAt: now));
      await coordinator.waitForIdle();
      expect(firstCanceled, isTrue);
      expect(scheduler.job('pausable')!.status, BackgroundMediaJobStatus.paused);

      // Playback stops + 5s idle -> restarts and completes
      now = t(6);
      coordinator.applySignals(idleSignals(now: now, isPlaying: false, lastActivityAt: t(1)));
      await coordinator.waitForIdle();
      expect(runCount, 2);
      expect(scheduler.job('pausable')!.status, BackgroundMediaJobStatus.completed);
    });
  });

  group('B1 Canonical JSON Round-Trip', () {
    test('round-trips extended B1 fields byte-identically', () {
      var now = t(0);
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => now,
      );
      scheduler.applySignals(idleSignals(now: now));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'up-1',
          fingerprint: 'fp-up-1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.aiStemSplit,
          targetClipId: 'clip-1',
          writeLocks: const {'clip:clip-1'},
          estimatedBytes: 128,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'down-1',
          fingerprint: 'fp-down-1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.localAsr,
          dependsOn: const ['up-1'],
          targetClipId: 'clip-1',
          userConfirmedWriteback: true,
          estimatedBytes: 64,
        ),
      );
      scheduler.markStale('up-1', reason: 'CHANGE_DOMAIN:audioSourceOrStem');

      final jsonA = scheduler.toCanonicalJson();
      final restored = BackgroundMediaJobScheduler.fromCanonicalJson(jsonA);
      final jsonB = restored.toCanonicalJson();

      expect(jsonB, jsonA);
      expect(restored.job('up-1')!.stale, isTrue);
      expect(restored.job('down-1')!.dependsOn, ['up-1']);
      expect(restored.job('down-1')!.userConfirmedWriteback, isTrue);
    });
  });
}

final class _FakeTaskRunner implements BackgroundTaskRunner {
  _FakeTaskRunner(this._fn);

  final Future<BackgroundTaskRunResult> Function(BackgroundTaskContext context) _fn;

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) => _fn(context);
}
