import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';

SchedulerRuntimeSignals _idleSignals(DateTime now, {bool isPlaying = false}) =>
    SchedulerRuntimeSignals(
      isPlaying: isPlaying,
      lastActivityAt: now.subtract(const Duration(seconds: 30)),
      now: now,
      batteryLevelPercent: 90,
      isCharging: true,
      thermalState: SchedulerThermalState.nominal,
      availableDiskBudgetBytes: 8 * 1024 * 1024 * 1024,
    );

final class _CompleterRunner implements BackgroundTaskRunner {
  _CompleterRunner(this.onRun, {this.supportsCooperativePause = false});

  final Future<BackgroundTaskRunResult> Function(BackgroundTaskContext ctx)
      onRun;

  @override
  final bool supportsCooperativePause;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) =>
      onRun(context);
}

void main() {
  final t0 = DateTime.utc(2026, 12, 28, 12, 0, 0);

  group('T20: Background task dependencies, priority, starvation & export blocking', () {
    test('DAG downstream never starts before upstream completes; same-tier ordering is deterministic', () {
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 1),
        clock: () => t0,
      );
      scheduler.applySignals(_idleSignals(t0));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'up-probe',
          fingerprint: 'fp-up',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'down-proxy',
          fingerprint: 'fp-down',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.highResProxy,
          dependsOn: const ['up-probe'],
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'far-prerender',
          fingerprint: 'fp-far',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          distanceToPlayheadMs: 5000,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'near-prerender',
          fingerprint: 'fp-near',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          distanceToPlayheadMs: 100,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );

      expect(scheduler.job('up-probe')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('down-proxy')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('down-proxy')!.waitReason, 'WAITING_DEPENDENCY:up-probe');

      scheduler.complete('up-probe');
      // Next by weight -> smartPreRender (90) > highResProxy (70), and near (100ms) < far (5000ms)
      expect(scheduler.job('near-prerender')!.status, BackgroundMediaJobStatus.running);
      scheduler.complete('near-prerender');
      expect(scheduler.job('far-prerender')!.status, BackgroundMediaJobStatus.running);
      scheduler.complete('far-prerender');
      expect(scheduler.job('down-proxy')!.status, BackgroundMediaJobStatus.running);
    });

    test('D7 user export queued/running blocks new background derived tasks including sourceProbe & smartPreRender; paused does NOT block', () {
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 2),
        clock: () => t0,
      );
      scheduler.applySignals(_idleSignals(t0));

      // User export is queued/running in D7 RenderQueueManager
      scheduler.setUserExportActive(true);

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'probe-1',
          fingerprint: 'fp-probe-1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'prerender-1',
          fingerprint: 'fp-prerender-1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );

      expect(scheduler.job('probe-1')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('probe-1')!.waitReason, 'EXPORT_ACTIVE_DEGRADED');
      expect(scheduler.job('prerender-1')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('prerender-1')!.waitReason, 'EXPORT_ACTIVE_DEGRADED');

      // When user export is paused -> setUserExportActive(false) -> background derived tasks start
      scheduler.setUserExportActive(false);
      expect(scheduler.job('probe-1')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('prerender-1')!.status, BackgroundMediaJobStatus.running);
    });

    test('Anti-starvation: runnable lower-tier task waiting >=120s crosses priority tiers, but NEVER passes waiting runnable user export (110) or user archive (105), even on equality', () {
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 1),
        clock: () => t0,
      );
      scheduler.applySignals(_idleSignals(t0));

      // Fill slot with a running job
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'blocker',
          fingerprint: 'fp-blocker',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(scheduler.job('blocker')!.status, BackgroundMediaJobStatus.running);

      // Lower-tier runnable task enters queue at t0
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'low-proxy',
          fingerprint: 'fp-low-proxy',
          priority: MediaJobPriority.projectBackgroundProxy,
          kind: BackgroundTaskKind.highResProxy,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );

      // Advance 120 seconds: low-proxy enters starvation band
      final t120 = t0.add(const Duration(seconds: 120));
      scheduler.applySignals(_idleSignals(t120));

      // Fresh top-tier background derived task arrives at t120
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'fresh-probe',
          fingerprint: 'fp-fresh-probe',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t120,
        ),
      );

      // Complete blocker -> starving low-proxy MUST run before fresh-probe!
      scheduler.complete('blocker');
      expect(scheduler.job('low-proxy')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('fresh-probe')!.status, BackgroundMediaJobStatus.queued);

      // Now advance another 130 seconds so fresh-probe & a smartPreRender are >120s starving
      final t125 = t120.add(const Duration(seconds: 5));
      scheduler.applySignals(_idleSignals(t125));
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'starving-prerender',
          fingerprint: 'fp-starving-prerender',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          estimatedBytes: 1024,
          createdAt: t125,
        ),
      );

      final t260 = t125.add(const Duration(seconds: 135));
      scheduler.applySignals(_idleSignals(t260));

      // User-initiated archive arrives at t260 (effective weight 105, top tier)
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'user-archive',
          fingerprint: 'fp-user-archive',
          priority: MediaJobPriority.projectBackgroundProxy,
          kind: BackgroundTaskKind.projectArchive,
          userInitiated: true,
          estimatedBytes: 1024,
          createdAt: t260,
        ),
      );
      expect(scheduler.job('user-archive')!.priority, MediaJobPriority.playheadDirtyPrerender);
      expect(scheduler.job('user-archive')!.effectivePriorityWeight, 105);
      expect(scheduler.job('user-archive')!.writeLocks, contains('archive:write'));

      // User-initiated export mirror arrives at t260 (effective weight 110)
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'user-export',
          fingerprint: 'fp-user-export',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.exportRender,
          userInitiated: true,
          estimatedBytes: 1024,
          createdAt: t260,
        ),
      );
      expect(scheduler.job('user-export')!.effectivePriorityWeight, 110);

      // Direct comparator check: starving sourceProbe & smartPreRender (>120s) MUST sort AFTER user-export and user-archive
      final probeJob = scheduler.job('fresh-probe')!;
      final preRenderJob = scheduler.job('starving-prerender')!;
      final archiveJob = scheduler.job('user-archive')!;
      final exportJob = scheduler.job('user-export')!;
      expect(compareBackgroundMediaJobsAt(exportJob, probeJob, now: t260), lessThan(0));
      expect(compareBackgroundMediaJobsAt(archiveJob, probeJob, now: t260), lessThan(0));
      expect(compareBackgroundMediaJobsAt(exportJob, preRenderJob, now: t260), lessThan(0));
      expect(compareBackgroundMediaJobsAt(archiveJob, preRenderJob, now: t260), lessThan(0));
      expect(compareBackgroundMediaJobsAt(exportJob, archiveJob, now: t260), lessThan(0));

      // user-export immediately takes the slot ahead of starving background jobs, then user-archive!
      expect(scheduler.job('user-export')!.status, BackgroundMediaJobStatus.running);
      scheduler.complete('user-export');
      expect(scheduler.job('user-archive')!.status, BackgroundMediaJobStatus.running);
      scheduler.complete('user-archive');
      expect(scheduler.job('low-proxy')!.status, BackgroundMediaJobStatus.running);
    });
  });

  group('T21: Mutual exclusion, deduplication, single archive writer & throttle', () {
    test('Only one projectArchive writes at a time (archive:write lock); duplicate fingerprints merge; playback pauses background', () {
      final scheduler = BackgroundMediaJobScheduler(
        policy: IdleThrottlePolicy(idleConcurrency: 4),
        clock: () => t0,
      );
      scheduler.applySignals(_idleSignals(t0));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'arch-1',
          fingerprint: 'fp-arch-1',
          priority: MediaJobPriority.projectBackgroundProxy,
          kind: BackgroundTaskKind.projectArchive,
          userInitiated: true,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'arch-2',
          fingerprint: 'fp-arch-2',
          priority: MediaJobPriority.projectBackgroundProxy,
          kind: BackgroundTaskKind.projectArchive,
          userInitiated: true,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(scheduler.job('arch-1')!.status, BackgroundMediaJobStatus.running);
      expect(scheduler.job('arch-2')!.status, BackgroundMediaJobStatus.queued);
      expect(scheduler.job('arch-2')!.waitReason, 'WRITE_LOCK_BUSY:archive:write');

      // Dedup same fingerprint
      final dup = scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'arch-1-dup',
          fingerprint: 'fp-arch-1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.projectArchive,
          userInitiated: true,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(dup.deduplicated, isTrue);
      expect(dup.job.jobId, 'arch-1');

      // Playback pauses background tasks
      scheduler.applySignals(_idleSignals(t0, isPlaying: true));
      expect(scheduler.job('arch-1')!.status, BackgroundMediaJobStatus.paused);
    });
  });

  group('T22 (Scheduler): Invalidation matrix, highResProxy rule, upstream rewire & project generation guard', () {
    test('Invalidation matrix matches R7 4.4: videoEffect does NOT invalidate highResProxy; clipMute/audioTrackMuteSolo only invalidate audio-bearing prerender & export; videoTrackMuteSolo & captionTrackMuteSolo follow R7', () {
      // videoEffect NEVER invalidates highResProxy
      expect(
        InvalidationPolicy.doesDomainAffectKind(
          ChangeDomain.videoEffect,
          BackgroundTaskKind.highResProxy,
        ),
        isFalse,
      );
      expect(
        InvalidationPolicy.doesDomainAffectKind(
          ChangeDomain.sourceMedia,
          BackgroundTaskKind.highResProxy,
        ),
        isTrue,
      );
      // clipRange invalidates clip-sampled filmstrip, not waveform or highResProxy
      expect(
        InvalidationPolicy.doesDomainAffectKind(
          ChangeDomain.clipRange,
          BackgroundTaskKind.filmstrip,
        ),
        isTrue,
      );
      expect(
        InvalidationPolicy.doesDomainAffectKind(
          ChangeDomain.clipRange,
          BackgroundTaskKind.waveform,
        ),
        isFalse,
      );

      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      scheduler.applySignals(_idleSignals(t0));

      void addCompleted(String id, BackgroundTaskKind kind, {Map<String, String> meta = const {}}) {
        scheduler.enqueue(
          BackgroundMediaJobRequest(
            jobId: id,
            fingerprint: 'fp-$id',
            priority: kind.defaultPriority,
            kind: kind,
            metadata: meta,
            estimatedBytes: 1024,
            createdAt: t0,
          ),
        );
        scheduler.complete(id);
      }

      addCompleted('vid-pre', BackgroundTaskKind.smartPreRender, meta: {'prerenderScope': 'videoOnly'});
      addCompleted('av-pre', BackgroundTaskKind.smartPreRender, meta: {'prerenderScope': 'withAudio'});
      addCompleted('wave', BackgroundTaskKind.waveform);
      addCompleted('proxy', BackgroundTaskKind.highResProxy);
      addCompleted('cap', BackgroundTaskKind.captionDelivery);
      addCompleted('exp', BackgroundTaskKind.exportRender);

      // 1. clipMute -> only av-pre and exp stale; vid-pre, wave, proxy, cap stay fresh
      final rClipMute = scheduler.invalidateByDomain(const ChangeEvent(domain: ChangeDomain.clipMute));
      expect(rClipMute.staleJobIds, unorderedEquals(['av-pre', 'exp']));
      for (final id in ['av-pre', 'exp']) {
        scheduler.clearStale(id);
      }

      // 2. audioTrackMuteSolo -> only av-pre and exp stale
      final rAudioTrack = scheduler.invalidateByDomain(const ChangeEvent(domain: ChangeDomain.audioTrackMuteSolo));
      expect(rAudioTrack.staleJobIds, unorderedEquals(['av-pre', 'exp']));
      for (final id in ['av-pre', 'exp']) {
        scheduler.clearStale(id);
      }

      // 3. videoTrackMuteSolo -> vid-pre, av-pre, exp stale; wave, proxy, cap NOT stale
      final rVideoTrack = scheduler.invalidateByDomain(const ChangeEvent(domain: ChangeDomain.videoTrackMuteSolo));
      expect(rVideoTrack.staleJobIds, unorderedEquals(['vid-pre', 'av-pre', 'exp']));
      for (final id in ['vid-pre', 'av-pre', 'exp']) {
        scheduler.clearStale(id);
      }

      // 4. captionTrackMuteSolo -> cap, av-pre, exp stale; vid-pre, wave, proxy NOT stale
      final rCapTrack = scheduler.invalidateByDomain(const ChangeEvent(domain: ChangeDomain.captionTrackMuteSolo));
      expect(rCapTrack.staleJobIds, unorderedEquals(['cap', 'av-pre', 'exp']));
    });

    test('Upstream rerun rewires downstream dependsOn to new upstream jobId and unblocks downstream', () {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final coordinator = BackgroundTaskCoordinator(scheduler: scheduler, clock: () => t0);
      coordinator.applySignals(_idleSignals(t0));

      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'up-1',
          fingerprint: 'fp-up-1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'down-1',
          fingerprint: 'fp-down-1',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.highResProxy,
          dependsOn: const ['up-1'],
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      scheduler.complete('up-1');
      scheduler.complete('down-1');
      scheduler.markStale('up-1', reason: 'SOURCE_CHANGED');

      final rerun = coordinator.rerunStaleJob('up-1', newFingerprint: 'fp-up-2', now: t0);
      final newUpId = rerun.job.jobId;
      expect(newUpId, isNot('up-1'));
      expect(scheduler.job('down-1')!.dependsOn, contains(newUpId));
      expect(scheduler.job('down-1')!.dependsOn, isNot(contains('up-1')));
    });

    test('Project generation guard prevents late completion from old generation from completing/notifying', () async {
      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final coordinator = BackgroundTaskCoordinator(scheduler: scheduler, clock: () => t0);
      var completedEvents = 0;
      coordinator.addCompletionListener((_, _) => completedEvents++);

      coordinator.registerRunner(
        BackgroundTaskKind.sourceProbe,
        _CompleterRunner((ctx) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return const BackgroundTaskRunResult(outputFingerprint: 'out-old');
        }),
      );
      coordinator.applySignals(_idleSignals(t0));
      scheduler.advanceProjectGeneration(projectId: 'proj-A');

      coordinator.enqueue(        BackgroundMediaJobRequest(
          jobId: 'old-job',
          fingerprint: 'fp-old',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(scheduler.job('old-job')!.projectId, 'proj-A');
      expect(scheduler.job('old-job')!.generation, 1);

      scheduler.advanceProjectGeneration(projectId: 'proj-B');
      coordinator.reconcileWithScheduler();
      await coordinator.waitForIdle();

      expect(scheduler.job('old-job')!.status, BackgroundMediaJobStatus.canceled);
      expect(completedEvents, 0);
    });
  });

  group('R4 §3.3: Single-permit filmstrip & waveform extraction', () {
    Future<({Directory root, MediaCacheSource source})> makeFixture() async {
      final root = await Directory.systemTemp.createTemp('step3-single-permit-');
      final path = '${root.path}/fixture.mkv';
      final generated = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-nostdin',
        '-f',
        'lavfi',
        '-i',
        'testsrc2=size=64x36:rate=8:duration=1',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=440:sample_rate=48000:duration=1',
        '-c:v',
        'mpeg4',
        '-c:a',
        'pcm_s16le',
        '-shortest',
        path,
      ]);
      expect(generated.exitCode, 0, reason: '${generated.stderr}');
      final hash = sha256.convert(await File(path).readAsBytes()).toString();
      final source = MediaCacheSource(
        assetId: 'clip-1',
        sourceHash: hash,
        uri: path,
        durationUs: 1000000,
      );
      return (root: root, source: source);
    }

    test('FfmpegFilmstripExtractor skips DerivedMediaLimiter when managedByScheduler is true and keeps it when false', () async {
      final fixture = await makeFixture();
      addTearDown(() => fixture.root.delete(recursive: true));

      // 1. Managed path: even with DerivedMediaLimiter saturated at 1/1, read()
      // completes without blocking and never touches a fresh limiter.
      final saturatedLimiter = DerivedMediaLimiter(
        filmstripLimit: 1,
        waveformLimit: 1,
        totalLimit: 1,
      );
      await saturatedLimiter.acquireFilmstrip();
      try {
        final managedExtractor = FfmpegFilmstripExtractor(
          cacheDirectory: '${fixture.root.path}/frames-managed',
          limiter: saturatedLimiter,
          managedByScheduler: true,
        );
        final frames = await managedExtractor
            .read(FilmstripRequest(fixture.source, frameCount: 2, thumbWidth: 32))
            .timeout(const Duration(seconds: 10));
        expect(frames.length, 2);
        expect(frames.every(isPng), isTrue);
        expect(saturatedLimiter.filmstripRunning, 1);
      } finally {
        saturatedLimiter.releaseFilmstrip();
      }

      final freshManagedLimiter = DerivedMediaLimiter();
      final managedFresh = FfmpegFilmstripExtractor(
        cacheDirectory: '${fixture.root.path}/frames-managed-fresh',
        limiter: freshManagedLimiter,
        managedByScheduler: true,
      );
      await managedFresh.read(
        FilmstripRequest(fixture.source, frameCount: 1, thumbWidth: 32),
      );
      expect(freshManagedLimiter.peakFilmstrip, 0);
      expect(freshManagedLimiter.peakTotal, 0);

      // 2. Unmanaged standalone path (default managedByScheduler: false):
      // blocks while DerivedMediaLimiter is saturated, then acquires/releases it.
      final unmanagedLimiter = DerivedMediaLimiter(
        filmstripLimit: 1,
        waveformLimit: 1,
        totalLimit: 1,
      );
      await unmanagedLimiter.acquireFilmstrip();
      final unmanagedExtractor = FfmpegFilmstripExtractor(
        cacheDirectory: '${fixture.root.path}/frames-unmanaged',
        limiter: unmanagedLimiter,
      );
      expect(unmanagedExtractor.managedByScheduler, isFalse);

      var completed = false;
      final readFuture = unmanagedExtractor
          .read(FilmstripRequest(fixture.source, frameCount: 1, thumbWidth: 32))
          .then((frames) {
            completed = true;
            return frames;
          });
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(completed, isFalse);

      unmanagedLimiter.releaseFilmstrip();
      final unmanagedFrames = await readFuture.timeout(const Duration(seconds: 10));
      expect(unmanagedFrames.length, 1);
      expect(unmanagedLimiter.peakFilmstrip, 1);
      expect(unmanagedLimiter.filmstripRunning, 0);
    });

    test('FfmpegWaveformPeakExtractor skips DerivedMediaLimiter when managedByScheduler is true (explicit or via shared scheduler) and keeps it when false', () async {
      final fixture = await makeFixture();
      addTearDown(() => fixture.root.delete(recursive: true));

      // 1. Explicit managedByScheduler: true (e.g. invoked inside BackgroundTaskCoordinator runner)
      final saturatedLimiter = DerivedMediaLimiter(
        filmstripLimit: 1,
        waveformLimit: 1,
        totalLimit: 1,
      );
      await saturatedLimiter.acquireWaveform();
      try {
        final managedExtractor = FfmpegWaveformPeakExtractor(
          cacheDirectory: '${fixture.root.path}/peaks-managed',
          limiter: saturatedLimiter,
          managedByScheduler: true,
        );
        expect(managedExtractor.managedByScheduler, isTrue);
        final peaks = await managedExtractor
            .read(fixture.source)
            .timeout(const Duration(seconds: 10));
        expect(peaks.isComplete, isTrue);
        expect(saturatedLimiter.waveformRunning, 1);
      } finally {
        saturatedLimiter.releaseWaveform();
      }

      // 2. Shared scheduler injected -> managedByScheduler defaults to true and skips limiter
      final sharedScheduler = BackgroundMediaJobScheduler(clock: () => DateTime.now().toUtc());
      final sharedLimiter = DerivedMediaLimiter();
      final sharedExtractor = FfmpegWaveformPeakExtractor(
        cacheDirectory: '${fixture.root.path}/peaks-shared',
        limiter: sharedLimiter,
        scheduler: sharedScheduler,
      );
      expect(sharedExtractor.managedByScheduler, isTrue);
      final sharedPeaks = await sharedExtractor
          .read(fixture.source)
          .timeout(const Duration(seconds: 10));
      expect(sharedPeaks.isComplete, isTrue);
      expect(sharedLimiter.peakWaveform, 0);
      expect(sharedLimiter.peakTotal, 0);

      // 3. Unmanaged standalone path (no shared scheduler, default managedByScheduler: false):
      // blocks while DerivedMediaLimiter is saturated, then acquires/releases it.
      final unmanagedLimiter = DerivedMediaLimiter(
        filmstripLimit: 1,
        waveformLimit: 1,
        totalLimit: 1,
      );
      await unmanagedLimiter.acquireWaveform();
      final unmanagedExtractor = FfmpegWaveformPeakExtractor(
        cacheDirectory: '${fixture.root.path}/peaks-unmanaged',
        limiter: unmanagedLimiter,
      );
      expect(unmanagedExtractor.managedByScheduler, isFalse);

      var completed = false;
      final readFuture = unmanagedExtractor.read(fixture.source).then((peaks) {
        completed = true;
        return peaks;
      });
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(completed, isFalse);

      unmanagedLimiter.releaseWaveform();
      final unmanagedPeaks = await readFuture.timeout(const Duration(seconds: 10));
      expect(unmanagedPeaks.isComplete, isTrue);
      expect(unmanagedLimiter.peakWaveform, 1);
      expect(unmanagedLimiter.waveformRunning, 0);
    });

    test('BackgroundTaskCoordinator runners with managedByScheduler: true acquire permit only once on shared scheduler', () async {
      final fixture = await makeFixture();
      addTearDown(() => fixture.root.delete(recursive: true));

      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final coordinator = BackgroundTaskCoordinator(scheduler: scheduler, clock: () => t0);
      final unusedLimiter = DerivedMediaLimiter(
        filmstripLimit: 1,
        waveformLimit: 1,
        totalLimit: 1,
      );
      // Saturate DerivedMediaLimiter to prove neither runner touches it.
      await unusedLimiter.acquireFilmstrip();
      try {
        final filmstripExtractor = FfmpegFilmstripExtractor(
          cacheDirectory: '${fixture.root.path}/runner-frames',
          limiter: unusedLimiter,
          managedByScheduler: true,
        );
        final waveformExtractor = FfmpegWaveformPeakExtractor(
          cacheDirectory: '${fixture.root.path}/runner-peaks',
          limiter: unusedLimiter,
          managedByScheduler: true,
        );

        coordinator.registerRunner(
          BackgroundTaskKind.filmstrip,
          _CompleterRunner((ctx) async {
            final frames = await filmstripExtractor.read(
              FilmstripRequest(fixture.source, frameCount: 1, thumbWidth: 32, requestId: ctx.job.jobId),
            );
            expect(frames.length, 1);
            return BackgroundTaskRunResult(outputFingerprint: ctx.job.fingerprint);
          }),
        );
        coordinator.registerRunner(
          BackgroundTaskKind.waveform,
          _CompleterRunner((ctx) async {
            final peaks = await waveformExtractor.read(fixture.source);
            expect(peaks.isComplete, isTrue);
            return BackgroundTaskRunResult(outputFingerprint: ctx.job.fingerprint);
          }),
        );

        coordinator.applySignals(_idleSignals(t0));
        coordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'filmstrip-managed-1',
            fingerprint: 'fp-filmstrip-managed-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.filmstrip,
            estimatedBytes: 1024,
            createdAt: t0,
          ),
        );
        coordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'waveform-managed-1',
            fingerprint: 'fp-waveform-managed-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.waveform,
            estimatedBytes: 1024,
            createdAt: t0,
          ),
        );

        await coordinator.waitForIdle().timeout(const Duration(seconds: 15));
        expect(scheduler.job('filmstrip-managed-1')!.status, BackgroundMediaJobStatus.completed);
        expect(scheduler.job('waveform-managed-1')!.status, BackgroundMediaJobStatus.completed);
        expect(unusedLimiter.peakWaveform, 0);
      } finally {
        unusedLimiter.releaseFilmstrip();
      }
    });

    test('SchedulerManagedFilmstripCachePort and SchedulerManagedWaveformCachePort route misses through shared scheduler (single permit, blocked by queued/running export, unblocked by paused export) and return cache hits immediately', () async {
      final fixture = await makeFixture();
      addTearDown(() => fixture.root.delete(recursive: true));

      final scheduler = BackgroundMediaJobScheduler(clock: () => t0);
      final coordinator = BackgroundTaskCoordinator(scheduler: scheduler, clock: () => t0);
      coordinator.applySignals(_idleSignals(t0));

      final saturatedLimiter = DerivedMediaLimiter(
        filmstripLimit: 1,
        waveformLimit: 1,
        totalLimit: 1,
      );
      await saturatedLimiter.acquireFilmstrip();
      try {
        final filmstripExtractor = FfmpegFilmstripExtractor(
          cacheDirectory: '${fixture.root.path}/port-frames',
          limiter: saturatedLimiter,
          managedByScheduler: true,
        );
        final waveformExtractor = FfmpegWaveformPeakExtractor(
          cacheDirectory: '${fixture.root.path}/port-peaks',
          limiter: saturatedLimiter,
          managedByScheduler: true,
        );
        final filmstripPort = SchedulerManagedFilmstripCachePort(
          extractor: filmstripExtractor,
          coordinator: coordinator,
        );
        final waveformPort = SchedulerManagedWaveformCachePort(
          extractor: waveformExtractor,
          coordinator: coordinator,
        );

        // 1. Active queued/running user export blocks both filmstrip and waveform cache misses.
        scheduler.setUserExportActive(true);
        coordinator.reconcileWithScheduler();

        var filmstripDone = false;
        var waveformDone = false;
        final filmstripReq = FilmstripRequest(
          fixture.source,
          frameCount: 1,
          thumbWidth: 32,
          requestId: 'port-fs-1',
        );
        final filmstripFuture = filmstripPort.read(filmstripReq).then((v) {
          filmstripDone = true;
          return v;
        });
        final waveformFuture = waveformPort.read(fixture.source).then((v) {
          waveformDone = true;
          return v;
        });

        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(filmstripDone, isFalse);
        expect(waveformDone, isFalse);
        final queuedKinds = scheduler
            .snapshot()
            .jobs
            .where((j) => j.status == BackgroundMediaJobStatus.queued)
            .map((j) => j.kind)
            .toSet();
        expect(queuedKinds, containsAll({BackgroundTaskKind.filmstrip, BackgroundTaskKind.waveform}));

        // 2. Paused export -> setUserExportActive(false) unblocks both, and neither touches DerivedMediaLimiter.
        scheduler.setUserExportActive(false);
        coordinator.reconcileWithScheduler();

        final frames = await filmstripFuture.timeout(const Duration(seconds: 15));
        final peaks = await waveformFuture.timeout(const Duration(seconds: 15));
        expect(frames, isNotNull);
        expect(frames!.length, 1);
        expect(peaks, isNotNull);
        expect(peaks!.isComplete, isTrue);
        expect(saturatedLimiter.peakWaveform, 0);

        // 3. Cache hits return immediately WITHOUT enqueuing or waiting, even while export is active!
        final jobCountBeforeHit = scheduler.snapshot().jobs.length;
        scheduler.setUserExportActive(true);
        coordinator.reconcileWithScheduler();

        final cachedFrames = await filmstripPort
            .read(filmstripReq)
            .timeout(const Duration(seconds: 2));
        final cachedPeaks = await waveformPort
            .read(fixture.source)
            .timeout(const Duration(seconds: 2));
        expect(cachedFrames, isNotNull);
        expect(cachedFrames!.length, 1);
        expect(cachedPeaks, isNotNull);
        expect(cachedPeaks!.isComplete, isTrue);
        expect(scheduler.snapshot().jobs.length, jobCountBeforeHit);
      } finally {
        saturatedLimiter.releaseFilmstrip();
      }
    });
  });
}
