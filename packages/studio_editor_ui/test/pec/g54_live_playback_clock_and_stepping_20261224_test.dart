import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_playback_clock.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_interchange/studio_interchange.dart';
import '../support/fake_program_yuv420.dart';

final class _AudioClockEvaluator implements ProductShellProgramAudioEvaluator {
  PlaybackAudioStatus status = PlaybackAudioStatus.unavailable;
  int playCount = 0;
  int seekCount = 0;
  int stopCount = 0;

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    return ProductShellProgramAudioEvaluation(
      path: '$directory/mix.f32',
      sampleCount: 48000 * 4,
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
    playCount++;
  }

  @override
  void seekProgramAudio({required int sample}) {
    seekCount++;
  }

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {
    stopCount++;
  }

  @override
  PlaybackAudioStatus readStatus() => status;
}

ProgramFramePixels _deterministicFrame(int deliveryFrameIndex) {
  const width = 32;
  const height = 18;
  final rgba = Uint8List(width * height * 4);
  for (var p = 0; p < width * height; p++) {
    final base = p * 4;
    rgba[base] = (deliveryFrameIndex * 17 + p) & 0xFF;
    rgba[base + 1] = (deliveryFrameIndex * 31 + (p ~/ width) * 7) & 0xFF;
    rgba[base + 2] = (deliveryFrameIndex * 13 + 64) & 0xFF;
    rgba[base + 3] = 255;
  }
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: deliveryFrameIndex,
      effectEvaluationId: 'g54-frame-$deliveryFrameIndex',
    ),
    width: width,
    height: height,
    rgba: rgba,
  );
}

void main() {
  group('PEC Slice L1 (G54): WorkbenchPlaybackClock & sequence fps stepping', () {
    test('audio-clock presentedSample advances playheadUs monotonically without interpolation', () {
      var fakeMonoUs = 0;
      final clock = WorkbenchPlaybackClock(monotonicNowUs: () => fakeMonoUs);

      // Start with confirmed Pulse non-interpolated clock at sample 48000 (1.0s).
      clock.start(
        startPlayheadUs: 1000000,
        durationUs: 5000000,
        fpsNum: 30,
        fpsDen: 1,
        initialAudioStatus: const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 48000,
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        ),
      );
      expect(clock.source, PlaybackClockSource.audioPresentedSample);
      expect(clock.statusLabel, isNull);

      // Advance monotonic clock without changing presentedSample:
      // audio clock must NOT interpolate in Dart!
      fakeMonoUs += 500000;
      final t0 = clock.sample(
        audioStatus: const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 48000,
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        ),
      );
      expect(t0.playheadUs, 1000000);
      expect(t0.deliveryFrameIndex, 30);
      expect(t0.source, PlaybackClockSource.audioPresentedSample);
      expect(t0.statusLabel, isNull);

      // Advance presentedSample by 24000 samples (0.5s at 48kHz) → 1.5s, frame 45.
      final t1 = clock.sample(
        audioStatus: const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 72000,
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        ),
      );
      expect(t1.playheadUs, 1500000);
      expect(t1.deliveryFrameIndex, 45);
      expect(t1.reachedEnd, isFalse);

      // Stale/backward presentedSample must stay monotonic (never jump backward).
      final t2 = clock.sample(
        audioStatus: const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 60000,
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        ),
      );
      expect(t2.playheadUs, 1500000);
      expect(t2.deliveryFrameIndex, 45);

      // Unconfirmed clockSource falls back to monotonicFallback with honest label.
      final t3 = clock.sample(
        audioStatus: const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 96000,
          sampleRate: 48000,
          clockSource: 'unverified-interpolated',
        ),
      );
      expect(t3.source, PlaybackClockSource.monotonicFallback);
      expect(t3.statusLabel, kNoProgramAudioClockLabel);
    });

    test('monotonicFallback advances via injected clock, exposes 无节目声音时钟, and auto-stops at durationUs', () {
      var fakeMonoUs = 100000;
      final session = DesktopWorkbenchSession(
        playbackMonotonicClockUs: () => fakeMonoUs,
      );
      addTearDown(session.dispose);
      expect(session.canUndo, isFalse);

      session.handleShortcut(DesktopShortcutId.playPause);
      expect(session.isPlaying, isTrue);

      // First tick anchors at 0us in monotonicFallback.
      final tick0 = session.tickPlaybackClock(durationUs: 2000000);
      expect(tick0, isNotNull);
      expect(tick0!.playheadUs, 0);
      expect(tick0.deliveryFrameIndex, 0);
      expect(session.playbackClockSource, PlaybackClockSource.monotonicFallback);
      expect(session.playbackClockStatusLabel, '无节目声音时钟');

      // Advance fake clock by 1.0s → 30fps delivery frame 30.
      fakeMonoUs += 1000000;
      final tick1 = session.tickPlaybackClock(durationUs: 2000000);
      expect(tick1!.playheadUs, 1000000);
      expect(tick1.deliveryFrameIndex, 30);
      expect(tick1.reachedEnd, isFalse);
      expect(session.isPlaying, isTrue);
      // Playback advancement must NOT pollute undo history.
      expect(session.canUndo, isFalse);

      // Advance past 2.0s end-of-timeline → auto-stop at durationUs & last frame 59.
      fakeMonoUs += 1500000;
      final tickEnd = session.tickPlaybackClock(durationUs: 2000000);
      expect(tickEnd!.reachedEnd, isTrue);
      expect(tickEnd.playheadUs, 2000000);
      expect(tickEnd.deliveryFrameIndex, 59);
      expect(session.playheadUs, 2000000);
      expect(session.isPlaying, isFalse);
      expect(session.shuttleRate, 0);
      expect(session.canUndo, isFalse);
    });

    test('sequence fps stepping covers 24, 25, 30, 60, and 30000/1001 (29.97) on exact floor grid', () {
      const rates = <(int, int, String)>[
        (24, 1, '24fps'),
        (25, 1, '25fps'),
        (30, 1, '30fps'),
        (60, 1, '60fps'),
        (30000, 1001, '29.97fps'),
        (24000, 1001, '23.976fps'),
      ];

      for (final (num, den, label) in rates) {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.sequenceFrameRate = FrameRate(
          numerator: num,
          denominator: den,
        );
        session.playheadUs = 0;

        // Step forward 5 frames and verify every single frame lands on exact grid k.
        for (var k = 1; k <= 5; k++) {
          session.handleShortcut(DesktopShortcutId.frameForward);
          final idx = deliveryFrameIndexFromPlayheadUs(
            playheadUs: session.playheadUs,
            fpsNumerator: num,
            fpsDenominator: den,
          );
          expect(idx, k, reason: '$label forward step $k');
          expect(
            session.playheadUs,
            sequenceFrameTimeUs(frameIndex: k, fpsNum: num, fpsDen: den),
            reason: '$label exact grid boundary $k',
          );
        }

        // Verify non-30fps rates do NOT use hardcoded 33333us.
        if (num != 30 || den != 1) {
          session.playheadUs = 0;
          session.stepForwardFrame();
          expect(session.playheadUs, isNot(33333), reason: '$label != 33333us');
        }

        // Step backward from frame 5 down to 0.
        session.playheadUs = sequenceFrameTimeUs(
          frameIndex: 5,
          fpsNum: num,
          fpsDen: den,
        );
        for (var k = 4; k >= 0; k--) {
          session.handleShortcut(DesktopShortcutId.frameBack);
          final idx = deliveryFrameIndexFromPlayheadUs(
            playheadUs: session.playheadUs,
            fpsNumerator: num,
            fpsDenominator: den,
          );
          expect(idx, k, reason: '$label backward step $k');
        }
        expect(session.playheadUs, 0, reason: '$label clamped at 0');
      }
    });

    testWidgets(
      'live playback displayed frames are byte-identical to export frames at same delivery frame index k',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1100);
        tester.view.devicePixelRatio = 1;
        await tester.binding.setSurfaceSize(const Size(1600, 1100));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var fakeMonoUs = 0;
        final session = DesktopWorkbenchSession(
          playbackMonotonicClockUs: () => fakeMonoUs,
        );
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g54-clip',
          assetId: 'asset-g54',
          trackId: 'V1',
          durationUs: 2000000, // 2s = 60 frames at 30fps
        );

        final evaluator = _AudioClockEvaluator();
        final compositor = S1ProgramCompositor(
          canvasWidth: 32,
          canvasHeight: 18,
          nativeFrameSource: (input) =>
              _deterministicFrame(input.deliveryFrameIndex),
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            kindOverride: StudioPlatformUxKind.linuxDesktop,
            interactionOverride: DesktopInteractionPlatform.linux,
            session: session,
            initialWidth: 1600,
            initialRoute: StudioDesktopRoute.workbench,
            renderExecutor: const UnavailableRenderExecutor(
              reason: 'G54 L1 live-vs-export parity test',
            ),
            programCompositor: compositor,
            programAudioEvaluator: evaluator,
            programAudioScratchDirectory: '/tmp/studio-g54-l1-test',
          ),
        );
        await tester.pumpAndSettle();
        final monitorState = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        // Start playback with audio evaluator bound: audio clock is expected,
        // so fallback badge is NOT shown while awaiting confirmed presentedSample.
        session.isPlaying = true;
        session.notifyListeners();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('program-compositor-clock-source-badge')), findsNothing);

        // Now drive via confirmed Pulse presentedSample at k = 0, 15, 30, 45.
        final plan = monitorState.debugLastProgramAudioPlan!;
        final snapshot = NormalizedTimelineSnapshot(
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          mediaVersionsByClipId: const {},
          includeEmbeddedAudioInProgramAudio:
              plan.includeEmbeddedAudioInProgramAudio,
          fixedProjectJson: Map<String, dynamic>.from(
            session.professional.nleDocument.toJson(),
          ),
        );

        for (final targetSample in <int>[0, 24000, 48000, 72000]) {
          evaluator.status = PlaybackAudioStatus(
            available: true,
            playing: true,
            presentedSample: targetSample,
            sampleRate: 48000,
            clockSource: PlaybackAudioStatus.expectedPulseClockSource,
          );
          final tick = monitorState.pollPlaybackClock();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 20));

          final k = tick!.deliveryFrameIndex!;
          expect(k, (targetSample * 30) ~/ 48000);
          expect(monitorState.debugLastDeliveredFrameIndex, k);

          // Compare displayed pixels byte-for-byte with export path at exact same k.
          final exportYuv = await compositor.composeProgramYuv420(
            ProgramCompositorInput(
              snapshot: snapshot,
              deliveryFrameIndex: k,
              limiterChoice: plan.limiterChoice,
            ),
          );
          final exportDisplay = compositor.yuv420ToDisplayRgba!(
            exportYuv,
            maxLongEdge: 0,
          );
          expect(
            monitorState.debugLastDisplayPixels!.rgba,
            orderedEquals(exportDisplay.rgba),
            reason: 'Live playback frame $k must match export frame $k byte-for-byte',
          );
        }

        // Clock-driven playhead advances must NOT spuriously seek program audio.
        expect(evaluator.seekCount, 0);
        // Confirmed audio clock hides the fallback label.
        expect(find.byKey(const Key('program-compositor-clock-source-badge')), findsNothing);

        // Clean stop before teardown.
        session.isPlaying = false;
        session.notifyListeners();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'ProgramCompositorMonitor shows 无节目声音时钟 badge when playing without program audio',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1100);
        tester.view.devicePixelRatio = 1;
        await tester.binding.setSurfaceSize(const Size(1600, 1100));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var fakeMonoUs = 0;
        final session = DesktopWorkbenchSession(
          playbackMonotonicClockUs: () => fakeMonoUs,
        );
        addTearDown(session.dispose);
        final compositor = S1ProgramCompositor(
          canvasWidth: 32,
          canvasHeight: 18,
          nativeFrameSource: (input) =>
              _deterministicFrame(input.deliveryFrameIndex),
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
        );

        await tester.pumpWidget(
          StudioDesktopShellApp(
            kindOverride: StudioPlatformUxKind.linuxDesktop,
            interactionOverride: DesktopInteractionPlatform.linux,
            session: session,
            initialWidth: 1600,
            initialRoute: StudioDesktopRoute.workbench,
            renderExecutor: const UnavailableRenderExecutor(
              reason: 'G54 L1 fallback badge test',
            ),
            programCompositor: compositor,
            programAudioEvaluator: null,
          ),
        );
        await tester.pumpAndSettle();
        final monitorState = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        session.isPlaying = true;
        session.notifyListeners();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('program-compositor-clock-source-badge')), findsOneWidget);
        expect(find.text('无节目声音时钟'), findsOneWidget);

        // Anchor at t=0, then advance injected monotonic clock by 500ms → delivery frame 15.
        monitorState.pollPlaybackClock();
        fakeMonoUs += 500000;
        final tick = monitorState.pollPlaybackClock();
        await tester.pump();
        expect(tick!.source, PlaybackClockSource.monotonicFallback);
        expect(tick.deliveryFrameIndex, 15);

        session.isPlaying = false;
        session.notifyListeners();
        await tester.pumpAndSettle();
      },
    );

        test('static redline scan: workbench_playback_clock.dart is pure Dart Web-safe', () {
      final file = File('lib/workbench_playback_clock.dart');
      expect(file.existsSync(), isTrue);
      final src = file.readAsStringSync();
      // Strip doc comments (///) before scanning forbidden runtime tokens.
      final codeLines = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('///') && !l.trimLeft().startsWith('//'))
          .join('\n');

      const forbidden = <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'package:studio_sdk/studio_sdk.dart',
        'package:flutter/material.dart',
        'Color(0x',
        'Timer.',
        'DateTime.now',
      ];
      for (final token in forbidden) {
        expect(
          codeLines.contains(token),
          isFalse,
          reason: 'workbench_playback_clock.dart must not contain $token',
        );
      }
    });
  });
}
