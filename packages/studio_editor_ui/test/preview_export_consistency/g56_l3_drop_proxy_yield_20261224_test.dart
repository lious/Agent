import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/playback_perf_hud_strip.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import '../support/fake_program_yuv420.dart';

/// Deterministic RGBA program frame encoding delivery frame [k].
ProgramFramePixels _frameFor(ProgramCompositorInput input) {
  const width = 64;
  const height = 36;
  final k = input.deliveryFrameIndex;
  final rgba = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    rgba[i * 4] = (k * 7) & 0xFF;
    rgba[i * 4 + 1] = (k * 13 + i) & 0xFF;
    rgba[i * 4 + 2] = (255 - k * 3) & 0xFF;
    rgba[i * 4 + 3] = 255;
  }
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: k,
      effectEvaluationId: 'g56-frame-$k',
    ),
    width: width,
    height: height,
    rgba: rgba,
  );
}

/// Frame source whose compose can be held open (injected slow composite).
final class _GatedSource {
  final List<int> startedFrames = <int>[];
  final List<Completer<void>> _gates = <Completer<void>>[];
  bool gated = false;
  int inFlight = 0;
  int maxConcurrent = 0;

  Future<ProgramFramePixels> call(ProgramCompositorInput input) async {
    inFlight++;
    if (inFlight > maxConcurrent) maxConcurrent = inFlight;
    startedFrames.add(input.deliveryFrameIndex);
    try {
      if (gated) {
        final g = Completer<void>();
        _gates.add(g);
        await g.future;
      }
      return _frameFor(input);
    } finally {
      inFlight--;
    }
  }

  void releaseAll() {
    for (final g in _gates) {
      if (!g.isCompleted) g.complete();
    }
  }
}

final class _AudioEvaluator implements ProductShellProgramAudioEvaluator {
  @override
  bool get pulsePlaybackAvailable => true;

  PlaybackAudioStatus status = PlaybackAudioStatus.unavailable;
  final List<String> events = <String>[];

  void setPresented(int sample) {
    status = PlaybackAudioStatus(
      available: true,
      playing: true,
      presentedSample: sample,
      sampleRate: 48000,
      clockSource: PlaybackAudioStatus.expectedPulseClockSource,
    );
  }

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    events.add('prepare');
    return ProductShellProgramAudioEvaluation(
      path: '$directory/g56_program.f32',
      sampleCount: 48000 * 20,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.25,
    );
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {
    events.add('play:$startSample');
    setPresented(startSample);
  }

  @override
  void seekProgramAudio({required int sample}) => events.add('seek:$sample');

  @override
  void pauseProgramAudio() => events.add('pause');

  @override
  void stopProgramAudio() {
    events.add('stop');
    status = PlaybackAudioStatus.unavailable;
  }

  @override
  PlaybackAudioStatus readStatus() => status;
}

NormalizedTimelineSnapshot _snapshotFor(
  DesktopWorkbenchSession session,
  ProgramCompositorMonitorState monitor,
) {
  final plan = monitor.debugLastProgramAudioPlan!;
  return NormalizedTimelineSnapshot(
    captionEntries: const [],
    captionFonts: const [],
    clipGainsByClipId: const {},
    mediaVersionsByClipId: const {},
    includeEmbeddedAudioInProgramAudio:
        plan.includeEmbeddedAudioInProgramAudio,
  );
}

Future<void> _pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession session,
  S1ProgramCompositor compositor,
  _AudioEvaluator evaluator,
) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      interactionOverride: DesktopInteractionPlatform.linux,
      session: session,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      renderExecutor: const UnavailableRenderExecutor(
        reason: 'G56 L3 test; executor unused',
      ),
      programCompositor: compositor,
      programAudioEvaluator: evaluator,
      programAudioScratchDirectory: '/tmp/studio-g56-l3-test',
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _settleCompose(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump();
}

void main() {
  group('PEC Slice L3 (G56): drop frames to keep audio, real samples, proxy, prerender, yield', () {
    testWidgets(
      'slow composite while playing: clock keeps advancing (audio never waits), '
      'displayed frames skip intermediate delivery frames and each equals its program frame',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g56-clip',
          assetId: 'asset-g56',
          trackId: 'V1',
          durationUs: 4000000,
        );
        final source = _GatedSource();
        final evaluator = _AudioEvaluator();
        final compositor = S1ProgramCompositor(
          canvasWidth: 64,
          canvasHeight: 36,
          nativeFrameSource: source.call,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
        );
        await _pumpShell(tester, session, compositor, evaluator);
        final monitor = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        session.isPlaying = true;
        session.notifyListeners();
        await tester.pumpAndSettle();

        // Frame 0 displayed.
        evaluator.setPresented(0);
        monitor.pollPlaybackClock();
        await _settleCompose(tester);
        expect(monitor.debugLastDeliveredFrameIndex, 0);

        // Hold the next composite open (slow composite).
        source.gated = true;
        source.startedFrames.clear();
        evaluator.setPresented(1601); // 33354us -> frame 1 (floor grid at 30fps)
        monitor.pollPlaybackClock();
        await tester.pump();
        expect(source.startedFrames, [1]);

        // While that composite is still in flight the audio clock keeps moving.
        evaluator.setPresented(8001); // 166687us -> frame 5
        monitor.pollPlaybackClock();
        expect(session.playheadUs, greaterThanOrEqualTo(166000),
            reason: 'playhead/clock must not wait for the slow composite');
        evaluator.setPresented(14400); // 300000us -> frame 9
        monitor.pollPlaybackClock();
        expect(session.playheadUs, greaterThanOrEqualTo(300000));
        expect(source.maxConcurrent, 1);

        source.gated = false;
        source.releaseAll();
        await _settleCompose(tester);
        await _settleCompose(tester);

        // Intermediate frames 2..8 were skipped; display settled on frame 9.
        expect(source.startedFrames.contains(9), isTrue);
        for (final k in [2, 3, 4, 5, 6, 7, 8]) {
          expect(source.startedFrames.contains(k), isFalse,
              reason: 'intermediate delivery frame $k must be skipped');
        }
        expect(monitor.debugLastDeliveredFrameIndex, 9);
        final exportFrame9 = await source.call(
          ProgramCompositorInput(
            snapshot: _snapshotFor(session, monitor),
            deliveryFrameIndex: 9,
            limiterChoice: monitor.debugLastProgramAudioPlan!.limiterChoice,
          ),
        );
        // Compare the full post-compose program frame: display may be a
        // post-composite proportional downscale (quality/proxy), which the
        // plan allows; the composed frame itself must equal export frame 9.
        final fullShown = monitor.debugLastFullProgramPixels!;
        expect(fullShown.frame.effectEvaluationId, 'g56-frame-9');
        expect(fullShown.width, exportFrame9.width);
        expect(fullShown.height, exportFrame9.height);
        // Same display conversion the monitor applies to the program frame.
        final exportDisplay9 = compositor.yuv420ToDisplayRgba!(
          compositor.rgbaToYuv420!(exportFrame9),
          maxLongEdge: 0,
        );
        expect(fullShown.rgba, orderedEquals(exportDisplay9.rgba));
        expect(monitor.debugLastDisplayPixels!.frame.effectEvaluationId,
            'g56-frame-9');
        expect(monitor.debugDroppedDeliveryFrameCount, greaterThan(0));

        session.isPlaying = false;
        session.notifyListeners();
        await tester.pumpAndSettle();
      },
    );

    test('HUD budget uses real composite-duration samples, not fixed synthetic samples', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      expect(session.playbackCompositeSampleCount, 0);
      session.refreshPlaybackBudget();
      expect(session.playbackCompositeSampleCount, 0);
      expect(session.playbackBudgetNote, contains('暂无真实合成样本'));

      // Shuttle rate alone must not fabricate over-budget samples.
      session.setShuttleRateHud(2);
      expect(session.playbackDroppedStreak, 0);
      session.setShuttleRateHud(1);

      for (var i = 0; i < 3; i++) {
        session.recordCompositeDurationSample(
          frameIndex: i,
          durationUs: 6000,
          droppedDeliveryFrames: 0,
        );
      }
      expect(session.playbackCompositeSampleCount, 3);
      expect(session.playbackDroppedStreak, 0);
      expect(session.playbackBudgetNote, isNot(contains('暂无真实合成样本')));

      for (var i = 3; i < 9; i++) {
        session.recordCompositeDurationSample(
          frameIndex: i,
          durationUs: 90000,
          droppedDeliveryFrames: 2,
        );
      }
      expect(session.playbackCompositeSampleCount, 9);
      expect(session.playbackDroppedStreak, greaterThan(0));
      expect(session.playbackDroppedDeliveryFramesTotal, 12);
      expect(session.playbackLastCompositeMs, closeTo(90.0, 0.001));
    });

    testWidgets('monitor records real composite durations into the session budget',
        (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.insertClip(
        label: 'g56-real',
        assetId: 'asset-g56-real',
        trackId: 'V1',
        durationUs: 2000000,
      );
      final source = _GatedSource();
      final evaluator = _AudioEvaluator();
      final compositor = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: source.call,
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
      );
      await _pumpShell(tester, session, compositor, evaluator);
      expect(session.playbackCompositeSampleCount, greaterThan(0));
      final before = session.playbackCompositeSampleCount;
      session.scrubTo(500000);
      await _settleCompose(tester);
      expect(session.playbackCompositeSampleCount, greaterThan(before));
    });

    testWidgets('HUD shows real dropped/quality data, proxy fallback label, inline (no dialog)',
        (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlaybackPerfHudStrip(session: session)),
        ),
      );
      expect(find.textContaining('暂无真实合成样本'), findsWidgets);
      session.recordCompositeDurationSample(
        frameIndex: 0,
        durationUs: 120000,
        droppedDeliveryFrames: 3,
      );
      await tester.pump();
      final budget = tester.widget<Text>(
        find.byKey(const Key('playback-perf-hud-budget')),
      );
      expect(budget.data, contains('3'));

      // Proxy requested but not ready -> honest master fallback label.
      session.setPreferProxyForEdit(true);
      session.highResProxyReady = false;
      await tester.pump();
      final src = tester.widget<Text>(
        find.byKey(const Key('playback-perf-hud-source')),
      );
      expect(src.data, contains('母版'));
      expect(src.data, contains('代理未就绪'));
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    });

    test('proxy decision: ready proxy only downscales post-composite; export always master', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.setPreferProxyForEdit(true);
      session.highResProxyReady = false;
      expect(session.monitorDisplayMaxLongEdge(fullLongEdge: 1920), 0,
          reason: 'proxy not ready -> master, full resolution');
      expect(session.playbackSourceHudLabel, contains('代理未就绪'));

      session.highResProxyReady = true;
      session.highResProxyPath = '/tmp/proxy.mp4';
      final edge = session.monitorDisplayMaxLongEdge(fullLongEdge: 1920);
      expect(edge, greaterThan(0));
      expect(edge, lessThan(1920));
      expect(session.playbackSourceHudLabel, contains('代理'));
      expect(session.exportMasterPath(masterUri: 'master://x'), 'master://x');

      session.setPreferProxyForEdit(false);
      expect(session.exportMasterPath(masterUri: 'master://x'), 'master://x');
    });

    testWidgets('proxy-ready playback displays post-composite downscale with same effect evaluation',
        (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.insertClip(
        label: 'g56-proxy',
        assetId: 'asset-g56-proxy',
        trackId: 'V1',
        durationUs: 2000000,
      );
      final source = _GatedSource();
      final evaluator = _AudioEvaluator();
      final compositor = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: source.call,
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
      );
      await _pumpShell(tester, session, compositor, evaluator);
      final monitor = tester.state<ProgramCompositorMonitorState>(
        find.byType(ProgramCompositorMonitor),
      );
      final fullPixels = Uint8List.fromList(monitor.debugLastDisplayPixels!.rgba);
      final fullId = monitor.debugLastDisplayPixels!.frame.effectEvaluationId;

      session.setPreferProxyForEdit(true);
      session.highResProxyReady = true;
      session.highResProxyPath = '/tmp/proxy.mp4';
      session.notifyListeners();
      session.scrubTo(0);
      await _settleCompose(tester);
      final shown = monitor.debugLastDisplayPixels!;
      expect(shown.width, lessThan(64));
      expect(shown.height * 64, shown.width * 36);
      expect(shown.frame.effectEvaluationId, fullId);
      expect(monitor.debugLastFullProgramPixels!.rgba, orderedEquals(fullPixels));
      expect(source.startedFrames.toSet().length, 1,
          reason: 'proxy never changes which delivery frames are composed');
    });

    test('pre-rendered frames displayable only when content fingerprint matches', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.insertClip(
        label: 'g56-pre',
        assetId: 'asset-g56-pre',
        trackId: 'V1',
        durationUs: 2000000,
      );
      session.syncPreRenderSegmentsFromTimeline(notify: false);
      expect(session.preRenderSegments, isNotEmpty);
      final seg = session.preRenderSegments.first;
      expect(
        session.canDisplayPreRenderedFrame(
          segmentId: seg.id,
          renderedContentFingerprint: seg.contentFingerprint,
        ),
        isFalse,
        reason: 'stale (not rendered) segment cannot be displayed',
      );
      session.preRenderSegments = [
        seg.copyWith(status: TimelinePreRenderStatus.valid),
      ];
      expect(
        session.canDisplayPreRenderedFrame(
          segmentId: seg.id,
          renderedContentFingerprint: seg.contentFingerprint,
        ),
        isTrue,
      );
      expect(
        session.canDisplayPreRenderedFrame(
          segmentId: seg.id,
          renderedContentFingerprint: 'f' * 64,
        ),
        isFalse,
      );
      // Timeline content changes -> fingerprint changes -> cached frame rejected.
      session.setPreviewStrength(0.5);
      session.syncPreRenderSegmentsFromTimeline(notify: false);
      expect(
        session.canDisplayPreRenderedFrame(
          segmentId: seg.id,
          renderedContentFingerprint: seg.contentFingerprint,
        ),
        isFalse,
      );
    });

    test('background scheduler playback signal follows real session.isPlaying', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.seedDemoBackgroundSchedulerJobs();
      session.refreshBackgroundSchedulerStatus(notify: false);
      expect(session.backgroundSchedulerPlaybackSignal, isFalse);

      // Stale simulated flag must not override the real transport state.
      session.backgroundSchedulerSimPlaying = true;
      session.refreshBackgroundSchedulerStatus(notify: false);
      expect(session.backgroundSchedulerPlaybackSignal, isFalse);
      expect(session.backgroundScheduler.lastThrottleDecision!.isPaused, isFalse);

      session.handleShortcut(DesktopShortcutId.playPause);
      expect(session.isPlaying, isTrue);
      session.refreshBackgroundSchedulerStatus(notify: false);
      expect(session.backgroundSchedulerPlaybackSignal, isTrue);
      final d = session.backgroundScheduler.lastThrottleDecision!;
      expect(d.isPaused, isTrue);
      expect(d.allowedConcurrency, 0);

      session.handleShortcut(DesktopShortcutId.playPause);
      expect(session.isPlaying, isFalse);
      session.refreshBackgroundSchedulerStatus(notify: false);
      expect(session.backgroundSchedulerPlaybackSignal, isFalse);
    });

    test('J-K-L: picture advances at the shuttle rate; HUD does not claim variable-speed audio', () {
      var mono = 0;
      final session = DesktopWorkbenchSession(
        playbackMonotonicClockUs: () => mono,
      );
      addTearDown(session.dispose);
      session.insertClip(
        label: 'g56-jkl',
        assetId: 'asset-g56-jkl',
        trackId: 'V1',
        durationUs: 10000000,
      );
      session.handleShortcut(DesktopShortcutId.shuttleForward);
      session.handleShortcut(DesktopShortcutId.shuttleForward);
      expect(session.shuttleRate, 2);
      session.tickPlaybackClock(allowMonotonicFallback: true);
      mono += 500000;
      session.tickPlaybackClock(allowMonotonicFallback: true);
      expect(session.playheadUs, closeTo(1000000, 2000));
      expect(session.shuttleRateHudLabel, isNot(contains('声音')));
      expect(session.shuttlePictureOnlyHudNote, contains('仅画面'));
    });
  });
}
