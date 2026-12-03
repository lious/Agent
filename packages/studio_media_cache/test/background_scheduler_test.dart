import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 3, 12);

  IdleThrottlePolicy policy({
    int idleConcurrency = 2,
    int playbackConcurrency = 0,
    int idleResumeSeconds = 10,
    int lowBatteryThresholdPercent = 20,
    int? fairThermalMaxConcurrency = 1,
    int minAvailableDiskBudgetBytes = 0,
  }) {
    return IdleThrottlePolicy(
      idleConcurrency: idleConcurrency,
      playbackConcurrency: playbackConcurrency,
      idleResumeDelay: Duration(seconds: idleResumeSeconds),
      lowBatteryThresholdPercent: lowBatteryThresholdPercent,
      fairThermalMaxConcurrency: fairThermalMaxConcurrency,
      minAvailableDiskBudgetBytes: minAvailableDiskBudgetBytes,
    );
  }

  SchedulerRuntimeSignals signals({
    DateTime? now,
    DateTime? lastActivityAt,
    bool isPlaying = false,
    int batteryLevelPercent = 80,
    bool isCharging = false,
    SchedulerThermalState thermalState = SchedulerThermalState.nominal,
    int availableDiskBudgetBytes = 10 * 1024 * 1024 * 1024,
  }) {
    final current = now ?? t0;
    return SchedulerRuntimeSignals(
      isPlaying: isPlaying,
      lastActivityAt: lastActivityAt ??
          current.subtract(const Duration(seconds: 30)),
      now: current,
      batteryLevelPercent: batteryLevelPercent,
      isCharging: isCharging,
      thermalState: thermalState,
      availableDiskBudgetBytes: availableDiskBudgetBytes,
    );
  }

  BackgroundMediaJobRequest request({
    String? jobId,
    required String fingerprint,
    MediaJobPriority priority = MediaJobPriority.projectBackgroundProxy,
    int estimatedBytes = 1024,
    int? distanceToPlayheadMs,
    DateTime? createdAt,
    String? sourceId,
    Map<String, String> metadata = const {},
  }) {
    return BackgroundMediaJobRequest(
      jobId: jobId,
      fingerprint: fingerprint,
      priority: priority,
      estimatedBytes: estimatedBytes,
      distanceToPlayheadMs: distanceToPlayheadMs,
      createdAt: createdAt ?? t0,
      sourceId: sourceId,
      metadata: metadata,
    );
  }

  BackgroundMediaJobScheduler readyScheduler({
    IdleThrottlePolicy? throttle,
    SchedulerRuntimeSignals? runtime,
  }) {
    final scheduler = BackgroundMediaJobScheduler(
      policy: throttle ?? policy(),
    );
    scheduler.applySignals(runtime ?? signals());
    return scheduler;
  }

  group('MediaJobPriority', () {
    test('orders the four levels strictly from highest to lowest', () {
      final ranks = [
        MediaJobPriority.playheadDirtyPrerender,
        MediaJobPriority.selectedHighResProxy,
        MediaJobPriority.projectBackgroundProxy,
        MediaJobPriority.remotePrerender,
      ];
      for (var i = 0; i < ranks.length; i++) {
        for (var j = i + 1; j < ranks.length; j++) {
          expect(ranks[i].compareTo(ranks[j]), lessThan(0));
          expect(ranks[i].isHigherThan(ranks[j]), isTrue);
          expect(ranks[j].isHigherThan(ranks[i]), isFalse);
        }
      }
      expect(
        MediaJobPriority.fromWire('selectedHighResProxy'),
        MediaJobPriority.selectedHighResProxy,
      );
    });

    test('breaks ties by playhead distance, then FIFO, then job id', () {
      BackgroundMediaJob job({
        required String id,
        required int seq,
        MediaJobPriority priority = MediaJobPriority.projectBackgroundProxy,
        int? distance,
      }) {
        return BackgroundMediaJob(
          jobId: id,
          fingerprint: 'fp-$id',
          priority: priority,
          estimatedBytes: 1,
          distanceToPlayheadMs: distance,
          createdAt: t0,
          enqueuedSeq: seq,
          status: BackgroundMediaJobStatus.queued,
          progress: 0,
        );
      }

      final near = job(id: 'b', seq: 2, distance: 10);
      final far = job(id: 'a', seq: 1, distance: 50);
      expect(compareBackgroundMediaJobs(near, far), lessThan(0));

      final known = job(id: 'c', seq: 3, distance: 100);
      final unknown = job(id: 'd', seq: 1);
      expect(compareBackgroundMediaJobs(known, unknown), lessThan(0));

      final earlier = job(id: 'z', seq: 1, distance: 5);
      final later = job(id: 'a', seq: 2, distance: 5);
      expect(compareBackgroundMediaJobs(earlier, later), lessThan(0));

      final lexFirst = job(id: 'bmj-a', seq: 7, distance: 5);
      final lexSecond = job(id: 'bmj-b', seq: 7, distance: 5);
      expect(compareBackgroundMediaJobs(lexFirst, lexSecond), lessThan(0));

      final high = job(
        id: 'low-seq',
        seq: 9,
        priority: MediaJobPriority.playheadDirtyPrerender,
        distance: 999,
      );
      final low = job(
        id: 'high-seq',
        seq: 1,
        priority: MediaJobPriority.remotePrerender,
        distance: 0,
      );
      expect(compareBackgroundMediaJobs(high, low), lessThan(0));
    });
  });

  group('IdleThrottlePolicy', () {
    test('pauses during playback when playback concurrency is 0', () {
      final decision = policy().evaluate(signals(isPlaying: true));
      expect(decision.isPaused, isTrue);
      expect(decision.allowedConcurrency, 0);
      expect(
        decision.primaryReason,
        SchedulerThrottleReason.playbackActive,
      );
      expect(decision.reasons, [SchedulerThrottleReason.playbackActive]);
      expect(decision.primaryReason.wireName, 'PLAYBACK_ACTIVE');
      expect(decision.messageZh, contains('播放'));
      expect(decision.messageEn, contains('Playback'));
    });

    test('reduces concurrency during playback instead of a full pause', () {
      final decision = policy(playbackConcurrency: 1).evaluate(
        signals(isPlaying: true),
      );
      expect(decision.isPaused, isFalse);
      expect(decision.allowedConcurrency, 1);
      expect(
        decision.primaryReason,
        SchedulerThrottleReason.playbackActive,
      );
    });

    test('waits for the idle window and resumes exactly at the threshold', () {
      final p = policy(idleResumeSeconds: 10);
      final stoppedAt = t0;
      final before = p.evaluate(
        signals(
          now: stoppedAt.add(const Duration(seconds: 9, milliseconds: 999)),
          lastActivityAt: stoppedAt,
        ),
      );
      expect(before.isPaused, isTrue);
      expect(before.allowedConcurrency, 0);
      expect(
        before.primaryReason,
        SchedulerThrottleReason.waitingIdleWindow,
      );
      expect(before.primaryReason.wireName, 'WAITING_IDLE_WINDOW');

      final atThreshold = p.evaluate(
        signals(
          now: stoppedAt.add(const Duration(seconds: 10)),
          lastActivityAt: stoppedAt,
        ),
      );
      expect(atThreshold.isPaused, isFalse);
      expect(atThreshold.allowedConcurrency, 2);
      expect(atThreshold.primaryReason, SchedulerThrottleReason.none);
      expect(atThreshold.reasons, isEmpty);
    });

    test('pauses on low battery unless the device is charging', () {
      final p = policy(lowBatteryThresholdPercent: 20);
      final draining = p.evaluate(signals(batteryLevelPercent: 19));
      expect(draining.isPaused, isTrue);
      expect(draining.primaryReason, SchedulerThrottleReason.lowBattery);
      expect(draining.primaryReason.wireName, 'LOW_BATTERY');

      final atThreshold = p.evaluate(signals(batteryLevelPercent: 20));
      expect(atThreshold.isPaused, isFalse);

      final charging = p.evaluate(
        signals(batteryLevelPercent: 5, isCharging: true),
      );
      expect(charging.isPaused, isFalse);
      expect(charging.allowedConcurrency, 2);
    });

    test('applies fair, serious and critical thermal gates', () {
      final p = policy(idleConcurrency: 4, fairThermalMaxConcurrency: 1);
      final fair = p.evaluate(
        signals(thermalState: SchedulerThermalState.fair),
      );
      expect(fair.isPaused, isFalse);
      expect(fair.allowedConcurrency, 1);
      expect(
        fair.primaryReason,
        SchedulerThrottleReason.thermalFairReduced,
      );

      for (final state in [
        SchedulerThermalState.serious,
        SchedulerThermalState.critical,
      ]) {
        final decision = p.evaluate(signals(thermalState: state));
        expect(decision.isPaused, isTrue, reason: state.name);
        expect(decision.allowedConcurrency, 0, reason: state.name);
        expect(
          decision.primaryReason,
          SchedulerThrottleReason.thermalThrottled,
          reason: state.name,
        );
        expect(decision.primaryReason.wireName, 'THERMAL_THROTTLED');
      }
    });

    test('pauses when available disk is below the configured floor', () {
      final p = policy(minAvailableDiskBudgetBytes: 2048);
      final tight = p.evaluate(signals(availableDiskBudgetBytes: 2047));
      expect(tight.isPaused, isTrue);
      expect(
        tight.primaryReason,
        SchedulerThrottleReason.insufficientDiskBudget,
      );
      expect(tight.primaryReason.wireName, 'INSUFFICIENT_DISK_BUDGET');
      expect(tight.messageZh, contains('磁盘'));

      final ok = p.evaluate(signals(availableDiskBudgetBytes: 2048));
      expect(ok.isPaused, isFalse);
    });

    test('collects multiple reason codes with a stable primary', () {
      final decision = policy(
        minAvailableDiskBudgetBytes: 100,
        lowBatteryThresholdPercent: 20,
      ).evaluate(
        signals(
          isPlaying: true,
          batteryLevelPercent: 5,
          availableDiskBudgetBytes: 10,
          thermalState: SchedulerThermalState.critical,
        ),
      );
      expect(decision.isPaused, isTrue);
      expect(
        decision.primaryReason,
        SchedulerThrottleReason.insufficientDiskBudget,
      );
      expect(decision.reasons, [
        SchedulerThrottleReason.insufficientDiskBudget,
        SchedulerThrottleReason.thermalThrottled,
        SchedulerThrottleReason.lowBattery,
        SchedulerThrottleReason.playbackActive,
      ]);
    });
  });

  group('BackgroundMediaJobScheduler', () {
    test('starts jobs in priority, distance, FIFO and job-id order', () {
      final scheduler = readyScheduler(throttle: policy(idleConcurrency: 1));
      scheduler.enqueue(
        request(
          jobId: 'late-high-dist',
          fingerprint: 'fp-1',
          priority: MediaJobPriority.projectBackgroundProxy,
          distanceToPlayheadMs: 80,
        ),
      );
      scheduler.enqueue(
        request(
          jobId: 'remote',
          fingerprint: 'fp-2',
          priority: MediaJobPriority.remotePrerender,
          distanceToPlayheadMs: 0,
        ),
      );
      scheduler.enqueue(
        request(
          jobId: 'near',
          fingerprint: 'fp-3',
          priority: MediaJobPriority.projectBackgroundProxy,
          distanceToPlayheadMs: 5,
        ),
      );
      scheduler.enqueue(
        request(
          jobId: 'playhead',
          fingerprint: 'fp-4',
          priority: MediaJobPriority.playheadDirtyPrerender,
          distanceToPlayheadMs: 999,
        ),
      );

      expect(scheduler.job('playhead')!.status, BackgroundMediaJobStatus.running);

      final snapshot = scheduler.snapshot();
      expect(
        snapshot.jobs.map((job) => job.jobId).toList(),
        ['playhead', 'near', 'late-high-dist', 'remote'],
      );
      expect(snapshot.countOf(BackgroundMediaJobStatus.running), 1);
      expect(snapshot.countOf(BackgroundMediaJobStatus.queued), 3);
    });

    test('pauses running work during playback and restores after idle', () {
      final scheduler = readyScheduler(
        throttle: policy(idleConcurrency: 2, idleResumeSeconds: 10),
      );
      scheduler.enqueue(request(fingerprint: 'a', estimatedBytes: 10));
      scheduler.enqueue(request(fingerprint: 'b', estimatedBytes: 20));
      expect(
        scheduler.snapshot().countOf(BackgroundMediaJobStatus.running),
        2,
      );

      final playing = scheduler.applySignals(signals(isPlaying: true));
      expect(playing.isPaused, isTrue);
      expect(playing.primaryReason, SchedulerThrottleReason.playbackActive);
      final pausedSnap = scheduler.snapshot();
      expect(pausedSnap.countOf(BackgroundMediaJobStatus.running), 0);
      expect(pausedSnap.countOf(BackgroundMediaJobStatus.paused), 2);
      expect(
        pausedSnap.jobs.first.pauseReasons,
        [SchedulerThrottleReason.playbackActive],
      );

      final stoppedAt = t0.add(const Duration(seconds: 1));
      scheduler.applySignals(
        signals(now: stoppedAt.add(const Duration(seconds: 5)), lastActivityAt: stoppedAt),
      );
      expect(
        scheduler.lastThrottleDecision!.primaryReason,
        SchedulerThrottleReason.waitingIdleWindow,
      );
      expect(
        scheduler.snapshot().countOf(BackgroundMediaJobStatus.paused),
        2,
      );

      scheduler.applySignals(
        signals(
          now: stoppedAt.add(const Duration(seconds: 10)),
          lastActivityAt: stoppedAt,
        ),
      );
      expect(scheduler.lastThrottleDecision!.isPaused, isFalse);
      expect(
        scheduler.snapshot().countOf(BackgroundMediaJobStatus.running),
        2,
      );
      expect(scheduler.snapshot().jobs.first.pauseReasons, isEmpty);
    });

    test('keeps only the allowed number of jobs running in playback mode', () {
      final scheduler = readyScheduler(
        throttle: policy(idleConcurrency: 3, playbackConcurrency: 1),
      );
      scheduler.enqueue(
        request(
          fingerprint: 'low',
          priority: MediaJobPriority.remotePrerender,
        ),
      );
      scheduler.enqueue(
        request(
          fingerprint: 'high',
          priority: MediaJobPriority.playheadDirtyPrerender,
        ),
      );
      scheduler.enqueue(
        request(
          fingerprint: 'mid',
          priority: MediaJobPriority.selectedHighResProxy,
        ),
      );
      expect(
        scheduler.snapshot().countOf(BackgroundMediaJobStatus.running),
        3,
      );

      scheduler.applySignals(signals(isPlaying: true));
      final snap = scheduler.snapshot();
      expect(snap.countOf(BackgroundMediaJobStatus.running), 1);
      expect(snap.countOf(BackgroundMediaJobStatus.paused), 2);
      expect(
        snap.jobs.singleWhere((job) => job.status == BackgroundMediaJobStatus.running).fingerprint,
        'high',
      );
    });

    test('pauses on low battery, thermal pressure and a tight disk floor', () {
      final scheduler = readyScheduler(
        throttle: policy(
          lowBatteryThresholdPercent: 20,
          minAvailableDiskBudgetBytes: 5000,
        ),
      );
      scheduler.enqueue(request(fingerprint: 'job', estimatedBytes: 100));
      expect(
        scheduler.job(scheduler.activeJobForFingerprint('job')!.jobId)!.status,
        BackgroundMediaJobStatus.running,
      );

      scheduler.applySignals(signals(batteryLevelPercent: 10));
      expect(
        scheduler.snapshot().jobs.single.status,
        BackgroundMediaJobStatus.paused,
      );
      expect(
        scheduler.lastThrottleDecision!.primaryReason,
        SchedulerThrottleReason.lowBattery,
      );

      scheduler.applySignals(signals(batteryLevelPercent: 10, isCharging: true));
      expect(
        scheduler.snapshot().jobs.single.status,
        BackgroundMediaJobStatus.running,
      );

      scheduler.applySignals(
        signals(thermalState: SchedulerThermalState.serious),
      );
      expect(
        scheduler.snapshot().jobs.single.status,
        BackgroundMediaJobStatus.paused,
      );
      expect(
        scheduler.lastThrottleDecision!.primaryReason,
        SchedulerThrottleReason.thermalThrottled,
      );

      scheduler.applySignals(
        signals(availableDiskBudgetBytes: 4999),
      );
      expect(
        scheduler.snapshot().jobs.single.status,
        BackgroundMediaJobStatus.paused,
      );
      expect(
        scheduler.lastThrottleDecision!.primaryReason,
        SchedulerThrottleReason.insufficientDiskBudget,
      );
    });

    test('skips a job that does not fit the remaining disk budget', () {
      final scheduler = readyScheduler(
        throttle: policy(idleConcurrency: 2),
        runtime: signals(availableDiskBudgetBytes: 1500),
      );
      scheduler.enqueue(
        request(
          fingerprint: 'large',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 2000,
        ),
      );
      scheduler.enqueue(
        request(
          fingerprint: 'small',
          priority: MediaJobPriority.remotePrerender,
          estimatedBytes: 400,
        ),
      );
      final snap = scheduler.snapshot();
      expect(
        snap.jobs.firstWhere((job) => job.fingerprint == 'large').status,
        BackgroundMediaJobStatus.queued,
      );
      expect(
        snap.jobs.firstWhere((job) => job.fingerprint == 'small').status,
        BackgroundMediaJobStatus.running,
      );
      expect(snap.runningReservedBytes, 400);
      expect(snap.reservedBytes, 2400);
      expect(snap.remainingRunningBudgetBytes, 1100);
      expect(
        snap.budgetBlockedReasons,
        [SchedulerThrottleReason.insufficientDiskBudget],
      );
    });

    test('deduplicates by fingerprint, promotes priority and keeps one slot', () {
      final scheduler = readyScheduler(throttle: policy(idleConcurrency: 2));
      final first = scheduler.enqueue(
        request(
          fingerprint: 'same',
          priority: MediaJobPriority.remotePrerender,
          estimatedBytes: 100,
          distanceToPlayheadMs: 80,
          sourceId: 'src-a',
          metadata: const {'clip': 'A', 'note': 'old'},
        ),
      );
      expect(first.deduplicated, isFalse);
      expect(scheduler.snapshot().jobs, hasLength(1));
      expect(scheduler.snapshot().reservedBytes, 100);

      final merged = scheduler.enqueue(
        request(
          fingerprint: 'same',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 250,
          distanceToPlayheadMs: 12,
          sourceId: 'src-b',
          metadata: const {'note': 'new', 'extra': 'yes'},
        ),
      );
      expect(merged.deduplicated, isTrue);
      expect(merged.priorityPromoted, isTrue);
      expect(merged.job.jobId, first.job.jobId);
      expect(merged.job.priority, MediaJobPriority.playheadDirtyPrerender);
      expect(merged.job.distanceToPlayheadMs, 12);
      expect(merged.job.estimatedBytes, 250);
      expect(merged.job.mergeOrigins, ['src-a', 'src-b']);
      expect(merged.job.metadata, {'clip': 'A', 'extra': 'yes', 'note': 'new'});
      expect(scheduler.snapshot().jobs, hasLength(1));
      expect(scheduler.snapshot().reservedBytes, 250);

      final again = scheduler.enqueue(
        request(
          fingerprint: 'same',
          priority: MediaJobPriority.projectBackgroundProxy,
          distanceToPlayheadMs: 40,
        ),
      );
      expect(again.deduplicated, isTrue);
      expect(again.priorityPromoted, isFalse);
      expect(again.job.priority, MediaJobPriority.playheadDirtyPrerender);
      expect(again.job.distanceToPlayheadMs, 12);
      expect(scheduler.snapshot().jobs, hasLength(1));
    });

    test('allows a terminal fingerprint to be enqueued again', () {
      final scheduler = readyScheduler(throttle: policy(idleConcurrency: 1));
      final first = scheduler.enqueue(request(fingerprint: 'repeat'));
      scheduler.complete(first.job.jobId);
      expect(
        scheduler.job(first.job.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );

      final second = scheduler.enqueue(request(fingerprint: 'repeat'));
      expect(second.deduplicated, isFalse);
      expect(second.job.jobId, isNot(first.job.jobId));
      expect(second.job.status, BackgroundMediaJobStatus.running);
      expect(scheduler.snapshot().jobs, hasLength(2));
    });

    test('cancels by job id, fingerprint and in bulk', () {
      final scheduler = readyScheduler(throttle: policy(idleConcurrency: 3));
      final a = scheduler.enqueue(request(fingerprint: 'a', estimatedBytes: 10));
      scheduler.enqueue(request(fingerprint: 'b', estimatedBytes: 20));
      final c = scheduler.enqueue(request(fingerprint: 'c', estimatedBytes: 30));
      expect(scheduler.snapshot().reservedBytes, 60);

      final canceledB = scheduler.cancelByFingerprint('b');
      expect(canceledB!.status, BackgroundMediaJobStatus.canceled);
      expect(scheduler.snapshot().reservedBytes, 40);

      final again = scheduler.cancel(canceledB.jobId);
      expect(again.status, BackgroundMediaJobStatus.canceled);

      final canceled = scheduler.cancelAll();
      expect(canceled.map((job) => job.fingerprint), ['a', 'c']);
      expect(
        canceled.every((job) => job.status == BackgroundMediaJobStatus.canceled),
        isTrue,
      );
      expect(scheduler.snapshot().reservedBytes, 0);
      expect(scheduler.job(a.job.jobId)!.status, BackgroundMediaJobStatus.canceled);
      expect(scheduler.job(c.job.jobId)!.status, BackgroundMediaJobStatus.canceled);

      expect(
        () => scheduler.cancel(a.job.jobId),
        returnsNormally,
      );
      scheduler.enqueue(request(fingerprint: 'fresh'));
      final runningId = scheduler.snapshot().jobs
          .firstWhere((job) => job.status == BackgroundMediaJobStatus.running)
          .jobId;
      scheduler.complete(runningId);
      expect(
        () => scheduler.cancel(runningId),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (error) => error.code,
            'code',
            BackgroundSchedulerErrorCode.jobAlreadyTerminal,
          ),
        ),
      );
    });

    test('clamps progress and rejects non-finite values', () {
      final scheduler = readyScheduler();
      final enqueued = scheduler.enqueue(request(fingerprint: 'p'));
      final id = enqueued.job.jobId;
      expect(scheduler.updateProgress(id, -0.5).progress, 0.0);
      expect(scheduler.updateProgress(id, 1.5).progress, 1.0);
      expect(scheduler.updateProgress(id, 0.42).progress, 0.42);
      expect(
        () => scheduler.updateProgress(id, double.nan),
        throwsA(isA<BackgroundSchedulerException>()),
      );
      expect(
        () => scheduler.updateProgress(id, double.infinity),
        throwsA(isA<BackgroundSchedulerException>()),
      );
      scheduler.complete(id);
      expect(
        () => scheduler.updateProgress(id, 0.1),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (error) => error.code,
            'code',
            BackgroundSchedulerErrorCode.jobNotRunning,
          ),
        ),
      );
    });

    test('snapshot is immutable and isolated from later mutations', () {
      final scheduler = readyScheduler(throttle: policy(idleConcurrency: 1));
      scheduler.enqueue(request(fingerprint: 'one', estimatedBytes: 8));
      final snap = scheduler.snapshot();
      expect(
        () => snap.jobs.add(
          snap.jobs.first.copyWith(status: BackgroundMediaJobStatus.canceled),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => snap.counts[BackgroundMediaJobStatus.queued] = 99,
        throwsUnsupportedError,
      );
      scheduler.enqueue(request(fingerprint: 'two', estimatedBytes: 16));
      expect(snap.jobs, hasLength(1));
      expect(scheduler.snapshot().jobs, hasLength(2));
      expect(snap.reservedBytes, 8);
      expect(scheduler.snapshot().reservedBytes, 24);
    });

    test('releases reserved bytes on complete, cancel and fail', () {
      final scheduler = readyScheduler(throttle: policy(idleConcurrency: 3));
      final a = scheduler.enqueue(request(fingerprint: 'a', estimatedBytes: 100));
      final b = scheduler.enqueue(request(fingerprint: 'b', estimatedBytes: 200));
      final c = scheduler.enqueue(request(fingerprint: 'c', estimatedBytes: 400));
      expect(scheduler.snapshot().runningReservedBytes, 700);

      scheduler.complete(a.job.jobId);
      expect(scheduler.snapshot().runningReservedBytes, 600);
      scheduler.cancel(b.job.jobId);
      expect(scheduler.snapshot().runningReservedBytes, 400);
      scheduler.fail(c.job.jobId, 'encode failed');
      expect(scheduler.snapshot().runningReservedBytes, 0);
      expect(scheduler.snapshot().reservedBytes, 0);
      expect(scheduler.job(c.job.jobId)!.errorMessage, 'encode failed');
    });
  });

  group('canonical JSON', () {
    test('round-trips policy, jobs and full scheduler state byte-identically', () {
      final scheduler = readyScheduler(
        throttle: policy(
          idleConcurrency: 3,
          playbackConcurrency: 1,
          idleResumeSeconds: 7,
          minAvailableDiskBudgetBytes: 128,
        ),
      );
      scheduler.enqueue(
        request(
          fingerprint: 'alpha',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 333,
          distanceToPlayheadMs: 15,
          sourceId: 'origin-1',
          metadata: const {'k': 'v'},
        ),
      );
      final second = scheduler.enqueue(
        request(
          fingerprint: 'beta',
          priority: MediaJobPriority.remotePrerender,
          estimatedBytes: 50,
        ),
      );
      scheduler.updateProgress(second.job.jobId, 0.25);
      scheduler.applySignals(signals(isPlaying: true));

      final encoded = scheduler.toCanonicalJson();
      final again = BackgroundMediaJobScheduler.fromCanonicalJson(encoded);
      expect(again.toCanonicalJson(), encoded);
      expect(again.toCanonicalJson(), again.toCanonicalJson());

      final restoredSnap = again.snapshot();
      final originalSnap = scheduler.snapshot();
      expect(restoredSnap.jobs, originalSnap.jobs);
      expect(restoredSnap.policy, originalSnap.policy);
      expect(restoredSnap.signals, originalSnap.signals);
      expect(restoredSnap.reservedBytes, originalSnap.reservedBytes);
      expect(
        restoredSnap.countOf(BackgroundMediaJobStatus.running),
        originalSnap.countOf(BackgroundMediaJobStatus.running),
      );
      expect(
        restoredSnap.countOf(BackgroundMediaJobStatus.paused),
        originalSnap.countOf(BackgroundMediaJobStatus.paused),
      );

      final jobJson = originalSnap.jobs.first.toJson();
      expect(BackgroundMediaJob.fromJson(jobJson), originalSnap.jobs.first);
      expect(
        canonicalJson(IdleThrottlePolicy.defaults.toJson()),
        canonicalJson(
          IdleThrottlePolicy.fromJson(
            IdleThrottlePolicy.defaults.toJson(),
          ).toJson(),
        ),
      );
    });

    test('rejects corrupt or incomplete JSON with stable error codes', () {
      expect(
        () => BackgroundMediaJobScheduler.fromCanonicalJson('{'),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (error) => error.code,
            'code',
            BackgroundSchedulerErrorCode.invalidJson,
          ),
        ),
      );
      expect(
        () => BackgroundMediaJobScheduler.fromCanonicalJson('"nope"'),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (error) => error.code,
            'code',
            BackgroundSchedulerErrorCode.invalidJson,
          ),
        ),
      );
      expect(
        () => BackgroundMediaJobScheduler.fromJson({
          'schema': kBackgroundSchedulerSchema,
          'policy': IdleThrottlePolicy.defaults.toJson(),
          'nextEnqueueSeq': 0,
          'nextJobNumber': 0,
        }),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (error) => error.code,
            'code',
            BackgroundSchedulerErrorCode.missingField,
          ),
        ),
      );
      expect(
        () => BackgroundMediaJob.fromJson({
          'jobId': 'x',
          'fingerprint': 'y',
          'priority': 'not-a-priority',
        }),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (error) => error.code,
            'code',
            BackgroundSchedulerErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => MediaJobPriority.fromWire('unknown'),
        throwsA(isA<BackgroundSchedulerException>()),
      );
    });
  });
}
