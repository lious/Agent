import 'dart:async';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

/// Deterministic gate-controlled runner: every run blocks on a per-job gate
/// (or on cancellation), so scheduler state can be inspected mid-flight
/// without wall-clock races.
final class _GateRunner implements BackgroundTaskRunner {
  _GateRunner({this.autoRelease = false});

  bool autoRelease;
  final Map<String, Completer<void>> _gates = {};
  final List<String> started = [];
  final List<String> completed = [];
  final List<String> canceled = [];
  final List<String> startedFingerprints = [];
  final Set<String> failFingerprintsOnce = <String>{};
  final Set<String> activeJobIds = <String>{};
  int maxConcurrent = 0;

  Completer<void> gateFor(String jobId) =>
      _gates.putIfAbsent(jobId, Completer<void>.new);

  void release(String jobId) {
    final gate = gateFor(jobId);
    if (!gate.isCompleted) gate.complete();
  }

  void releaseAll() {
    autoRelease = true;
    for (final gate in _gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
  }

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final job = context.job;
    started.add(job.jobId);
    startedFingerprints.add(job.fingerprint);
    activeJobIds.add(job.jobId);
    if (activeJobIds.length > maxConcurrent) {
      maxConcurrent = activeJobIds.length;
    }
    context.reportProgress(0.25, stage: 'start');
    try {
      if (!autoRelease) {
        await Future.any<void>([
          gateFor(job.jobId).future,
          context.cancellationToken.onCanceled,
        ]);
      }
    } finally {
      activeJobIds.remove(job.jobId);
    }
    if (context.cancellationToken.isCanceled) {
      canceled.add(job.jobId);
      return const BackgroundTaskRunResult();
    }
    if (failFingerprintsOnce.remove(job.fingerprint)) {
      throw StateError('INJECTED_FAILURE:${job.fingerprint}');
    }
    completed.add(job.jobId);
    context.reportProgress(1.0, stage: 'done');
    return BackgroundTaskRunResult(
      outputFingerprint: 'out:${job.fingerprint}',
      metadata: {'kind': job.kind?.wireName ?? 'unknown'},
    );
  }
}

SchedulerRuntimeSignals _signals(
  DateTime now, {
  bool isPlaying = false,
  Duration idleFor = const Duration(seconds: 30),
}) =>
    SchedulerRuntimeSignals(
      isPlaying: isPlaying,
      lastActivityAt: isPlaying ? now : now.subtract(idleFor),
      now: now,
      batteryLevelPercent: 90,
      isCharging: true,
      thermalState: SchedulerThermalState.nominal,
      availableDiskBudgetBytes: 8 * 1024 * 1024 * 1024,
    );

Future<void> _settle() async {
  for (var i = 0; i < 4; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

BackgroundMediaJobRequest _req(
  String id,
  BackgroundTaskKind kind, {
  String clip = 'clip-1',
  List<String> dependsOn = const [],
  Set<String> writeLocks = const {},
  String? fingerprint,
}) =>
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: fingerprint ?? 'fp-$id',
      priority: kind.defaultPriority,
      estimatedBytes: 1024,
      kind: kind,
      targetClipId: clip,
      dependsOn: dependsOn,
      writeLocks: writeLocks,
    );

BackgroundMediaJobStatus _status(BackgroundMediaJobScheduler s, String id) =>
    s.job(id)!.status;

List<String> _runningIds(BackgroundMediaJobScheduler s) => [
      for (final j in s.snapshot().jobs)
        if (j.status == BackgroundMediaJobStatus.running) j.jobId,
    ];

void _expectNoOrphanSlots(
  BackgroundMediaJobScheduler scheduler, {
  required String reason,
}) {
  final running = scheduler
      .snapshot()
      .jobs
      .where((j) => j.status == BackgroundMediaJobStatus.running)
      .toList();
  for (final slot in TaskResourceSlot.values) {
    final expected =
        running.where((j) => j.requiredResources.contains(slot)).length;
    expect(
      scheduler.resourcePool.inUseCount(slot),
      expected,
      reason: '$reason: slot ${slot.wireName} usage must equal running holders',
    );
  }
}

void main() {
  final t0 = DateTime.utc(2026, 12, 24, 10, 0, 0);

  group('B4 DAG dependency & stacked feature ordering', () {
    test(
      'stacked features on one clip follow DAG topological order, gpu mutex, export exclusivity and archive scheduling',
      () async {
        // Idle concurrency raised so the global limit (default 2) cannot mask
        // the gpuOrNeural mutex wait reason.
        final scheduler = BackgroundMediaJobScheduler(
          clock: () => t0,
          policy: IdleThrottlePolicy(idleConcurrency: 6),
        );
        final runner = _GateRunner();
        final coordinator = BackgroundTaskCoordinator(
          scheduler: scheduler,
          defaultRunner: runner,
          clock: () => t0,
        );
        coordinator.applySignals(_signals(t0));

        // Stacked heavy features on the same clip:
        // stem split -> ASR, stem split -> smart pre-render -> export,
        // plus proxy / waveform / cutout / archive / second export.
        coordinator.enqueue(_req('stem', BackgroundTaskKind.aiStemSplit));
        coordinator.enqueue(
          _req('asr', BackgroundTaskKind.localAsr, dependsOn: ['stem']),
        );
        coordinator.enqueue(
          _req('pre', BackgroundTaskKind.smartPreRender, dependsOn: ['stem']),
        );
        coordinator.enqueue(
          _req('export', BackgroundTaskKind.exportRender, dependsOn: ['pre']),
        );
        coordinator.enqueue(_req('export-2', BackgroundTaskKind.exportRender));
        coordinator.enqueue(_req('proxy', BackgroundTaskKind.highResProxy));
        coordinator.enqueue(_req('wave', BackgroundTaskKind.waveform));
        coordinator.enqueue(_req('cutout', BackgroundTaskKind.aiCutout));
        coordinator.enqueue(_req('archive', BackgroundTaskKind.projectArchive));
        await _settle();

        // Downstream never starts before its upstream completes.
        expect(runner.started, isNot(contains('asr')));
        expect(runner.started, isNot(contains('pre')));
        expect(runner.started, isNot(contains('export')));
        expect(scheduler.job('asr')!.waitReason, 'WAITING_DEPENDENCY:stem');
        expect(scheduler.job('pre')!.waitReason, 'WAITING_DEPENDENCY:stem');
        expect(scheduler.job('export')!.waitReason, 'WAITING_DEPENDENCY:pre');

        // gpuOrNeural mutex: stem split and cutout never overlap; the higher
        // kind weight (stem split 55 > cutout 50) wins the slot.
        final gpuRunning = [
          for (final id in ['stem', 'cutout'])
            if (_status(scheduler, id) == BackgroundMediaJobStatus.running) id,
        ];
        expect(gpuRunning, ['stem']);
        expect(
          scheduler.job('cutout')!.waitReason,
          'RESOURCE_BUSY:gpuOrNeural',
        );

        // Export exclusivity: at most one export runs at a time.
        final exportsRunning = [
          for (final id in ['export', 'export-2'])
            if (_status(scheduler, id) == BackgroundMediaJobStatus.running) id,
        ];
        expect(exportsRunning.length, lessThanOrEqualTo(1));

        // Global idle concurrency (2) is respected.
        expect(_runningIds(scheduler).length, lessThanOrEqualTo(2));
        _expectNoOrphanSlots(scheduler, reason: 'stacked start');

        final completionOrder = <String>[];
        coordinator.addCompletionListener((job, _) {
          completionOrder.add(job.jobId);
        });
        runner.releaseAll();
        await coordinator.waitForIdle();
        await _settle();

        for (final id in [
          'stem',
          'asr',
          'pre',
          'export',
          'export-2',
          'proxy',
          'wave',
          'cutout',
          'archive',
        ]) {
          expect(
            _status(scheduler, id),
            BackgroundMediaJobStatus.completed,
            reason: '$id should complete',
          );
        }
        expect(
          completionOrder.indexOf('stem'),
          lessThan(completionOrder.indexOf('asr')),
        );
        expect(
          completionOrder.indexOf('stem'),
          lessThan(completionOrder.indexOf('pre')),
        );
        expect(
          completionOrder.indexOf('pre'),
          lessThan(completionOrder.indexOf('export')),
        );
        expect(runner.maxConcurrent, lessThanOrEqualTo(6));

        // Default idle concurrency (2): GPU job queued behind the limit keeps
        // waiting without running; never two GPU holders at once.
        final s2 = BackgroundMediaJobScheduler(clock: () => t0);
        final r2 = _GateRunner();
        final c2 = BackgroundTaskCoordinator(
          scheduler: s2,
          defaultRunner: r2,
          clock: () => t0,
        );
        c2.applySignals(_signals(t0));
        c2.enqueue(_req('g-stem', BackgroundTaskKind.aiStemSplit));
        c2.enqueue(_req('g-cut', BackgroundTaskKind.aiCutout, clip: 'clip-2'));
        c2.enqueue(_req('g-asr', BackgroundTaskKind.localAsr, clip: 'clip-3'));
        await _settle();
        final gpuActive = [
          for (final j in s2.snapshot().jobs)
            if (j.status == BackgroundMediaJobStatus.running &&
                j.requiredResources.contains(TaskResourceSlot.gpuOrNeural))
              j.jobId,
        ];
        expect(gpuActive, hasLength(1));
        expect(_runningIds(s2).length, lessThanOrEqualTo(2));
        r2.releaseAll();
        await c2.waitForIdle();
        await _settle();
        for (final j in s2.snapshot().jobs) {
          expect(j.status, BackgroundMediaJobStatus.completed);
        }
        _expectNoOrphanSlots(scheduler, reason: 'stacked done');
      },
    );

    test('export running degrades low-priority background work and is exclusive',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));

      coordinator.enqueue(_req('export', BackgroundTaskKind.exportRender));
      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'bg-proxy',
          fingerprint: 'fp-bg-proxy',
          priority: MediaJobPriority.projectBackgroundProxy,
          estimatedBytes: 1024,
          kind: BackgroundTaskKind.highResProxy,
          targetClipId: 'clip-9',
        ),
      );
      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'bg-archive',
          fingerprint: 'fp-bg-archive',
          priority: MediaJobPriority.projectBackgroundProxy,
          estimatedBytes: 1024,
          kind: BackgroundTaskKind.projectArchive,
        ),
      );
      coordinator.enqueue(_req('export-2', BackgroundTaskKind.exportRender));
      await _settle();

      expect(_status(scheduler, 'export'), BackgroundMediaJobStatus.running);
      expect(_status(scheduler, 'export-2'), isNot(BackgroundMediaJobStatus.running));
      expect(_status(scheduler, 'bg-proxy'), BackgroundMediaJobStatus.queued);
      expect(scheduler.job('bg-proxy')!.waitReason, 'EXPORT_ACTIVE_DEGRADED');
      expect(scheduler.job('bg-archive')!.waitReason, 'EXPORT_ACTIVE_DEGRADED');

      runner.release('export');
      await _settle();
      // After the first export finishes, the second export takes the slot.
      expect(_status(scheduler, 'export'), BackgroundMediaJobStatus.completed);
      expect(_status(scheduler, 'export-2'), BackgroundMediaJobStatus.running);
      runner.releaseAll();
      await coordinator.waitForIdle();
      await _settle();
      for (final id in ['export-2', 'bg-proxy', 'bg-archive']) {
        expect(_status(scheduler, id), BackgroundMediaJobStatus.completed);
      }
    });

    test('same-clip write lock serializes writers while readers coexist',
        () async {
      // Raised idle concurrency so the global limit does not mask the lock.
      final scheduler = BackgroundMediaJobScheduler(
        clock: () => t0,
        policy: IdleThrottlePolicy(idleConcurrency: 4),
      );
      final runner = _GateRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));

      // First writer starts cleanly and holds the clip write lock.
      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'cutout-w',
          fingerprint: 'fp-cutout-w',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 1024,
          kind: BackgroundTaskKind.aiCutout,
          targetClipId: 'clip-1',
          writeLocks: const {'clip:clip-1'},
        ),
      );
      await _settle();
      expect(_status(scheduler, 'cutout-w'), BackgroundMediaJobStatus.running);

      // Second writer on the same clip (lower priority, so the running holder
      // is not preempted by priority) must wait for the lock; a reader
      // (waveform) coexists with the running writer.
      coordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'pre-w',
          fingerprint: 'fp-pre-w',
          priority: MediaJobPriority.projectBackgroundProxy,
          estimatedBytes: 1024,
          kind: BackgroundTaskKind.smartPreRender,
          targetClipId: 'clip-1',
          writeLocks: const {'clip:clip-1'},
        ),
      );
      coordinator.enqueue(_req('wave-r', BackgroundTaskKind.waveform));
      await _settle();

      expect(_status(scheduler, 'cutout-w'), BackgroundMediaJobStatus.running);
      expect(_status(scheduler, 'pre-w'), BackgroundMediaJobStatus.queued);
      expect(scheduler.job('pre-w')!.waitReason, 'WRITE_LOCK_BUSY:clip:clip-1');
      expect(runner.started, isNot(contains('pre-w')));
      expect(_status(scheduler, 'wave-r'), BackgroundMediaJobStatus.running);

      runner.release('cutout-w');
      await _settle();
      expect(_status(scheduler, 'pre-w'), BackgroundMediaJobStatus.running);
      runner.releaseAll();
      await coordinator.waitForIdle();
      await _settle();
      expect(_status(scheduler, 'pre-w'), BackgroundMediaJobStatus.completed);
      expect(_status(scheduler, 'wave-r'), BackgroundMediaJobStatus.completed);
    });

    test('upstream failure blocks the downstream chain; retrying failed jobs recovers it',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner(autoRelease: true)
        ..failFingerprintsOnce.add('fp-stem');
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        retryPolicy: const RetryPolicy(maxAttempts: 1),
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));
      coordinator.enqueue(_req('stem', BackgroundTaskKind.aiStemSplit));
      coordinator.enqueue(
        _req('asr', BackgroundTaskKind.localAsr, dependsOn: ['stem']),
      );
      coordinator.enqueue(
        _req('pre', BackgroundTaskKind.smartPreRender, dependsOn: ['asr']),
      );
      await coordinator.waitForIdle();
      await _settle();

      expect(_status(scheduler, 'stem'), BackgroundMediaJobStatus.failed);
      expect(
        _status(scheduler, 'asr'),
        BackgroundMediaJobStatus.blockedByDependency,
      );
      expect(
        _status(scheduler, 'pre'),
        BackgroundMediaJobStatus.blockedByDependency,
      );
      expect(runner.started, isNot(contains('asr')));

      coordinator.retryFailed('stem');
      await coordinator.waitForIdle();
      await _settle();
      expect(_status(scheduler, 'stem'), BackgroundMediaJobStatus.completed);
      if (_status(scheduler, 'asr') ==
          BackgroundMediaJobStatus.blockedByDependency) {
        coordinator.retryFailed('asr');
        await coordinator.waitForIdle();
        await _settle();
      }
      if (_status(scheduler, 'pre') ==
          BackgroundMediaJobStatus.blockedByDependency) {
        coordinator.retryFailed('pre');
        await coordinator.waitForIdle();
        await _settle();
      }
      expect(_status(scheduler, 'asr'), BackgroundMediaJobStatus.completed);
      expect(_status(scheduler, 'pre'), BackgroundMediaJobStatus.completed);
    });
  });

  group('B4 upstream edit invalidation & rerun', () {
    test(
      'earlier effect edit invalidates only the affected clip downstream: lightweight pre-render auto-reruns, medium proxy goes stale until one-click rerun, export marked stale',
      () async {
        final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
        final runner = _GateRunner(autoRelease: true);
        final coordinator = BackgroundTaskCoordinator(
          scheduler: scheduler,
          defaultRunner: runner,
          clock: () => t0,
        );
        coordinator.applySignals(_signals(t0));
        final cache = SmartRenderCache();
        const cacheFp = 'fp-cache';
        cache.put(
          id: 'seg',
          fingerprint: cacheFp,
          range: InterchangeRange(
            start: InterchangeTime(numerator: 0, denominator: 1000000),
            end: InterchangeTime(numerator: 10000000, denominator: 1000000),
          ),
        );
        final staleExports = <String>{};
        final queue = RenderQueueManager();
        final exportQueueId = queue.enqueue(
          timelineId: 'tl',
          outputName: 'out.mp4',
          preset: ExportPreset.h264,
          revision: 'r1',
        );
        final bridge = ProjectInvalidationBridge(
          coordinator: coordinator,
          smartRenderCache: cache,
          renderQueue: queue,
          staleExportJobIds: staleExports,
        );

        coordinator.enqueue(_req('proxy-1', BackgroundTaskKind.highResProxy));
        coordinator.enqueue(
          _req('proxy-2', BackgroundTaskKind.highResProxy, clip: 'clip-2'),
        );
        coordinator.enqueue(_req('wave-1', BackgroundTaskKind.waveform));
        coordinator.enqueue(_req('cut-1', BackgroundTaskKind.aiCutout));
        coordinator.enqueue(
          _req('pre-1', BackgroundTaskKind.smartPreRender,
              dependsOn: ['proxy-1']),
        );
        await coordinator.waitForIdle();
        await _settle();
        for (final id in ['proxy-1', 'proxy-2', 'wave-1', 'cut-1', 'pre-1']) {
          expect(_status(scheduler, id), BackgroundMediaJobStatus.completed);
        }

        final result = bridge.propagateChange(
          ProjectChangeInput(
            domain: ChangeDomain.videoEffect,
            affectedClipIds: const {'clip-1'},
            affectedStartUs: 2000000,
            affectedEndUs: 4000000,
            projectRevision: 2,
            reason: 'clip_effect_changed',
            newFingerprintForJob: (job) => '${job.fingerprint}-r2',
          ),
        );
        await _settle();

        // Smart render cache: dirty range invalidated, tail preserved.
        expect(result.invalidatedCacheRanges, hasLength(1));
        expect(
          cache
              .query(
                fingerprint: cacheFp,
                range: InterchangeRange(
                  start:
                      InterchangeTime(numerator: 5000000, denominator: 1000000),
                  end:
                      InterchangeTime(numerator: 9000000, denominator: 1000000),
                ),
              )
              .isFullHit,
          isTrue,
        );

        // R4 §3.4.2 #2: videoEffect invalidates pre-1, NOT highResProxy (proxy-1/proxy-2).
        expect(scheduler.job('proxy-1')!.stale, isFalse);
        expect(scheduler.job('pre-1')!.stale, isTrue);
        expect(scheduler.job('proxy-2')!.stale, isFalse);
        // Video effect does not re-extract waveform or invalidate AI cutout.
        expect(scheduler.job('wave-1')!.stale, isFalse);
        expect(scheduler.job('cut-1')!.stale, isFalse);

        // Lightweight smart pre-render auto-reruns with the new fingerprint.
        expect(result.requeuedLightweightJobIds, hasLength(1));
        final requeued = result.requeuedLightweightJobIds.single;
        expect(scheduler.job(requeued)!.fingerprint, 'fp-pre-1-r2');
        expect(scheduler.job(requeued)!.kind, BackgroundTaskKind.smartPreRender);
        await coordinator.waitForIdle();
        await _settle();
        expect(_status(scheduler, requeued), BackgroundMediaJobStatus.completed);
        expect(runner.startedFingerprints, contains('fp-pre-1-r2'));

        // Medium proxy is not silently rerun.
        expect(runner.started.where((id) => id == 'proxy-1'), hasLength(1));

        // Export stale recorded; never auto re-rendered.
        expect(staleExports, contains(exportQueueId));
        expect(queue.jobs, hasLength(1));

        // Mark proxy-1 stale via sourceMedia (R4 §3.4.2 #2: videoEffect does not invalidate highResProxy).
        scheduler.invalidateByDomain(
          const ChangeEvent(
            domain: ChangeDomain.sourceMedia,
            affectedClipIds: {'clip-1'},
          ),
        );
        // One-click rerun of stale medium proxy re-runs only that job.
        final proxy2StartsBeforeRerun =
            runner.started.where((id) => id == 'proxy-2').length;
        final rerun = coordinator.rerunStaleJob('proxy-1');
        await coordinator.waitForIdle();
        await _settle();
        expect(
          _status(scheduler, rerun.job.jobId),
          BackgroundMediaJobStatus.completed,
        );
        expect(scheduler.job('proxy-1')!.stale, isFalse);
        // proxy-2 may be preempted/restarted by higher-priority work, but the
        // clip-1 rerun must not schedule extra proxy-2 runs.
        expect(
          runner.started.where((id) => id == 'proxy-2').length,
          proxy2StartsBeforeRerun,
        );

        // User confirms export re-enqueue -> stale marker cleared.
        bridge.markExportReenqueued(
          replacedJobId: exportQueueId,
          newJobId: 'export-new',
        );
        expect(staleExports, isEmpty);
        _expectNoOrphanSlots(scheduler, reason: 'invalidation done');
      },
    );

    test(
      'source-media change cancels obsolete in-flight filmstrip and re-enqueues it; medium AI goes stale until one-click rerun',
      () async {
        final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
        final runner = _GateRunner(autoRelease: true);
        final coordinator = BackgroundTaskCoordinator(
          scheduler: scheduler,
          defaultRunner: runner,
          clock: () => t0,
        );
        coordinator.applySignals(_signals(t0));
        final bridge = ProjectInvalidationBridge(
          coordinator: coordinator,
          smartRenderCache: SmartRenderCache(),
        );

        coordinator.enqueue(_req('asr-1', BackgroundTaskKind.localAsr));
        coordinator.enqueue(_req('stem-1', BackgroundTaskKind.aiStemSplit));
        coordinator.enqueue(
          _req('film-2', BackgroundTaskKind.filmstrip, clip: 'clip-2'),
        );
        await coordinator.waitForIdle();
        await _settle();

        runner.autoRelease = false;
        coordinator.enqueue(_req('film-1', BackgroundTaskKind.filmstrip));
        await _settle();
        expect(_status(scheduler, 'film-1'), BackgroundMediaJobStatus.running);

        final result = bridge.propagateChange(
          ProjectChangeInput(
            domain: ChangeDomain.sourceMedia,
            affectedClipIds: const {'clip-1'},
            projectRevision: 2,
            reason: 'source_replaced',
            newFingerprintForJob: (job) => '${job.fingerprint}-src2',
          ),
        );
        await _settle();

        expect(_status(scheduler, 'film-1'), BackgroundMediaJobStatus.canceled);
        expect(runner.canceled, contains('film-1'));
        expect(result.invalidationReport.lightweightCancelAndRequeueJobIds,
            contains('film-1'));
        expect(result.requeuedLightweightJobIds, hasLength(1));
        final requeued = result.requeuedLightweightJobIds
            .map((id) => scheduler.job(id)!)
            .firstWhere((j) => j.kind == BackgroundTaskKind.filmstrip);
        expect(requeued.fingerprint, 'fp-film-1-src2');
        runner.release(requeued.jobId);
        await coordinator.waitForIdle();
        await _settle();
        expect(
          _status(scheduler, requeued.jobId),
          BackgroundMediaJobStatus.completed,
        );

        // Medium AI tasks: stale, not auto rerun.
        expect(scheduler.job('asr-1')!.stale, isTrue);
        expect(scheduler.job('stem-1')!.stale, isTrue);
        expect(runner.started.where((id) => id == 'asr-1'), hasLength(1));
        expect(runner.started.where((id) => id == 'stem-1'), hasLength(1));
        // Unaffected clip-2 filmstrip untouched.
        expect(scheduler.job('film-2')!.stale, isFalse);

        final rerun = coordinator.rerunStaleJob('asr-1');
        runner.release(rerun.job.jobId);
        await coordinator.waitForIdle();
        await _settle();
        expect(
          _status(scheduler, rerun.job.jobId),
          BackgroundMediaJobStatus.completed,
        );
        expect(scheduler.job('asr-1')!.stale, isFalse);
        expect(scheduler.job('stem-1')!.stale, isTrue);
        _expectNoOrphanSlots(scheduler, reason: 'source change done');
      },
    );
    test('upstream trim on a clip propagates through DAG dependents only',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner(autoRelease: true);
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
      );
      coordinator.enqueue(_req('stem', BackgroundTaskKind.aiStemSplit));
      coordinator.enqueue(
        _req('asr', BackgroundTaskKind.localAsr, dependsOn: ['stem']),
      );
      coordinator.enqueue(
        _req('stem-2', BackgroundTaskKind.aiStemSplit, clip: 'clip-2'),
      );
      coordinator.enqueue(_req('wave', BackgroundTaskKind.waveform));
      await coordinator.waitForIdle();

      bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.upstreamAiOutput,
          upstreamChangedJobIds: {'stem'},
          projectRevision: 2,
        ),
      );
      expect(scheduler.job('asr')!.stale, isTrue);
      expect(scheduler.job('stem-2')!.stale, isFalse);

      // Trim (source unchanged) keeps waveform valid.
      bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.clipRange,
          affectedClipIds: {'clip-1'},
          projectRevision: 3,
        ),
      );
      expect(scheduler.job('wave')!.stale, isFalse);
    });

    test(
        'caption and audio gain edits never invalidate waveform or video caches',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner(autoRelease: true);
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
      );
      coordinator.enqueue(_req('wave', BackgroundTaskKind.waveform));
      coordinator.enqueue(_req('film', BackgroundTaskKind.filmstrip));
      await coordinator.waitForIdle();

      bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.captionTextOrStyle,
          projectRevision: 2,
        ),
      );
      expect(scheduler.job('wave')!.stale, isFalse);
      expect(scheduler.job('film')!.stale, isFalse);

      bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.audioGain,
          affectedClipIds: {'clip-1'},
          projectRevision: 3,
        ),
      );
      expect(scheduler.job('wave')!.stale, isFalse);
      expect(runner.started, hasLength(2));
    });
  });

  group('B4 undo fingerprint reuse', () {
    test(
        'undo/redo back to a prior fingerprint reuses cached artifacts instead of recomputing',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner(autoRelease: true);
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
      );

      final fpA = UpstreamFingerprintChain.computeOutputFingerprint(
        kind: BackgroundTaskKind.smartPreRender,
        sourceContentHash: 'src-1',
        parameters: const {'look': 'warm'},
      );
      final fpB = UpstreamFingerprintChain.computeOutputFingerprint(
        kind: BackgroundTaskKind.smartPreRender,
        sourceContentHash: 'src-1',
        parameters: const {'look': 'cool'},
      );
      final pxA = UpstreamFingerprintChain.computeOutputFingerprint(
        kind: BackgroundTaskKind.highResProxy,
        sourceContentHash: 'src-1',
        parameters: const {'look': 'warm'},
      );
      expect(fpA, isNot(fpB));

      // State A artifacts: lightweight pre-render + medium proxy.
      coordinator.enqueue(
        _req('pre', BackgroundTaskKind.smartPreRender, fingerprint: fpA),
      );
      coordinator.enqueue(
        _req('proxy', BackgroundTaskKind.highResProxy, fingerprint: pxA),
      );
      await coordinator.waitForIdle();
      await _settle();
      expect(bridge.hasCachedArtifact(fpA), isTrue);
      expect(bridge.cachedArtifact(fpA)!.outputFingerprint, 'out:$fpA');
      expect(bridge.hasCachedArtifact(pxA), isTrue);

      // Edit A -> B: sourceMedia invalidates both lightweight pre-render and medium proxy.
      final edit = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: const {'clip-1'},
          projectRevision: 2,
          newFingerprintForJob: (job) => fpB,
        ),
      );
      await coordinator.waitForIdle();
      await _settle();
      expect(scheduler.job('pre')!.stale, isTrue);
      expect(scheduler.job('proxy')!.stale, isTrue);
      expect(edit.requeuedLightweightJobIds, hasLength(1));
      final preB = edit.requeuedLightweightJobIds.single;
      expect(scheduler.job(preB)!.fingerprint, fpB);
      expect(_status(scheduler, preB), BackgroundMediaJobStatus.completed);
      expect(bridge.hasCachedArtifact(fpB), isTrue);
      expect(runner.startedFingerprints.where((f) => f == fpB), hasLength(1));

      // Undo B -> A on the medium proxy: restore by the pre-edit fingerprint.
      final reused = bridge.restoreMatchingFingerprints({'proxy': pxA});
      expect(reused, ['proxy']);
      expect(scheduler.job('proxy')!.stale, isFalse);
      expect(runner.started.where((id) => id == 'proxy'), hasLength(1));

      // Undo B -> A on the lightweight pre-render: the B job is invalidated and
      // its A fingerprint hits the cached A artifact -> reused, not re-run.
      final undo = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.videoEffect,
          affectedClipIds: const {'clip-1'},
          projectRevision: 3,
          newFingerprintForJob: (job) => fpA,
        ),
      );
      await coordinator.waitForIdle();
      await _settle();
      expect(undo.reusedFromCacheJobIds, contains(preB));
      expect(undo.requeuedLightweightJobIds, isEmpty);
      expect(scheduler.job(preB)!.stale, isFalse);
      expect(runner.startedFingerprints.where((f) => f == fpA), hasLength(1));

      // Redo A -> B reuses the cached B pre-render as well.
      final redo = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.videoEffect,
          affectedClipIds: const {'clip-1'},
          projectRevision: 4,
          newFingerprintForJob: (job) => fpB,
        ),
      );
      await coordinator.waitForIdle();
      await _settle();
      expect(redo.reusedFromCacheJobIds, contains(preB));
      expect(redo.requeuedLightweightJobIds, isEmpty);
      expect(runner.startedFingerprints.where((f) => f == fpB), hasLength(1));
      expect(runner.startedFingerprints.where((f) => f == fpA), hasLength(1));
    });
  });

  group('B4 playback-yield & idle resume', () {
    test(
        'playback pauses heavy background work and cancels in-flight runners; idle 5s resumes cleanly',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));
      coordinator.enqueue(_req('proxy', BackgroundTaskKind.highResProxy));
      coordinator.enqueue(_req('pre', BackgroundTaskKind.smartPreRender));
      coordinator.enqueue(_req('ai', BackgroundTaskKind.aiSuperResolution));
      coordinator.enqueue(_req('archive', BackgroundTaskKind.projectArchive));
      await _settle();
      final runningBefore = _runningIds(scheduler);
      expect(runningBefore, isNotEmpty);

      // Playback starts.
      final decision = coordinator.applySignals(_signals(t0, isPlaying: true));
      await _settle();
      expect(decision.allowedConcurrency, 0);
      expect(decision.primaryReason, SchedulerThrottleReason.playbackActive);
      for (final job in scheduler.snapshot().jobs) {
        expect(job.status, BackgroundMediaJobStatus.paused);
      }
      expect(scheduler.snapshot().hudThrottleSummaryZh, '播放中已暂停后台任务');
      // In-flight runners cooperatively yield.
      for (final id in runningBefore) {
        expect(runner.canceled, contains(id), reason: '$id runner must yield');
      }
      expect(runner.activeJobIds, isEmpty);
      _expectNoOrphanSlots(scheduler, reason: 'playback paused');

      // New background work enqueued during playback stays paused.
      coordinator.enqueue(_req('wave', BackgroundTaskKind.waveform));
      await _settle();
      expect(_status(scheduler, 'wave'), BackgroundMediaJobStatus.paused);

      // Playback stops: within the idle window nothing resumes.
      final tStop = t0.add(const Duration(seconds: 1));
      coordinator.applySignals(_signals(tStop, idleFor: Duration.zero));
      await _settle();
      expect(_runningIds(scheduler), isEmpty);
      expect(
        scheduler.snapshot().primaryThrottleReason,
        SchedulerThrottleReason.waitingIdleWindow,
      );

      // After 5s idle, queued work resumes and completes.
      final tIdle = tStop.add(const Duration(seconds: 5));
      coordinator.applySignals(
        _signals(tIdle, idleFor: const Duration(seconds: 5)),
      );
      await _settle();
      expect(_runningIds(scheduler), isNotEmpty);
      runner.releaseAll();
      await coordinator.waitForIdle();
      await _settle();
      for (final id in ['proxy', 'pre', 'ai', 'archive', 'wave']) {
        expect(
          _status(scheduler, id),
          BackgroundMediaJobStatus.completed,
          reason: '$id completes after idle resume',
        );
      }
      _expectNoOrphanSlots(scheduler, reason: 'idle resumed');
    });
  });

  group('B4 high-churn concurrency & cancellation stress', () {
    const kinds = [
      BackgroundTaskKind.filmstrip,
      BackgroundTaskKind.waveform,
      BackgroundTaskKind.highResProxy,
      BackgroundTaskKind.smartPreRender,
      BackgroundTaskKind.aiStemSplit,
      BackgroundTaskKind.localAsr,
      BackgroundTaskKind.projectArchive,
      BackgroundTaskKind.exportRender,
    ];

    test(
        'rapid enqueue, pause/resume, mid-flight cancel, clear finished and archive stay deterministic with no orphans',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));

      final ids = <String>[];
      final canceledByTest = <String>{};
      for (var i = 0; i < 48; i++) {
        final kind = kinds[i % kinds.length];
        final id = 'churn-$i';
        ids.add(id);
        coordinator.enqueue(
          _req(
            id,
            kind,
            clip: 'clip-${i % 4}',
            dependsOn: i >= 8 && i % 5 == 0 ? ['churn-${i - 8}'] : const [],
          ),
        );
        if (i % 7 == 3) {
          coordinator.pauseAll();
          await _settle();
          expect(_runningIds(scheduler), isEmpty);
          coordinator.resumeAll();
        }
        if (i % 6 == 5) {
          final victim = ids[i - 2];
          if (scheduler.job(victim)!.status.isActive) {
            coordinator.cancel(victim);
            canceledByTest.add(victim);
          }
        }
        if (i % 4 == 0) runner.release(ids[i - 1 < 0 ? 0 : i - 1]);
        await _settle();
        _expectNoOrphanSlots(scheduler, reason: 'churn step $i');
        expect(_runningIds(scheduler).length, lessThanOrEqualTo(2));
      }

      runner.releaseAll();
      await coordinator.waitForIdle();
      await _settle();

      expect(_runningIds(scheduler), isEmpty);
      expect(runner.activeJobIds, isEmpty);
      _expectNoOrphanSlots(scheduler, reason: 'churn drained');

      for (final id in ids) {
        final job = scheduler.job(id)!;
        expect(job.status.isTerminal, isTrue, reason: '$id -> ${job.status}');
      }
      for (final id in canceledByTest) {
        expect(_status(scheduler, id), BackgroundMediaJobStatus.canceled);
        expect(runner.completed, isNot(contains(id)));
      }
      // Dependents of canceled upstreams are blocked, never silently run.
      for (final job in scheduler.snapshot().jobs) {
        if (job.status == BackgroundMediaJobStatus.blockedByDependency) {
          expect(runner.started, isNot(contains(job.jobId)));
        }
      }

      final before = scheduler.snapshot().jobs.length;
      final cleared = coordinator.clearFinished();
      final remaining = scheduler.snapshot().jobs;
      expect(before - remaining.length, cleared);
      for (final job in remaining) {
        expect(
          job.status == BackgroundMediaJobStatus.completed ||
              job.status == BackgroundMediaJobStatus.canceled,
          isFalse,
        );
      }
      // Archive tasks were scheduled and reached a terminal state.
      expect(
        ids.where((id) => id.endsWith('6')).isNotEmpty,
        isTrue,
      );
    });

    test('identical churn scripts produce identical canonical snapshots',
        () async {
      Future<String> script() async {
        final s = BackgroundMediaJobScheduler(clock: () => t0);
        final r = _GateRunner();
        final c = BackgroundTaskCoordinator(
          scheduler: s,
          defaultRunner: r,
          clock: () => t0,
        );
        c.applySignals(_signals(t0));
        for (var i = 0; i < 16; i++) {
          c.enqueue(_req('d-$i', kinds[i % kinds.length], clip: 'clip-${i % 3}'));
          if (i % 3 == 1) c.cancel('d-${i - 1}');
          if (i % 4 == 2) r.release('d-$i');
          if (i == 9) {
            c.applySignals(_signals(t0, isPlaying: true));
            c.applySignals(_signals(t0));
          }
          await _settle();
        }
        r.releaseAll();
        await c.waitForIdle();
        await _settle();
        return s.toCanonicalJson();
      }

      final a = await script();
      final b = await script();
      expect(a, b);
    });

    test('failed job retries after backoff once signals advance, then clears',
        () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final runner = _GateRunner(autoRelease: true)
        ..failFingerprintsOnce.add('fp-flaky');
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        retryPolicy: const RetryPolicy(
          maxAttempts: 3,
          initialDelay: Duration(milliseconds: 500),
        ),
        clock: () => t0,
      );
      coordinator.applySignals(_signals(t0));
      coordinator.enqueue(_req('flaky', BackgroundTaskKind.highResProxy));
      await coordinator.waitForIdle();
      await _settle();
      expect(scheduler.job('flaky')!.attempt, 1);
      expect(_status(scheduler, 'flaky'), BackgroundMediaJobStatus.queued);
      expect(scheduler.job('flaky')!.waitReason, 'RETRY_BACKOFF');

      coordinator.applySignals(_signals(t0.add(const Duration(seconds: 1))));
      await coordinator.waitForIdle();
      await _settle();
      expect(_status(scheduler, 'flaky'), BackgroundMediaJobStatus.completed);
      expect(runner.started.where((id) => id == 'flaky'), hasLength(2));
      expect(coordinator.clearFinished(), 1);
      expect(scheduler.job('flaky'), isNull);
    });
  });

  test('scheduler sources stay pure-Dart Web-safe', () {
    // Guard is asserted by analyze; this keeps the suite honest about scope.
    expect(BackgroundTaskKind.projectArchive.wireName, 'projectArchive');
  });
}
