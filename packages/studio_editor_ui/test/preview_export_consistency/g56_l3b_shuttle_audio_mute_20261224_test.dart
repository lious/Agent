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

import '../support/fake_program_yuv420.dart';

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
      effectEvaluationId: 'g56b-frame-$k',
    ),
    width: width,
    height: height,
    rgba: rgba,
  );
}

Future<ProgramFramePixels> _source(ProgramCompositorInput input) async =>
    _frameFor(input);

/// Records program-audio transport calls and models native status:
/// play -> confirmed Pulse clock; pause -> paused; stop -> unavailable.
final class _AudioEvaluator implements ProductShellProgramAudioEvaluator {
  @override
  bool get pulsePlaybackAvailable => true;

  PlaybackAudioStatus status = PlaybackAudioStatus.unavailable;
  final List<String> events = <String>[];
  int _presented = 0;

  void setPresented(int sample) {
    _presented = sample;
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
      path: '$directory/g56b_program.f32',
      sampleCount: 48000 * 60,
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
  void pauseProgramAudio() {
    events.add('pause');
    status = PlaybackAudioStatus(
      available: true,
      playing: false,
      paused: true,
      presentedSample: _presented,
      sampleRate: 48000,
      clockSource: PlaybackAudioStatus.expectedPulseClockSource,
    );
  }

  @override
  void stopProgramAudio() {
    events.add('stop');
    status = PlaybackAudioStatus.unavailable;
  }

  @override
  PlaybackAudioStatus readStatus() => status;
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
        reason: 'G56 L3b test; executor unused',
      ),
      programCompositor: compositor,
      programAudioEvaluator: evaluator,
      programAudioScratchDirectory: '/tmp/studio-g56-l3b-test',
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _settleCompose(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump();
}

S1ProgramCompositor _compositor() => S1ProgramCompositor(
  canvasWidth: 64,
  canvasHeight: 36,
  nativeFrameSource: _source,
  rgbaToYuv420: fakeProgramRgbaToYuv420,
  yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
);

bool _silenced(List<String> events) =>
    events.contains('pause') || events.contains('stop');

void main() {
  group('PEC Slice L3b (G56b): non-1x J-K-L shuttle silences program audio', () {
    testWidgets(
      '2x shuttle pauses program audio; picture keeps advancing at 2x; '
      'returning to 1x restores program audio from the current playhead',
      (tester) async {
        var mono = 0;
        final session = DesktopWorkbenchSession(
          playbackMonotonicClockUs: () => mono,
        );
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g56b-2x',
          assetId: 'asset-g56b-2x',
          trackId: 'V1',
          durationUs: 20000000,
        );
        final evaluator = _AudioEvaluator();
        await _pumpShell(tester, session, _compositor(), evaluator);
        final monitor = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        session.handleShortcut(DesktopShortcutId.playPause); // 1x play
        await tester.pumpAndSettle();
        expect(session.shuttleRate, 1);
        expect(monitor.debugPlayedProgramAudio, isTrue);
        expect(evaluator.status.hasConfirmedAudioClock, isTrue);

        evaluator.events.clear();
        session.handleShortcut(DesktopShortcutId.shuttleForward); // 1x -> 2x
        await _settleCompose(tester);
        expect(session.shuttleRate, 2);
        expect(session.isPlaying, isTrue);
        expect(
          _silenced(evaluator.events),
          isTrue,
          reason:
              'program audio must be paused/stopped at 2x: '
              '${evaluator.events}',
        );
        expect(
          evaluator.status.hasConfirmedAudioClock,
          isFalse,
          reason: 'normal-speed audio must not keep playing at 2x',
        );
        expect(evaluator.events.where((e) => e.startsWith('play:')), isEmpty);

        // Picture keeps advancing at 2x on the monotonic clock.
        final before = session.playheadUs;
        monitor.pollPlaybackClock();
        mono += 500000;
        monitor.pollPlaybackClock();
        await _settleCompose(tester);
        expect(
          session.playheadUs - before,
          closeTo(1000000, 4000),
          reason: 'picture must keep advancing at 2x while audio is silent',
        );

        evaluator.events.clear();
        session.setShuttleRateHud(1); // back to 1x
        await tester.pumpAndSettle();
        expect(session.shuttleRate, 1);
        expect(session.isPlaying, isTrue);
        final plays = evaluator.events
            .where((e) => e.startsWith('play:'))
            .toList();
        expect(
          plays,
          isNotEmpty,
          reason:
              'returning to 1x must restore program audio: '
              '${evaluator.events}',
        );
        final startSample = int.parse(plays.first.split(':')[1]);
        final expected = (session.playheadUs * 48000) ~/ 1000000;
        expect(
          startSample,
          closeTo(expected, 2000),
          reason: 'restored audio starts at the current playhead',
        );
        expect(evaluator.status.hasConfirmedAudioClock, isTrue);

        session.handleShortcut(DesktopShortcutId.playPause);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '-1x reverse shuttle pauses program audio; picture moves backward at 1x; '
      'returning to 1x restores program audio',
      (tester) async {
        var mono = 0;
        final session = DesktopWorkbenchSession(
          playbackMonotonicClockUs: () => mono,
        );
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g56b-rev',
          assetId: 'asset-g56b-rev',
          trackId: 'V1',
          durationUs: 20000000,
        );
        final evaluator = _AudioEvaluator();
        await _pumpShell(tester, session, _compositor(), evaluator);
        final monitor = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        session.scrubTo(10000000);
        await _settleCompose(tester);
        session.handleShortcut(DesktopShortcutId.playPause); // 1x play
        await tester.pumpAndSettle();
        expect(monitor.debugPlayedProgramAudio, isTrue);

        evaluator.events.clear();
        session.handleShortcut(DesktopShortcutId.shuttleReverse); // -> -1x
        await _settleCompose(tester);
        expect(session.shuttleRate, -1);
        expect(session.isPlaying, isTrue);
        expect(
          _silenced(evaluator.events),
          isTrue,
          reason:
              'program audio must be paused/stopped at -1x: '
              '${evaluator.events}',
        );
        expect(evaluator.status.hasConfirmedAudioClock, isFalse);
        expect(evaluator.events.where((e) => e.startsWith('play:')), isEmpty);

        final before = session.playheadUs;
        monitor.pollPlaybackClock();
        mono += 500000;
        monitor.pollPlaybackClock();
        await _settleCompose(tester);
        expect(
          before - session.playheadUs,
          closeTo(500000, 4000),
          reason: 'picture must keep moving backward at -1x',
        );
        expect(
          evaluator.events.where((e) => e.startsWith('play:')),
          isEmpty,
          reason: 'reverse picture motion must not restart audio',
        );

        evaluator.events.clear();
        session.handleShortcut(DesktopShortcutId.shuttleForward); // -1x -> 1x
        await tester.pumpAndSettle();
        expect(session.shuttleRate, 1);
        final plays = evaluator.events
            .where((e) => e.startsWith('play:'))
            .toList();
        expect(
          plays,
          isNotEmpty,
          reason:
              'returning to 1x must restore program audio: '
              '${evaluator.events}',
        );
        final startSample = int.parse(plays.first.split(':')[1]);
        final expected = (session.playheadUs * 48000) ~/ 1000000;
        expect(startSample, closeTo(expected, 2000));

        session.handleShortcut(DesktopShortcutId.playPause);
        await tester.pumpAndSettle();
      },
    );

    testWidgets('starting reverse from paused never starts program audio; '
        'paused state on return does not auto-play', (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.insertClip(
        label: 'g56b-start',
        assetId: 'asset-g56b-start',
        trackId: 'V1',
        durationUs: 20000000,
      );
      final evaluator = _AudioEvaluator();
      await _pumpShell(tester, session, _compositor(), evaluator);
      session.scrubTo(5000000);
      await _settleCompose(tester);

      evaluator.events.clear();
      session.setShuttleRateHud(-2);
      // Do not pumpAndSettle here: the 16 ms playback poll timer keeps
      // scheduling frames, and wall time would run the -2x reverse to 0.
      await _settleCompose(tester);
      expect(session.isPlaying, isTrue);
      expect(
        evaluator.events.where((e) => e.startsWith('play:')),
        isEmpty,
        reason:
            'reverse shuttle from paused must not start audio: '
            '${evaluator.events}',
      );

      // K: pause shuttle. Audio stays silent.
      session.handleShortcut(DesktopShortcutId.shuttlePause);
      await tester.pumpAndSettle();
      expect(session.isPlaying, isFalse);
      expect(evaluator.events.where((e) => e.startsWith('play:')), isEmpty);

      // Space: play returns to 1x and program audio starts.
      session.handleShortcut(DesktopShortcutId.playPause);
      await tester.pumpAndSettle();
      expect(session.shuttleRate, 1);
      expect(evaluator.events.where((e) => e.startsWith('play:')), isNotEmpty);
      session.handleShortcut(DesktopShortcutId.playPause);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'HUD inline note covers -1x reverse and 2x fast-forward honestly, '
      'zero dialogs',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: PlaybackPerfHudStrip(session: session)),
          ),
        );
        String statusText() => tester
            .widget<Text>(
              find.byKey(const Key('playback-perf-hud-rate-status')),
            )
            .data!;

        session.setShuttleRateHud(1);
        await tester.pump();
        expect(session.shuttlePictureOnlyHudNote, isEmpty);

        for (final rate in [-1, -2, 2]) {
          session.setShuttleRateHud(rate);
          await tester.pump();
          final note = session.shuttlePictureOnlyHudNote;
          expect(note, contains('仅画面'), reason: 'rate $rate');
          expect(note, contains('声音'), reason: 'rate $rate');
          expect(
            note,
            isNot(contains('声音保持原速')),
            reason: 'rate $rate: audio is silenced, not kept at 1x',
          );
          expect(note, contains('1x'), reason: 'rate $rate mentions return');
          expect(statusText(), contains(note), reason: 'rate $rate inline');
          expect(statusText(), contains(session.shuttleRateHudLabel));
        }
        session.setShuttleRateHud(-1);
        await tester.pump();
        expect(session.shuttlePictureOnlyHudNote, contains('倒放'));
        session.setShuttleRateHud(2);
        await tester.pump();
        expect(session.shuttlePictureOnlyHudNote, contains('快进'));

        session.setShuttleRateHud(0);
        await tester.pump();
        expect(session.shuttlePictureOnlyHudNote, isEmpty);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  });
}
