import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import '../support/fake_program_yuv420.dart';

final class _FakePlayEvaluator implements ProductShellProgramAudioEvaluator {
  int prepareCount = 0;
  int playCount = 0;
  int seekCount = 0;
  int stopCount = 0;
  ProductShellProgramAudioEvaluation? last;
  int? lastStartSample;
  int? lastSeekSample;
  final List<int> startSamples = <int>[];
  final List<int> seekSamples = <int>[];

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    prepareCount++;
    last = ProductShellProgramAudioEvaluation(
      path: '$directory/mix.f32',
      sampleCount: 48000 * 3,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.25,
    );
    return last!;
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {
    playCount++;
    last = evaluation;
    lastStartSample = startSample;
    startSamples.add(startSample);
  }

  @override
  void seekProgramAudio({required int sample}) {
    seekCount++;
    lastSeekSample = sample;
    seekSamples.add(sample);
    ops.add('seek');
  }

  int pauseCount = 0;

  @override
  void pauseProgramAudio() {
    pauseCount++;
    ops.add('pause');
  }

  final List<String> ops = <String>[];

  @override
  void stopProgramAudio() {
    stopCount++;
    ops.add('stop');
  }

  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

final class _EmptyContribEvaluator implements ProductShellProgramAudioEvaluator {
  int playCount = 0;
  int seekCount = 0;

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    throw StudioException(
      includeEmbeddedAudioInProgramAudio
          ? 'EMBEDDED_AUDIO_REQUIRED'
          : 'PERSISTENT_AUDIO_REQUIRED',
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
  void stopProgramAudio() {}

  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() done, {
  int maxPumps = 40,
}) async {
  for (var i = 0; i < maxPumps && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<ProgramCompositorMonitorState> _pumpMonitor(
  WidgetTester tester, {
  required DesktopWorkbenchSession session,
  required ProductShellProgramAudioEvaluator evaluator,
  S1ProgramCompositor? compositor,
}) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final c = compositor ??
      S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: (input) => ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'play-audio-${input.deliveryFrameIndex}',
          ),
          width: 64,
          height: 36,
          rgba: Uint8List(64 * 36 * 4),
        ),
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
        reason: 'S3 program-audio play test',
      ),
      programCompositor: c,
      programAudioEvaluator: evaluator,
      programAudioScratchDirectory: '/tmp/studio-program-audio-test',
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<ProgramCompositorMonitorState>(
    find.byType(ProgramCompositorMonitor),
  );
}

void main() {
  testWidgets(
    'ProgramCompositorMonitor plays shared program audio only while isPlaying',
    (tester) async {
      final fake = _FakePlayEvaluator();
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final state = await _pumpMonitor(
        tester,
        session: session,
        evaluator: fake,
      );

      expect(state.debugLastProgramAudioPlan, isNotNull);
      expect(state.debugLastProgramAudioPlan!.previewCanPlayProgramAudio, isTrue);
      expect(state.debugPlayedProgramAudio, isFalse);
      expect(fake.playCount, 0);

      session.isPlaying = true;
      session.notifyListeners();
      await tester.pumpAndSettle();
      await _waitUntil(tester, () => fake.playCount >= 1);

      expect(state.debugPlayedProgramAudio, isTrue);
      expect(fake.prepareCount, greaterThan(0));
      expect(fake.playCount, 1);
      expect(state.debugLastProgramAudioEvaluation?.path, endsWith('mix.f32'));
    },
  );

  testWidgets(
    'scrub while playing pauses first, then seeks; does not stop or reopen',
    (tester) async {
      final fake = _FakePlayEvaluator();
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.insertClip(
        label: 'stub',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 2 * 1000000,
      );
      final state = await _pumpMonitor(
        tester,
        session: session,
        evaluator: fake,
      );

      session.isPlaying = true;
      session.notifyListeners();
      await tester.pumpAndSettle();
      await _waitUntil(tester, () => fake.playCount >= 1);
      expect(fake.playCount, 1);
      final preparesAfterPlay = fake.prepareCount;
      final stopsAfterPlay = fake.stopCount;

      session.scrubTo(500000); // 0.5s → 24000 samples; was playing
      await tester.pumpAndSettle();
      await _waitUntil(tester, () => fake.seekCount >= 1);

      expect(session.isPlaying, isFalse, reason: 'was playing: pause then seek');
      expect(fake.stopCount, stopsAfterPlay, reason: 'pause is not stop');
      expect(fake.pauseCount, 1);
      expect(fake.playCount, 1, reason: 'scrub must not reopen');
      expect(fake.prepareCount, preparesAfterPlay);
      expect(fake.seekCount, greaterThan(0));
      expect(fake.lastSeekSample, 24000);
      final pauseAt = fake.ops.indexOf('pause');
      final seekAt = fake.ops.indexOf('seek');
      expect(pauseAt, greaterThanOrEqualTo(0));
      expect(seekAt, greaterThan(pauseAt), reason: 'pause before seek');
      // Seek accompanies picture: delivery frame recomposed at new playhead.
      expect(state.debugLastDisplayPixels, isNotNull);
    },
  );

  testWidgets(
    'play opens at playhead startSample; later notifies do not reopen',
    (tester) async {
      final fake = _FakePlayEvaluator();
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.insertClip(
        label: 'stub',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 3 * 1000000,
      );
      await _pumpMonitor(tester, session: session, evaluator: fake);

      session.scrubTo(1000000); // 1s → 48000; not open yet → no seek
      await tester.pumpAndSettle();
      expect(fake.playCount, 0);
      expect(fake.seekCount, 0);

      session.isPlaying = true;
      session.notifyListeners();
      await tester.pumpAndSettle();
      await _waitUntil(tester, () => fake.playCount >= 1);

      expect(fake.playCount, 1);
      expect(fake.lastStartSample, 48000);

      session.notifyListeners();
      await tester.pumpAndSettle();
      expect(fake.playCount, 1);
      expect(fake.startSamples, [48000]);
    },
  );

  testWidgets(
    'explicit pause stops; scrub alone does not stop',
    (tester) async {
      final fake = _FakePlayEvaluator();
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.insertClip(
        label: 'stub',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 2 * 1000000,
      );
      await _pumpMonitor(tester, session: session, evaluator: fake);

      session.isPlaying = true;
      session.notifyListeners();
      await tester.pumpAndSettle();
      await _waitUntil(tester, () => fake.playCount >= 1);

      session.isPlaying = false;
      session.notifyListeners();
      await tester.pumpAndSettle();
      await _waitUntil(tester, () => fake.stopCount >= 1);
      expect(fake.stopCount, greaterThan(0));
    },
  );

  testWidgets(
    'empty program-audio contributions: monitor keeps frame and does not play',
    (tester) async {
      final fake = _EmptyContribEvaluator();
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final state = await _pumpMonitor(
        tester,
        session: session,
        evaluator: fake,
      );

      session.isPlaying = true;
      session.notifyListeners();
      await tester.pumpAndSettle();
      await _waitUntil(tester, () => state.debugLastDisplayPixels != null);

      expect(fake.playCount, 0);
      expect(state.debugPlayedProgramAudio, isFalse);
      expect(state.debugLastDisplayPixels, isNotNull);
    },
  );
}
