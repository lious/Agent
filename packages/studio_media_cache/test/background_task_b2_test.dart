import 'dart:async';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

final class _CountingRunner implements BackgroundTaskRunner {
  _CountingRunner({this.holdCompleter});

  final Completer<void>? holdCompleter;
  int runCount = 0;
  int cancelCount = 0;
  final List<String> ranJobIds = [];
  final List<String> ranFingerprints = [];

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    runCount++;
    ranJobIds.add(context.job.jobId);
    ranFingerprints.add(context.job.fingerprint);
    context.cancellationToken.addListener(() {
      cancelCount++;
    });
    if (holdCompleter != null) {
      await Future.any<void>([
        holdCompleter!.future,
        context.cancellationToken.onCanceled,
      ]);
      if (context.cancellationToken.isCanceled) {
        return const BackgroundTaskRunResult();
      }
    }
    context.reportProgress(1.0, stage: 'done');
    return BackgroundTaskRunResult(
      outputFingerprint: 'out:${context.job.fingerprint}',
      metadata: {'kind': context.job.kind?.wireName ?? 'unknown'},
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

void main() {
  final baseNow = DateTime.utc(2026, 12, 24, 10, 0, 0);

  group('B2 UpstreamFingerprintChain', () {
    test('deterministic hash depends on upstream fingerprints, params, range, not absolute path', () {
      final fp1 = UpstreamFingerprintChain.computeOutputFingerprint(
        kind: BackgroundTaskKind.smartPreRender,
        sourceContentHash: 'sha256-abc',
        upstreamOutputFingerprints: const ['up-1', 'up-2'],
        parameters: const {'exposure': '0.5', 'lut': 'warm'},
        startUs: 0,
        endUs: 2000000,
      );
      final fp2 = UpstreamFingerprintChain.computeOutputFingerprint(
        kind: BackgroundTaskKind.smartPreRender,
        sourceContentHash: 'sha256-abc',
        upstreamOutputFingerprints: const ['up-1', 'up-2'],
        parameters: const {'lut': 'warm', 'exposure': '0.5'},
        startUs: 0,
        endUs: 2000000,
      );
      final fpChangedUpstream = UpstreamFingerprintChain.computeOutputFingerprint(
        kind: BackgroundTaskKind.smartPreRender,
        sourceContentHash: 'sha256-abc',
        upstreamOutputFingerprints: const ['up-1', 'up-3'],
        parameters: const {'exposure': '0.5', 'lut': 'warm'},
        startUs: 0,
        endUs: 2000000,
      );

      expect(fp1, equals(fp2));
      expect(fp1, isNot(equals(fpChangedUpstream)));
    });
  });

  group('B2 ProjectInvalidationBridge & SmartRenderCache.invalidate', () {
    test('clip effect change invalidates only overlapping SmartRenderCache range and preserves tail', () async {
      final scheduler = BackgroundMediaJobScheduler();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        clock: () => baseNow,
      );
      final cache = SmartRenderCache();
      final staleExports = <String>{};
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: cache,
        staleExportJobIds: staleExports,
      );

      const fp = 'fp-timeline-v1';
      // Cached 0s..10s
      cache.put(
        id: 'seg-full',
        fingerprint: fp,
        range: InterchangeRange(
          start: InterchangeTime(numerator: 0, denominator: 1000000),
          end: InterchangeTime(numerator: 10000000, denominator: 1000000),
        ),
        payloadRef: 'cache://seg-full',
      );

      // Modify clip effect in 2s..5s
      final result = bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.videoEffect,
          affectedClipIds: {'clip-1'},
          affectedStartUs: 2000000,
          affectedEndUs: 5000000,
          projectRevision: 2,
          reason: 'color_grade_updated',
        ),
      );

      expect(result.invalidatedCacheRanges, hasLength(1));
      expect(cache.stats.dirtyRanges, hasLength(1));

      // Overlapping 2s..5s is a miss
      final dirtyLookup = cache.query(
        fingerprint: fp,
        range: InterchangeRange(
          start: InterchangeTime(numerator: 2000000, denominator: 1000000),
          end: InterchangeTime(numerator: 5000000, denominator: 1000000),
        ),
      );
      expect(dirtyLookup.isMiss, isTrue);

      // Unchanged head 0s..2s and tail 5s..10s stay full hits
      final headLookup = cache.query(
        fingerprint: fp,
        range: InterchangeRange(
          start: InterchangeTime(numerator: 0, denominator: 1000000),
          end: InterchangeTime(numerator: 2000000, denominator: 1000000),
        ),
      );
      final tailLookup = cache.query(
        fingerprint: fp,
        range: InterchangeRange(
          start: InterchangeTime(numerator: 5000000, denominator: 1000000),
          end: InterchangeTime(numerator: 10000000, denominator: 1000000),
        ),
      );
      expect(headLookup.isFullHit, isTrue);
      expect(tailLookup.isFullHit, isTrue);
    });

    test('clip trim (clipRange) and audioGain do NOT invalidate waveform; captionTextOrStyle does NOT invalidate video/audio caches', () async {
      final scheduler = BackgroundMediaJobScheduler();
      final runner = _CountingRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => baseNow,
      );
      coordinator.applySignals(_idleSignals(baseNow));

      final cache = SmartRenderCache();
      cache.put(
        id: 'seg-1',
        fingerprint: 'fp-1',
        range: InterchangeRange(
          start: InterchangeTime(numerator: 0, denominator: 1000000),
          end: InterchangeTime(numerator: 5000000, denominator: 1000000),
        ),
      );
      final queue = RenderQueueManager();
      final exportJobId = queue.enqueue(
        timelineId: 'tl-1',
        outputName: 'out.mp4',
        preset: ExportPreset.h264,
        revision: 'r1',
      );
      final staleExports = <String>{};
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: cache,
        renderQueue: queue,
        staleExportJobIds: staleExports,
      );

      final wfJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'wf-clip1',
              priority: MediaJobPriority.projectBackgroundProxy,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.waveform,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      final proxyJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'proxy-clip1',
              priority: MediaJobPriority.selectedHighResProxy,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.highResProxy,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      final preJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'pre-clip1',
              priority: MediaJobPriority.playheadDirtyPrerender,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.smartPreRender,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      await coordinator.waitForIdle();

      // 1. Caption style change -> zero burn-in: does NOT invalidate waveform, proxy, smartPreRender, SmartRenderCache, or export
      final captionRes = bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.captionTextOrStyle,
          affectedClipIds: {'clip-1'},
          affectedStartUs: 0,
          affectedEndUs: 5000000,
          projectRevision: 2,
        ),
      );
      expect(scheduler.job(wfJob.jobId)!.stale, isFalse);
      expect(scheduler.job(proxyJob.jobId)!.stale, isFalse);
      expect(scheduler.job(preJob.jobId)!.stale, isFalse);
      expect(captionRes.invalidatedCacheRanges, isEmpty);
      expect(staleExports, isEmpty);

      // 2. Clip trim (source unchanged) -> waveform stays valid, smartPreRender stale, export stale
      bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.clipRange,
          affectedClipIds: {'clip-1'},
          affectedStartUs: 0,
          affectedEndUs: 2000000,
          projectRevision: 3,
        ),
      );
      expect(scheduler.job(wfJob.jobId)!.stale, isFalse);
      expect(scheduler.job(preJob.jobId)!.stale, isTrue);
      expect(staleExports, contains(exportJobId));

      // Clear stale for next check
      staleExports.clear();
      scheduler.clearStale(preJob.jobId);

      // 3. Audio gain change -> waveform stays valid, smartPreRender & export stale
      bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.audioGain,
          affectedClipIds: {'clip-1'},
          affectedStartUs: 0,
          affectedEndUs: 2000000,
          projectRevision: 4,
        ),
      );
      expect(scheduler.job(wfJob.jobId)!.stale, isFalse);
      expect(scheduler.job(preJob.jobId)!.stale, isTrue);
      expect(staleExports, contains(exportJobId));
    });

    test('upstream AI artifact change marks dependent downstream jobs stale per B1 DAG', () async {
      final scheduler = BackgroundMediaJobScheduler();
      final runner = _CountingRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => baseNow,
      );
      coordinator.applySignals(_idleSignals(baseNow));

      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
      );

      final stemJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'stem-v1',
              priority: MediaJobPriority.projectBackgroundProxy,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.aiStemSplit,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      final asrJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'asr-v1',
              priority: MediaJobPriority.projectBackgroundProxy,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.localAsr,
              dependsOn: [stemJob.jobId],
              targetClipId: 'clip-1',
            ),
          )
          .job;
      final preJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'pre-v1',
              priority: MediaJobPriority.playheadDirtyPrerender,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.smartPreRender,
              dependsOn: [stemJob.jobId],
              targetClipId: 'clip-1',
            ),
          )
          .job;
      await coordinator.waitForIdle();

      final result = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.upstreamAiOutput,
          upstreamChangedJobIds: {stemJob.jobId},
          projectRevision: 2,
          reason: 'stem_split_replaced',
        ),
      );

      expect(scheduler.job(asrJob.jobId)!.stale, isTrue);
      expect(scheduler.job(preJob.jobId)!.stale, isTrue);
      expect(result.invalidationReport.staleJobIds, containsAll([asrJob.jobId, preJob.jobId]));
    });

    test('lightweight running task auto-cancels and re-enqueues with new fingerprint; medium marks stale without auto-rerun; export never auto-reruns', () async {
      final scheduler = BackgroundMediaJobScheduler();
      final hold = Completer<void>();
      final lightweightRunner = _CountingRunner(holdCompleter: hold);
      final mediumRunner = _CountingRunner();
      final exportRunner = _CountingRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        runners: {
          BackgroundTaskKind.filmstrip: lightweightRunner,
          BackgroundTaskKind.highResProxy: mediumRunner,
          BackgroundTaskKind.exportRender: exportRunner,
        },
        clock: () => baseNow,
      );
      coordinator.applySignals(_idleSignals(baseNow));

      final staleExports = <String>{};
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
        staleExportJobIds: staleExports,
      );

      // First let medium & export complete
      final proxyJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'proxy-v1',
              priority: MediaJobPriority.selectedHighResProxy,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.highResProxy,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      final expJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'export-v1',
              priority: MediaJobPriority.projectBackgroundProxy,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.exportRender,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      await coordinator.waitForIdle();

      // Now enqueue lightweight filmstrip which stays running via hold
      final filmJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'film-v1',
              priority: MediaJobPriority.playheadDirtyPrerender,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.filmstrip,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      await Future<void>.delayed(Duration.zero);
      expect(scheduler.job(filmJob.jobId)!.status, BackgroundMediaJobStatus.running);
      expect(mediumRunner.runCount, 1);
      expect(exportRunner.runCount, 1);

      // Source media changes -> affects lightweight, medium, and export
      final res = bridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: const {'clip-1'},
          projectRevision: 2,
          newFingerprintForJob: (job) => '${job.fingerprint}-rev2',
        ),
      );

      // Release hold so canceled/new lightweight jobs can settle
      hold.complete();
      await coordinator.waitForIdle();

      // Lightweight: old job canceled and new job enqueued & ran with new fingerprint
      expect(scheduler.job(filmJob.jobId)!.status, BackgroundMediaJobStatus.canceled);
      expect(res.requeuedLightweightJobIds, hasLength(1));
      final requeuedJob = scheduler.job(res.requeuedLightweightJobIds.single)!;
      expect(requeuedJob.fingerprint, 'film-v1-rev2');
      expect(lightweightRunner.ranFingerprints, contains('film-v1-rev2'));

      // Medium: marked stale, NOT auto-rerun
      expect(scheduler.job(proxyJob.jobId)!.stale, isTrue);
      expect(mediumRunner.runCount, 1);

      // Export: marked stale & recorded in staleExportJobIds, NEVER auto-rerun
      expect(scheduler.job(expJob.jobId)!.stale, isTrue);
      expect(staleExports, contains(expJob.jobId));
      expect(exportRunner.runCount, 1);
    });

    test('undo fingerprint reuse restores cached completed artifact and clears stale without rerunning', () async {
      final scheduler = BackgroundMediaJobScheduler();
      final runner = _CountingRunner();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        defaultRunner: runner,
        clock: () => baseNow,
      );
      coordinator.applySignals(_idleSignals(baseNow));

      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
      );

      final preJob = coordinator
          .enqueue(
            BackgroundMediaJobRequest(
              fingerprint: 'pre-rev1',
              priority: MediaJobPriority.playheadDirtyPrerender,
              estimatedBytes: 1024,
              kind: BackgroundTaskKind.smartPreRender,
              targetClipId: 'clip-1',
            ),
          )
          .job;
      await coordinator.waitForIdle();
      expect(runner.runCount, 1);
      expect(bridge.hasCachedArtifact('pre-rev1'), isTrue);

      // Edit invalidates preJob
      bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.videoEffect,
          affectedClipIds: {'clip-1'},
          projectRevision: 2,
        ),
      );
      expect(scheduler.job(preJob.jobId)!.stale, isTrue);

      // Undo restores fingerprint back to 'pre-rev1'
      final reused = bridge.restoreMatchingFingerprints({
        preJob.jobId: 'pre-rev1',
      });
      expect(reused, contains(preJob.jobId));
      expect(scheduler.job(preJob.jobId)!.stale, isFalse);
      // Runner was NOT called again!
      expect(runner.runCount, 1);
    });

    test('staleExportJobIds cleared when re-enqueued or dismissed', () {
      final scheduler = BackgroundMediaJobScheduler();
      final coordinator = BackgroundTaskCoordinator(
        scheduler: scheduler,
        clock: () => baseNow,
      );
      final queue = RenderQueueManager();
      final j1 = queue.enqueue(
        timelineId: 'tl',
        outputName: 'a.mp4',
        preset: ExportPreset.h264,
        revision: 'r1',
      );
      final j2 = queue.enqueue(
        timelineId: 'tl',
        outputName: 'b.mp4',
        preset: ExportPreset.webm,
        revision: 'r1',
      );
      final stale = <String>{};
      final bridge = ProjectInvalidationBridge(
        coordinator: coordinator,
        smartRenderCache: SmartRenderCache(),
        renderQueue: queue,
        staleExportJobIds: stale,
      );

      bridge.propagateChange(
        const ProjectChangeInput(
          domain: ChangeDomain.videoEffect,
          affectedClipIds: {'clip-1'},
          projectRevision: 2,
        ),
      );
      expect(stale, containsAll([j1, j2]));

      final j1New = queue.enqueue(
        timelineId: 'tl',
        outputName: 'a-v2.mp4',
        preset: ExportPreset.h264,
        revision: 'r2',
      );
      bridge.markExportReenqueued(replacedJobId: j1, newJobId: j1New);
      expect(stale, isNot(contains(j1)));
      expect(stale, isNot(contains(j1New)));
      expect(stale, contains(j2));

      bridge.dismissStaleExport(j2);
      expect(stale, isEmpty);
    });
  });
}
