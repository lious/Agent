import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 28, 14, 0, 0);

  DesktopWorkbenchSession makeSession() {
    final s = DesktopWorkbenchSession();
    s.backgroundSchedulerClock = () => t0;
    s.refreshBackgroundSchedulerStatus(notify: false);
    return s;
  }

  group('T22 (Workbench): Invalidation, per-task fingerprints, project switch & D7 export sync', () {
    test('Per-task fingerprints separate video, caption overlay, and audio/export; keyframes include values', () {
      final s = makeSession();
      final c = ProfessionalWorkbenchController(s);
      addTearDown(s.dispose);

      final v0 = s.videoPreRenderFingerprint();
      final a0 = s.audioAndExportFingerprint();
      final cap0 = s.captionOverlayFingerprint();
      final exp0 = c.fingerprintFor(exchange.ExportPreset.h264);

      // 1. Clip mute changes audio/export fingerprint & export preset fingerprint, NOT videoPreRenderFingerprint
      final firstClip = s.clips.first;
      s.selectClip(firstClip.id);
      s.toggleMuteSelected();
      expect(s.videoPreRenderFingerprint(), v0);
      expect(s.audioAndExportFingerprint(), isNot(a0));
      expect(c.fingerprintFor(exchange.ExportPreset.h264), isNot(exp0));

      // Toggle mute back
      s.toggleMuteSelected();
      expect(s.audioAndExportFingerprint(), a0);

      // 2. Keyframe value change (same length!) changes videoPreRenderFingerprint
      s.playheadUs = 100000;
      s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.5);
      final vKf1 = s.videoPreRenderFingerprint();
      expect(vKf1, isNot(v0));
      s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.8);
      final vKf2 = s.videoPreRenderFingerprint();
      expect(vKf2, isNot(vKf1));

      // 3. Caption track mute/solo changes captionOverlayFingerprint & audioAndExportFingerprint, NOT videoPreRenderFingerprint
      final vBeforeCap = s.videoPreRenderFingerprint();
      final aBeforeCap = s.audioAndExportFingerprint();
      final tracksWithCap = [
        ...s.tracks,
        const WorkbenchTrack(id: 'c1', muted: true),
      ];
      s.commitProfessional(s.professionalData, tracks: tracksWithCap);
      expect(s.captionOverlayFingerprint(), isNot(cap0));
      expect(s.audioAndExportFingerprint(), isNot(aBeforeCap));
      expect(s.videoPreRenderFingerprint(), vBeforeCap);
    });

    test('toggleMuteSelected and track mute/solo fire exact ChangeDomains', () {
      final s = makeSession();
      final events = <ChangeDomain>[];
      s.addProjectChangeListener((change) => events.add(change.domain));
      addTearDown(s.dispose);

      s.selectClip(s.clips.first.id);
      s.toggleMuteSelected();
      expect(events, contains(ChangeDomain.clipMute));

      events.clear();
      // Audio track mute
      final aTrack = s.tracks.firstWhere(
        (t) => t.id.toLowerCase().startsWith('a'),
        orElse: () => const WorkbenchTrack(id: 'a1'),
      );
      s.commitProfessional(
        s.professionalData,
        tracks: [
          for (final t in s.tracks)
            if (t.id == aTrack.id) t.copyWith(muted: !t.muted) else t,
          if (!s.tracks.any((t) => t.id == aTrack.id))
            aTrack.copyWith(muted: true),
        ],
      );
      expect(events, contains(ChangeDomain.audioTrackMuteSolo));

      events.clear();
      // Video track mute
      final vTrack = s.tracks.firstWhere((t) => t.id.toLowerCase().startsWith('v'));
      s.commitProfessional(
        s.professionalData,
        tracks: [
          for (final t in s.tracks)
            if (t.id == vTrack.id) t.copyWith(muted: !t.muted) else t,
        ],
      );
      expect(events, contains(ChangeDomain.videoTrackMuteSolo));

      events.clear();
      // Caption track mute
      s.commitProfessional(
        s.professionalData,
        tracks: [
          ...s.tracks.where((t) => t.id != 'c1'),
          const WorkbenchTrack(id: 'c1', muted: true),
        ],
      );
      expect(events, contains(ChangeDomain.captionTrackMuteSolo));
    });

    test('Panel session preview does not fire invalidation; apply fires once; cancel fires none', () {
      final s = makeSession();
      final events = <ChangeDomain>[];
      s.addProjectChangeListener((change) => events.add(change.domain));
      addTearDown(s.dispose);

      s.beginPanelSession(label: '调色');
      s.commitProfessionalPanelPreview({...s.professionalData, 'exposure': 0.5});
      s.commitProfessionalPanelPreview({...s.professionalData, 'exposure': 0.8});
      expect(events, isEmpty);

      s.cancelPanelSession();
      expect(events, isEmpty);

      s.beginPanelSession(label: '调色');
      s.commitProfessionalPanelPreview({...s.professionalData, 'exposure': 0.4});
      expect(events, isEmpty);
      expect(s.applyPanelSession(), isTrue);
      expect(events, hasLength(1));
    });

    test('bindDraft (with & without prefabId), sync restoreProjectJson, unpacked restoreProjectJson, failure & restoreProjectJsonUndoable follow R4 §7 #3-6', () async {
      final s = makeSession();
      addTearDown(s.dispose);

      final savedJson = s.toProjectJson();

      // 1. bindDraft without prefabId cancels old jobs & increments generation
      s.bindDraft(draftId: 'draft-1');
      final gen1 = s.projectGeneration;
      expect(gen1, greaterThan(0));

      s.backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-d1',
          fingerprint: 'fp-d1',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(s.backgroundScheduler.job('job-d1')!.status, BackgroundMediaJobStatus.running);

      // 2. bindDraft WITH prefabId cancels old jobs, increments generation, AND records duplicate-cancel marker BEFORE early return!
      s.bindDraft(draftId: 'draft-2', prefabId: 'tpl-cover', prefabLabel: '封面模板');
      expect(s.backgroundScheduler.job('job-d1')!.status, BackgroundMediaJobStatus.canceled);
      final gen2 = s.projectGeneration;
      expect(gen2, gen1 + 1);

      // Immediately enqueue a job for draft-2, then synchronously call restoreProjectJson (opening draft path)
      s.backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'job-d2-keep',
          fingerprint: 'fp-d2-keep',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(s.restoreProjectJson(savedJson), isTrue);
      // Must NOT cancel twice or increment generation again!
      expect(s.projectGeneration, gen2);
      expect(s.backgroundScheduler.job('job-d2-keep')!.status, BackgroundMediaJobStatus.running);

      // Flush microtask so the duplicate-cancel marker clears
      await Future<void>.delayed(Duration.zero);

      // 3. restoreProjectJson failure does NOT cancel or increment generation
      expect(s.restoreProjectJson({'clips': 'invalid'}), isFalse);
      expect(s.projectGeneration, gen2);
      expect(s.backgroundScheduler.job('job-d2-keep')!.status, BackgroundMediaJobStatus.running);

      // 4. restoreProjectJsonUndoable (autosave restore) does NOT cancel or increment generation
      expect(s.restoreProjectJsonUndoable(savedJson), isTrue);
      expect(s.projectGeneration, gen2);
      expect(s.backgroundScheduler.job('job-d2-keep')!.status, BackgroundMediaJobStatus.running);

      // 5. Unpacked restoreProjectJson WITHOUT bindDraft cancels old jobs & increments generation
      expect(s.restoreProjectJson(savedJson), isTrue);
      expect(s.projectGeneration, gen2 + 1);
      expect(s.backgroundScheduler.job('job-d2-keep')!.status, BackgroundMediaJobStatus.canceled);
    });

    test('D7 RenderQueueManager queued/running export blocks new background derived tasks; paused unblocks; resume blocks again', () {
      final s = makeSession();
      final c = ProfessionalWorkbenchController(s);
      addTearDown(s.dispose);

      final exportId = c.enqueue(exchange.ExportPreset.h264);
      expect(s.backgroundScheduler.isUserExportActive, isTrue);

      c.backgroundCoordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'probe-blocked',
          fingerprint: 'fp-probe-blocked',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(s.backgroundScheduler.job('probe-blocked')!.status, BackgroundMediaJobStatus.queued);
      expect(s.backgroundScheduler.job('probe-blocked')!.waitReason, 'EXPORT_ACTIVE_DEGRADED');

      // Pause export -> unblocks background derived task!
      c.pauseRenderJob(exportId);
      expect(s.backgroundScheduler.isUserExportActive, isFalse);
      expect(s.backgroundScheduler.job('probe-blocked')!.status, BackgroundMediaJobStatus.running);

      // Resume export -> returns to queued -> blocks new background derived tasks again!
      c.resumeRenderJob(exportId);
      expect(s.backgroundScheduler.isUserExportActive, isTrue);
      c.backgroundCoordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'prerender-blocked-2',
          fingerprint: 'fp-prerender-blocked-2',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      expect(s.backgroundScheduler.job('prerender-blocked-2')!.status, BackgroundMediaJobStatus.queued);
      expect(s.backgroundScheduler.job('prerender-blocked-2')!.waitReason, 'EXPORT_ACTIVE_DEGRADED');
    });

    test('Changing only keyframe interpolation (linear vs hold) changes fingerprint and invalidates dependent background result (R4 §3.4.2 #3)', () async {
      final s = makeSession();
      final c = ProfessionalWorkbenchController(s);
      addTearDown(s.dispose);

      // Start with a linear keyframe at t=0.5s, value=0.5 on opacity
      s.keyframes = const [
        AdmittedKeyframeMark(
          channel: AdmittedKeyframeChannel.opacity,
          timeSeconds: 0.5,
          value: 0.5,
          interpolation: AdmittedKeyframeInterpolation.linear,
        ),
      ];
      final linearVideoFp = s.videoPreRenderFingerprint();
      final linearAudioFp = s.audioAndExportFingerprint();
      final linearCapFp = s.captionOverlayFingerprint();
      final linearExportFp = c.fingerprintFor(exchange.ExportPreset.h264);

      // Complete a dependent smartPreRender job recorded with the linear fingerprint
      c.backgroundCoordinator.registerRunner(
        BackgroundTaskKind.smartPreRender,
        _ImmediateRunner(),
      );
      final t0 = DateTime.utc(2026, 12, 28, 12, 0);
      c.backgroundCoordinator.applySignals(
        SchedulerRuntimeSignals(
          isPlaying: false,
          lastActivityAt: t0.subtract(const Duration(minutes: 1)),
          now: t0,
          batteryLevelPercent: 100,
          isCharging: true,
          thermalState: SchedulerThermalState.nominal,
          availableDiskBudgetBytes: 8 * 1024 * 1024 * 1024,
        ),
      );
      c.backgroundCoordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'prerender-kf-linear',
          fingerprint: linearVideoFp,
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.smartPreRender,
          metadata: const {'prerenderScope': 'videoOnly'},
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      await c.backgroundCoordinator.waitForIdle();
      expect(
        s.backgroundScheduler.job('prerender-kf-linear')!.status,
        BackgroundMediaJobStatus.completed,
      );
      expect(c.invalidationBridge.hasCachedArtifact(linearVideoFp), isTrue);

      // Change ONLY interpolation from linear to hold (same channel, time, value)
      s.keyframes = const [
        AdmittedKeyframeMark(
          channel: AdmittedKeyframeChannel.opacity,
          timeSeconds: 0.5,
          value: 0.5,
          interpolation: AdmittedKeyframeInterpolation.hold,
        ),
      ];
      final holdVideoFp = s.videoPreRenderFingerprint();
      final holdAudioFp = s.audioAndExportFingerprint();
      final holdCapFp = s.captionOverlayFingerprint();
      final holdExportFp = c.fingerprintFor(exchange.ExportPreset.h264);

      expect(holdVideoFp, isNot(linearVideoFp));
      expect(holdAudioFp, isNot(linearAudioFp));
      expect(holdExportFp, isNot(linearExportFp));
      expect(holdCapFp, linearCapFp);
      expect(c.invalidationBridge.hasCachedArtifact(holdVideoFp), isFalse);

      // Trigger invalidation -> dependent smartPreRender job is invalidated and
      // re-enqueued with the new hold fingerprint rather than reusing linear.
      final inv = c.invalidationBridge.propagateChange(
        ProjectChangeInput(
          domain: ChangeDomain.videoEffect,
          reason: 'keyframe_interpolation_changed',
          newFingerprintForJob: (job) => s.backgroundContentFingerprintForKind(
            job.kind,
            prerenderScope: job.metadata['prerenderScope'],
          ),
        ),
      );
      await c.backgroundCoordinator.waitForIdle();

      expect(inv.reusedFromCacheJobIds, isEmpty);
      expect(inv.requeuedLightweightJobIds, isNotEmpty);
      expect(s.backgroundScheduler.job('prerender-kf-linear')!.stale, isTrue);
      final holdJobs = s.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.kind == BackgroundTaskKind.smartPreRender && j.fingerprint == holdVideoFp)
          .toList();
      expect(holdJobs, isNotEmpty);
      expect(holdJobs.last.status, BackgroundMediaJobStatus.completed);
    });
  });

  group('T23: Task Center Widget tests (desktop & mobile, indeterminate progress, export pause/resume, demo isolation)', () {
    testWidgets('default hides demo jobs; demo mode shows 示例 badge; export pause/resume forwards to D7; indeterminate progress & >=48dp touch targets', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final s = makeSession();
      final c = ProfessionalWorkbenchController(s);
      addTearDown(s.dispose);

      // Seed demo jobs AND a real indeterminate job AND a real export job
      s.seedDemoBackgroundSchedulerJobs();
      c.backgroundCoordinator.enqueue(
        BackgroundMediaJobRequest(
          jobId: 'real-probe',
          fingerprint: 'fp-real-probe',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.sourceProbe,
          progressIndeterminate: true,
          estimatedBytes: 1024,
          createdAt: t0,
        ),
      );
      final exportId = c.enqueue(exchange.ExportPreset.h264);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 760,
              child: BackgroundTaskCenterPanel(
                controller: c,
                onClose: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Indeterminate progress bar is rendered for real-probe
      expect(
        find.byWidgetPredicate((w) => w is LinearProgressIndicator && w.value == null),
        findsOneWidget,
      );
      expect(find.text('处理中'), findsOneWidget);

      // Default list excludes demo jobs
      expect(find.text('示例'), findsNothing);
      expect(find.textContaining('源媒体探测'), findsWidgets);

      // Export pause button forwards to D7 RenderQueueManager
      final pauseBtn = find.byKey(Key('task-center-pause-export-$exportId'));
      expect(pauseBtn, findsOneWidget);
      final pauseSize = tester.getSize(pauseBtn);
      expect(pauseSize.width, greaterThanOrEqualTo(48));
      expect(pauseSize.height, greaterThanOrEqualTo(48));
      await tester.tap(pauseBtn);
      await tester.pump();
      expect(c.queue.job(exportId)!.status, exchange.RenderJobStatus.paused);

      // Resume button appears & forwards to D7
      final resumeBtn = find.byKey(Key('task-center-resume-export-$exportId'));
      expect(resumeBtn, findsOneWidget);
      await tester.tap(resumeBtn);
      await tester.pump();
      expect(c.queue.job(exportId)!.status, exchange.RenderJobStatus.queued);

      // Toggle demo mode on -> demo jobs appear with explicit 「示例」 badge
      final demoToggle = find.byKey(BackgroundTaskCenterPanel.demoModeToggleKey);
      expect(demoToggle, findsOneWidget);
      await tester.tap(demoToggle);
      await tester.pump();
      expect(find.text('示例'), findsWidgets);
    });
  });

  group('R4 wiring: proxy, prerender, media bin, and caption delivery via unified scheduler', () {
    test('generateDemoHighResProxy routes through scheduler, blocks on queued/running user export, runs when export paused, and guards late write-back', () async {
      final s = makeSession();
      final c = s.professional;
      addTearDown(s.dispose);

      var transcodeCalls = 0;
      s.demoProxySourcePath = '/tmp/source_1080p.mp4';
      s.demoProxyOutputDir = '/tmp/proxies';
      s.demoProxySourceWidth = 1920;
      s.demoProxySourceHeight = 1080;
      s.proxyTranscoder = _FakeProxyTranscoder(
        onTranscode: (outPath) async {
          transcodeCalls += 1;
          return ProxyTranscodeResult(
            outputPath: outPath,
            cacheHit: false,
            cancelled: false,
            outputWidth: 1280,
            outputHeight: 720,
            sizeBytes: 4096,
          );
        },
      );

      // Enqueue a user export (queued -> blocks background derived tasks)
      final exportId = c.enqueue(exchange.ExportPreset.h264);
      expect(s.backgroundScheduler.isUserExportActive, isTrue);

      final proxyFuture = s.generateDemoHighResProxy();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Visible to scheduler and blocked while export is queued
      final proxyJobs = s.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.kind == BackgroundTaskKind.highResProxy)
          .toList();
      expect(proxyJobs, isNotEmpty);
      expect(proxyJobs.last.status, BackgroundMediaJobStatus.queued);
      expect(transcodeCalls, 0);

      // Pause user export -> paused export MUST NOT block proxy generation
      c.pauseRenderJob(exportId);
      expect(s.backgroundScheduler.isUserExportActive, isFalse);

      await proxyFuture.timeout(const Duration(seconds: 5));
      expect(transcodeCalls, 1);
      expect(s.highResProxyReady, isTrue);
      expect(
        s.backgroundScheduler.job(proxyJobs.last.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );

      // Late completion guard: project switch while transcoding prevents overwriting new project state
      final blocker = Completer<ProxyTranscodeResult>();
      s.highResProxyReady = false;
      s.highResProxyPath = null;
      s.proxyTranscoder = _FakeProxyTranscoder(
        onTranscode: (_) => blocker.future,
      );
      s.demoProxySourceWidth = 3840;
      s.demoProxySourceHeight = 2160;

      final lateFuture = s.generateDemoHighResProxy();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      s.bindDraft(draftId: 'draft-other');
      blocker.complete(
        const ProxyTranscodeResult(
          outputPath: '/tmp/stale_proxy.mp4',
          cacheHit: false,
          cancelled: false,
          outputWidth: 1280,
          outputHeight: 720,
          sizeBytes: 4096,
        ),
      );
      await lateFuture.timeout(const Duration(seconds: 5));
      expect(s.highResProxyReady, isFalse);
      expect(s.highResProxyPath, isNull);
    });

    test('runDirtyPreRenders routes through scheduler, blocks on queued/running user export, runs when export paused, and guards late write-back', () async {
      final s = makeSession();
      final c = s.professional;
      addTearDown(s.dispose);

      s.syncPreRenderSegmentsFromTimeline();
      expect(s.preRenderSegments, isNotEmpty);
      s.demoPreRenderSourcePath = '/tmp/source_1080p.mp4';
      s.demoPreRenderOutputDir = '/tmp/prerenders';

      var renderCalls = 0;
      s.preRenderExecutor = _FakePreRenderExecutor(
        onRender: (seg, outPath) async {
          renderCalls += 1;
          return PreRenderExecuteResult(
            segmentId: seg.id,
            outputPath: outPath,
            cacheHit: false,
            cancelled: false,
            sizeBytes: 2048,
          );
        },
      );

      final exportId = c.enqueue(exchange.ExportPreset.h264);
      expect(s.backgroundScheduler.isUserExportActive, isTrue);

      final preFuture = s.runDirtyPreRenders();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final preJobs = s.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.kind == BackgroundTaskKind.smartPreRender)
          .toList();
      expect(preJobs, isNotEmpty);
      expect(preJobs.last.status, BackgroundMediaJobStatus.queued);
      expect(renderCalls, 0);

      // Pause user export -> prerender runs and completes
      c.pauseRenderJob(exportId);
      await preFuture.timeout(const Duration(seconds: 5));
      expect(renderCalls, greaterThan(0));
      expect(s.preRenderValidCount, s.preRenderSegments.length);
      expect(
        s.backgroundScheduler.job(preJobs.last.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );

      // Late completion guard: project switch while rendering must not overwrite new project's preRenderSegments
      s.bindDraft(draftId: 'draft-a');
      s.selectClip(s.clips.first.id);
      s.trimSelected(leftDeltaUs: 100000);
      s.syncPreRenderSegmentsFromTimeline();
      expect(s.preRenderStaleCount, greaterThan(0));
      final segBlocker = Completer<PreRenderExecuteResult>();
      s.preRenderExecutor = _FakePreRenderExecutor(
        onRender: (_, _) => segBlocker.future,
      );
      final latePre = s.runDirtyPreRenders();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      s.bindDraft(draftId: 'draft-b');
      s.selectClip(s.clips.first.id);
      s.trimSelected(leftDeltaUs: 200000);
      s.syncPreRenderSegmentsFromTimeline();
      final validBeforeLate = s.preRenderValidCount;
      expect(s.preRenderStaleCount, greaterThan(0));
      segBlocker.complete(
        const PreRenderExecuteResult(
          segmentId: 'seg-0',
          outputPath: '/tmp/stale_seg.mp4',
          cacheHit: false,
          cancelled: false,
          sizeBytes: 2048,
        ),
      );
      await latePre.timeout(const Duration(seconds: 5));
      expect(s.preRenderValidCount, validBeforeLate);
      expect(s.preRenderSegments.any((seg) => seg.cacheUri == '/tmp/stale_seg.mp4'), isFalse);
    });

    test('exportSubtitleBundle registers user-initiated captionDelivery job, respects export blocking, and keeps captionBurnExecutionWired false', () async {
      final s = makeSession();
      final c = s.professional;
      addTearDown(s.dispose);

      expect(s.captionBurnExecutionWired, isFalse);

      // Queued user export blocks captionDelivery
      final exportId = c.enqueue(exchange.ExportPreset.h264);
      c.exportSubtitleBundle('srt');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final blockedJobs = s.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.kind == BackgroundTaskKind.captionDelivery)
          .toList();
      expect(blockedJobs, hasLength(1));
      expect(blockedJobs.single.userInitiated, isTrue);
      expect(blockedJobs.single.status, BackgroundMediaJobStatus.queued);
      expect(c.subtitleExport, isNull);

      // Paused user export does not block -> captionDelivery runs and completes
      c.pauseRenderJob(exportId);
      await c.backgroundCoordinator.waitForIdle().timeout(const Duration(seconds: 5));
      expect(
        s.backgroundScheduler.job(blockedJobs.single.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );
      expect(c.subtitleExport, isNotNull);
      expect(s.captionBurnExecutionWired, isFalse);
    });

    testWidgets('MediaBinPanel import (sourceProbe) and proxy (highResProxy) register with unified scheduler and respect export blocking', (tester) async {
      final s = makeSession();
      final c = s.professional;
      addTearDown(s.dispose);

      var probeCalls = 0;
      var proxyCalls = 0;
      final fakeEntry = MediaBinEntry(
        source: MediaCacheSource(
          assetId: 'asset-probe-1',
          sourceHash: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          uri: '/tmp/sample.mp4',
          durationUs: 5000000,
          sampleRate: 48000,
          channels: 2,
        ),
        name: 'sample.mp4',
        type: MediaBinType.video,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaBinPanel(
              session: s,
              probe: (path) async {
                probeCalls += 1;
                return fakeEntry;
              },
              generator: _FakeProxyGeneratorPort(
                onGenerate: (entry, mode) async {
                  proxyCalls += 1;
                  return ProxyArtifact(
                    sourceHash: entry.source.sourceHash,
                    mode: mode,
                    uri: '/tmp/sample_proxy.mkv',
                    hash: 'proxy-hash-1',
                    width: 640,
                    height: 360,
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Queue user export -> blocks sourceProbe
      final exportId = c.enqueue(exchange.ExportPreset.h264);
      await tester.tap(find.byKey(const Key('media-bin-import')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('media-path-field')),
        '/tmp/sample.mp4',
      );
      await tester.tap(find.byKey(const Key('media-path-confirm')));
      await tester.pump();

      final probeJobs = s.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.kind == BackgroundTaskKind.sourceProbe)
          .toList();
      expect(probeJobs, isNotEmpty);
      expect(probeJobs.last.status, BackgroundMediaJobStatus.queued);
      expect(probeCalls, 0);

      // Pause export -> sourceProbe completes and adds media entry
      c.pauseRenderJob(exportId);
      await tester.pumpAndSettle();
      expect(probeCalls, 1);
      expect(s.media.any((e) => e.id == 'asset-probe-1'), isTrue);
      expect(
        s.backgroundScheduler.job(probeJobs.last.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );

      // Resume export (back to queued) -> blocks proxy generation
      c.resumeRenderJob(exportId);
      await tester.pump();
      final proxyBtn = find.text('生成代理');
      expect(proxyBtn, findsOneWidget);
      await tester.tap(proxyBtn);
      await tester.pump();

      final binProxyJobs = s.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.kind == BackgroundTaskKind.highResProxy)
          .toList();
      expect(binProxyJobs, isNotEmpty);
      expect(binProxyJobs.last.status, BackgroundMediaJobStatus.queued);
      expect(proxyCalls, 0);

      // Pause export -> proxy completes
      c.pauseRenderJob(exportId);
      await tester.pumpAndSettle();
      expect(proxyCalls, 1);
      expect(
        s.backgroundScheduler.job(binProxyJobs.last.jobId)!.status,
        BackgroundMediaJobStatus.completed,
      );
    });

    test('generateDemoHighResProxy rejects late completion when proxy plan or media fingerprint changes within the same project (R4 §3.4.2 #6)', () async {
      final s = makeSession();
      addTearDown(s.dispose);

      // Case A: proxy plan dimensions (cacheKey) change within same project while transcode is in flight
      final blockerA = Completer<ProxyTranscodeResult>();
      s.demoProxySourcePath = '/tmp/source_4k.mp4';
      s.demoProxyOutputDir = '/tmp/proxies';
      s.demoProxySourceWidth = 3840;
      s.demoProxySourceHeight = 2160;
      s.highResProxyReady = false;
      s.highResProxyPath = null;
      s.proxyTranscoder = _FakeProxyTranscoder(
        onTranscode: (_) => blockerA.future,
      );

      final genBefore = s.projectGeneration;
      final draftBefore = s.boundDraftId;
      final runA = s.generateDemoHighResProxy();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(s.proxyBusy, isTrue);

      // Mutate source dimensions to a different aspect ratio (portrait 1080x1920 -> 720x1280)
      // so the current proxy plan cacheKey changes in the same project.
      s.demoProxySourceWidth = 1080;
      s.demoProxySourceHeight = 1920;
      s.proxyPrerenderNote = '已切换代理尺寸';
      expect(s.projectGeneration, genBefore);
      expect(s.boundDraftId, draftBefore);

      blockerA.complete(
        const ProxyTranscodeResult(
          outputPath: '/tmp/proxies/stale_4k_proxy.mp4',
          cacheHit: false,
          cancelled: false,
          outputWidth: 1280,
          outputHeight: 720,
          sizeBytes: 4096,
        ),
      );
      await runA.timeout(const Duration(seconds: 5));
      expect(s.highResProxyReady, isFalse);
      expect(s.highResProxyPath, isNull);
      expect(s.proxyPrerenderNote, '已切换代理尺寸');
      expect(s.proxyBusy, isFalse);

      // Case B: media source fingerprint changes within same project while transcode is in flight
      final blockerB = Completer<ProxyTranscodeResult>();
      s.proxyTranscoder = _FakeProxyTranscoder(
        onTranscode: (_) => blockerB.future,
      );
      final runB = s.generateDemoHighResProxy();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(s.proxyBusy, isTrue);

      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'asset-relinked-fp',
            sourceHash:
                'fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210',
            uri: '/tmp/relinked.mp4',
            durationUs: 4000000,
            sampleRate: 48000,
            channels: 2,
          ),
          name: 'relinked.mp4',
          type: MediaBinType.video,
        ),
      );
      s.proxyPrerenderNote = '素材已变更';

      blockerB.complete(
        const ProxyTranscodeResult(
          outputPath: '/tmp/proxies/stale_fp_proxy.mp4',
          cacheHit: false,
          cancelled: false,
          outputWidth: 1280,
          outputHeight: 720,
          sizeBytes: 4096,
        ),
      );
      await runB.timeout(const Duration(seconds: 5));
      expect(s.highResProxyReady, isFalse);
      expect(s.highResProxyPath, isNull);
      expect(s.proxyPrerenderNote, '素材已变更');
      expect(s.proxyBusy, isFalse);
    });

    test('late completion from old project does not clear new project proxyBusy or prerenderBusy flags', () async {
      final s = makeSession();
      addTearDown(s.dispose);

      // --- proxyBusy guard across project switch ---
      s.bindDraft(draftId: 'draft-proxy-a');
      s.demoProxySourcePath = '/tmp/source_a.mp4';
      s.demoProxyOutputDir = '/tmp/proxies';
      s.demoProxySourceWidth = 1920;
      s.demoProxySourceHeight = 1080;

      final proxyBlockerA = Completer<ProxyTranscodeResult>();
      s.proxyTranscoder = _FakeProxyTranscoder(
        onTranscode: (_) => proxyBlockerA.future,
      );
      final proxyRunA = s.generateDemoHighResProxy();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(s.proxyBusy, isTrue);

      // Switch to draft-proxy-b and start a new proxy run
      s.bindDraft(draftId: 'draft-proxy-b');
      expect(s.proxyBusy, isFalse);
      final proxyBlockerB = Completer<ProxyTranscodeResult>();
      s.proxyTranscoder = _FakeProxyTranscoder(
        onTranscode: (_) => proxyBlockerB.future,
      );
      final proxyRunB = s.generateDemoHighResProxy();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(s.proxyBusy, isTrue);

      // Old project A finishes late -> MUST NOT clear draft-proxy-b's proxyBusy
      proxyBlockerA.complete(
        const ProxyTranscodeResult(
          outputPath: '/tmp/proxies/stale_a.mp4',
          cacheHit: false,
          cancelled: false,
          outputWidth: 1280,
          outputHeight: 720,
          sizeBytes: 4096,
        ),
      );
      await proxyRunA.timeout(const Duration(seconds: 5));
      expect(s.proxyBusy, isTrue);
      expect(s.highResProxyPath, isNot('/tmp/proxies/stale_a.mp4'));

      // Now draft-proxy-b finishes -> clears proxyBusy and writes result
      proxyBlockerB.complete(
        const ProxyTranscodeResult(
          outputPath: '/tmp/proxies/fresh_b.mp4',
          cacheHit: false,
          cancelled: false,
          outputWidth: 1280,
          outputHeight: 720,
          sizeBytes: 4096,
        ),
      );
      await proxyRunB.timeout(const Duration(seconds: 5));
      expect(s.proxyBusy, isFalse);
      expect(s.highResProxyReady, isTrue);
      expect(s.highResProxyPath, '/tmp/proxies/fresh_b.mp4');

      // --- prerenderBusy guard across project switch ---
      s.bindDraft(draftId: 'draft-pre-a');
      s.demoPreRenderSourcePath = '/tmp/source_pre.mp4';
      s.demoPreRenderOutputDir = '/tmp/prerenders';
      s.selectClip(s.clips.first.id);
      s.trimSelected(leftDeltaUs: 100000);
      s.syncPreRenderSegmentsFromTimeline();
      expect(s.preRenderStaleCount, greaterThan(0));

      final preBlockerA = Completer<PreRenderExecuteResult>();
      s.preRenderExecutor = _FakePreRenderExecutor(
        onRender: (_, _) => preBlockerA.future,
      );
      final preRunA = s.runDirtyPreRenders();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(s.prerenderBusy, isTrue);

      // Switch to draft-pre-b and start a new prerender run
      s.bindDraft(draftId: 'draft-pre-b');
      expect(s.prerenderBusy, isFalse);
      s.selectClip(s.clips.first.id);
      s.trimSelected(leftDeltaUs: 150000);
      s.syncPreRenderSegmentsFromTimeline();
      expect(s.preRenderStaleCount, greaterThan(0));

      final preBlockerB = Completer<PreRenderExecuteResult>();
      var preBCalls = 0;
      s.preRenderExecutor = _FakePreRenderExecutor(
        onRender: (seg, outPath) {
          preBCalls += 1;
          if (preBCalls == 1) {
            return preBlockerB.future;
          }
          return Future.value(
            PreRenderExecuteResult(
              segmentId: seg.id,
              outputPath: outPath,
              cacheHit: false,
              cancelled: false,
              sizeBytes: 2048,
            ),
          );
        },
      );
      final preRunB = s.runDirtyPreRenders();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(s.prerenderBusy, isTrue);

      // Old project A finishes late -> MUST NOT clear draft-pre-b's prerenderBusy
      preBlockerA.complete(
        const PreRenderExecuteResult(
          segmentId: 'seg-old-a',
          outputPath: '/tmp/prerenders/stale_pre_a.mp4',
          cacheHit: false,
          cancelled: false,
          sizeBytes: 2048,
        ),
      );
      await preRunA.timeout(const Duration(seconds: 5));
      expect(s.prerenderBusy, isTrue);

      // Now draft-pre-b finishes -> clears prerenderBusy
      preBlockerB.complete(
        const PreRenderExecuteResult(
          segmentId: 'seg-fresh-b',
          outputPath: '/tmp/prerenders/fresh_pre_b.mp4',
          cacheHit: false,
          cancelled: false,
          sizeBytes: 2048,
        ),
      );
      await preRunB.timeout(const Duration(seconds: 5));
      expect(s.prerenderBusy, isFalse);
    });
  });
}

final class _ImmediateRunner implements BackgroundTaskRunner {
  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    context.reportProgress(1.0, stage: 'done');
    return BackgroundTaskRunResult(outputFingerprint: context.job.fingerprint);
  }
}

final class _FakeProxyTranscoder implements ProxyTranscoderPort {
  _FakeProxyTranscoder({required this.onTranscode});
  final Future<ProxyTranscodeResult> Function(String outputPath) onTranscode;

  @override
  Future<ProxyTranscodeResult> transcode({
    required String sourcePath,
    required String outputPath,
    required HighResProxyPlan plan,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) => onTranscode(outputPath);
}

final class _FakePreRenderExecutor implements PreRenderExecutorPort {
  _FakePreRenderExecutor({required this.onRender});
  final Future<PreRenderExecuteResult> Function(
    TimelinePreRenderSegment segment,
    String outputPath,
  ) onRender;

  @override
  Future<PreRenderExecuteResult> renderSegment({
    required String sourcePath,
    required TimelinePreRenderSegment segment,
    required String outputPath,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) => onRender(segment, outputPath);
}

final class _FakeProxyGeneratorPort implements ProxyGeneratorPort {
  _FakeProxyGeneratorPort({required this.onGenerate});
  final Future<ProxyArtifact> Function(MediaBinEntry entry, ProxyMode mode)
      onGenerate;

  @override
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode) =>
      onGenerate(entry, mode);
}
