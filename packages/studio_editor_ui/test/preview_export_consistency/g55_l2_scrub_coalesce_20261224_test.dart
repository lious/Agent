import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import '../support/fake_program_yuv420.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_playback_clock.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const String _lutCubeWarm = '''
TITLE "G55 Warm"
LUT_3D_SIZE 2
0.0 0.0 0.0
1.0 0.0 0.0
0.0 1.0 0.0
1.0 1.0 0.0
0.0 0.0 1.0
1.0 0.0 1.0
0.0 1.0 1.0
1.0 1.0 1.0
''';

const String _lutCubeCool = '''
TITLE "G55 Cool"
LUT_3D_SIZE 2
0.0 0.0 0.2
0.8 0.0 0.2
0.0 0.8 0.2
0.8 0.8 0.2
0.0 0.0 1.0
0.8 0.0 1.0
0.0 0.8 1.0
0.8 0.8 1.0
''';

/// Deterministic RGBA frame encoding both delivery frame index [k] and
/// active program effect signature (e.g. LUT title) so tests can verify
/// byte-for-byte parity between scrub/live preview and static export.
ProgramFramePixels _deterministicFrameForInput(
  ProgramCompositorInput input, {
  int width = 32,
  int height = 18,
}) {
  final k = input.deliveryFrameIndex;
  final effects = input.snapshot.programEffects;
  var effectTag = 0;
  if (effects != null && effects.isNotEmpty) {
    final text = effects.toString();
    if (text.contains('G55 Cool')) {
      effectTag = 200;
    } else if (text.contains('G55 Warm')) {
      effectTag = 100;
    } else {
      effectTag = 50;
    }
  }
  final rgba = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    rgba[i * 4] = (k * 7 + effectTag) & 0xFF;
    rgba[i * 4 + 1] = ((k * 13 + i) ^ effectTag) & 0xFF;
    rgba[i * 4 + 2] = (255 - (k * 3)) & 0xFF;
    rgba[i * 4 + 3] = 255;
  }
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: k,
      effectEvaluationId: 'g55-frame-$k-fx-$effectTag',
    ),
    width: width,
    height: height,
    rgba: rgba,
  );
}

final class _GatedFrameSource {
  final List<int> startedFrames = <int>[];
  final List<Completer<void>> _gates = <Completer<void>>[];
  bool gated = false;
  int currentInFlight = 0;
  int maxConcurrent = 0;

  Future<ProgramFramePixels> call(ProgramCompositorInput input) async {
    currentInFlight++;
    if (currentInFlight > maxConcurrent) {
      maxConcurrent = currentInFlight;
    }
    startedFrames.add(input.deliveryFrameIndex);
    try {
      if (gated) {
        final gate = Completer<void>();
        _gates.add(gate);
        await gate.future;
      }
      return _deterministicFrameForInput(input);
    } finally {
      currentInFlight--;
    }
  }

  int get pendingGateCount => _gates.where((g) => !g.isCompleted).length;

  void releaseNext() {
    for (final gate in _gates) {
      if (!gate.isCompleted) {
        gate.complete();
        return;
      }
    }
  }

  void releaseAll() {
    for (final gate in _gates) {
      if (!gate.isCompleted) {
        gate.complete();
      }
    }
  }
}

final class _RecordingAudioEvaluator implements ProductShellProgramAudioEvaluator {
  @override
  bool get pulsePlaybackAvailable => true;

  final List<String> events = <String>[];
  final List<Map<String, dynamic>> preparedProjects = <Map<String, dynamic>>[];
  PlaybackAudioStatus status = PlaybackAudioStatus.unavailable;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    events.add('prepare');
    preparedProjects.add(Map<String, dynamic>.from(projectDocument));
    return ProductShellProgramAudioEvaluation(
      path: '$directory/g55_program.f32',
      sampleCount: 48000 * 10,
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
    status = PlaybackAudioStatus(
      available: true,
      playing: true,
      presentedSample: startSample,
      sampleRate: 48000,
      clockSource: PlaybackAudioStatus.expectedPulseClockSource,
    );
  }

  @override
  void seekProgramAudio({required int sample}) {
    events.add('seek:$sample');
  }

  @override
  void pauseProgramAudio() {
    events.add('pause');
    status = PlaybackAudioStatus(
      available: true,
      playing: false,
      presentedSample: status.presentedSample,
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

void main() {
  group('PEC Slice L2 (G55): SingleFlightLatestCoalescer pure-Dart invariants', () {
    test('drops superseded intermediate requests, enforces maxConcurrent == 1, settles on final target', () async {
      final coalescer = SingleFlightLatestCoalescer();
      var latestTarget = 0;
      var settledTarget = -1;
      var inFlightNow = 0;
      var maxConcurrent = 0;
      final startedTargets = <int>[];
      final gates = <Completer<void>>[];

      Future<void> run(int gen) async {
        inFlightNow++;
        if (inFlightNow > maxConcurrent) maxConcurrent = inFlightNow;
        final target = latestTarget;
        startedTargets.add(target);
        final gate = Completer<void>();
        gates.add(gate);
        try {
          await gate.future;
          if (!coalescer.isCurrent(gen)) return;
          settledTarget = target;
        } finally {
          inFlightNow--;
        }
      }

      // Fire 20 rapid requests while request 1 is in flight.
      for (var i = 1; i <= 20; i++) {
        latestTarget = i;
        coalescer.request(run);
      }

      expect(maxConcurrent, 1);
      expect(startedTargets, [1]);
      expect(coalescer.isInFlight, isTrue);
      expect(coalescer.hasPending, isTrue);
      expect(coalescer.coalescedCount, 19);
      expect(settledTarget, -1);

      // Finish run 1 (stale) -> must immediately start run 2 for target 20.
      gates[0].complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(settledTarget, -1, reason: 'stale run 1 must not overwrite settledTarget');
      expect(startedTargets, [1, 20]);
      expect(maxConcurrent, 1);
      expect(coalescer.isInFlight, isTrue);
      expect(coalescer.hasPending, isFalse);

      // Finish run 2 (current) -> settles on 20.
      gates[1].complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(settledTarget, 20);
      expect(coalescer.isInFlight, isFalse);
      expect(coalescer.hasPending, isFalse);
      expect(coalescer.startedCount, 2);
      expect(coalescer.maxConcurrent, 1);
    });

    test('recovers after an error and still drains pending latest target', () async {
      final coalescer = SingleFlightLatestCoalescer();
      var latestTarget = 0;
      var settledTarget = -1;
      final errors = <Object>[];
      final gate1 = Completer<void>();

      Future<void> run(int gen) async {
        final target = latestTarget;
        if (target == 1) {
          await gate1.future;
          throw StateError('transient compose failure');
        }
        if (coalescer.isCurrent(gen)) {
          settledTarget = target;
        }
      }

      latestTarget = 1;
      coalescer.request(run, onError: (e, _) => errors.add(e));
      latestTarget = 2;
      coalescer.request(run, onError: (e, _) => errors.add(e));

      gate1.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(errors.length, 1);
      expect(settledTarget, 2);
      expect(coalescer.isInFlight, isFalse);
      expect(coalescer.hasPending, isFalse);
    });
  });

  group('PEC Slice L2 (G55): Scrub Coalescing & Live Parameter Preview', () {
    testWidgets(
      '20 rapid scrubTo updates coalesce to single-flight (compose count << 20), zero stale overwrite, byte-identical final frame',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1100);
        tester.view.devicePixelRatio = 1;
        await tester.binding.setSurfaceSize(const Size(1600, 1100));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g55-clip',
          assetId: 'asset-g55',
          trackId: 'V1',
          durationUs: 2000000, // 60 frames @ 30fps
        );

        final source = _GatedFrameSource();
        final compositor = S1ProgramCompositor(
          canvasWidth: 32,
          canvasHeight: 18,
          nativeFrameSource: source.call,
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
              reason: 'G55 L2 scrub coalescing test',
            ),
            programCompositor: compositor,
          ),
        );
        await tester.pumpAndSettle();

        final monitorState = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );
        expect(monitorState.debugLastDeliveredFrameIndex, 0);

        // Reset counters and enable gating before 20 rapid scrubs.
        source.startedFrames.clear();
        source.maxConcurrent = 0;
        source.gated = true;
        final coalescedBefore = monitorState.debugCoalescedRefreshCount;

        for (var k = 1; k <= 20; k++) {
          final targetUs = sequenceFrameTimeUs(
            frameIndex: k,
            fpsNum: 30,
            fpsDen: 1,
          );
          session.scrubTo(targetUs);
        }

        // Only the first scrub should be in flight; the other 19 are coalesced.
        expect(source.maxConcurrent, 1);
        expect(source.startedFrames, [1]);
        expect(
          monitorState.debugCoalescedRefreshCount - coalescedBefore,
          19,
        );

        // Release frame 1 -> stale frame 1 must be discarded and frame 20 started.
        source.releaseNext();
        await tester.pump();
        await tester.pump();
        expect(
          monitorState.debugLastDeliveredFrameIndex,
          isNot(1),
          reason: 'stale frame 1 must never overwrite displayed frame',
        );
        expect(source.startedFrames, [1, 20]);
        expect(source.maxConcurrent, 1);

        // Release frame 20 -> settles on exact final frame 20.
        source.gated = false;
        source.releaseAll();
        await tester.pumpAndSettle();

        expect(source.startedFrames.length, 2, reason: '2 << 20 compositions');
        expect(source.maxConcurrent, 1);
        expect(monitorState.debugLastDeliveredFrameIndex, 20);

        // Verify byte-for-byte parity with static compose at frame 20.
        final staticYuv = await compositor.composeProgramYuv420(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: {},
              captionEntries: [],
              captionFonts: [],
              clipGainsByClipId: {},
              includeEmbeddedAudioInProgramAudio: false,
            ),
            deliveryFrameIndex: 20,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final staticDisplay = fakeProgramYuv420ToDisplay(
          staticYuv,
          maxLongEdge: 0,
        );
        expect(monitorState.debugLastDisplayPixels, isNotNull);
        expect(
          monitorState.debugLastDisplayPixels!.rgba,
          equals(staticDisplay.rgba),
        );
      },
    );


    testWidgets(
      'fast ruler horizontal drag gesture (workbench-ruler) coalesces and settles on byte-identical final frame',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1100);
        tester.view.devicePixelRatio = 1;
        await tester.binding.setSurfaceSize(const Size(1600, 1100));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g55-ruler-drag',
          assetId: 'asset-g55-ruler',
          trackId: 'V1',
          durationUs: 4000000, // 120 frames @ 30fps
        );

        final source = _GatedFrameSource();
        final compositor = S1ProgramCompositor(
          canvasWidth: 32,
          canvasHeight: 18,
          nativeFrameSource: source.call,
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
              reason: 'G55 L2 ruler drag gesture test',
            ),
            programCompositor: compositor,
          ),
        );
        await tester.pumpAndSettle();

        final monitorState = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );
        final rulerFinder = find.byKey(const Key('workbench-ruler'));
        expect(rulerFinder, findsOneWidget);
        final rulerRect = tester.getRect(rulerFinder);

        source.startedFrames.clear();
        source.maxConcurrent = 0;
        source.gated = true;

        // Start a horizontal drag across the ruler with 15 rapid moveBy steps.
        final gesture = await tester.startGesture(
          Offset(rulerRect.left + 8, rulerRect.center.dy),
        );
        for (var i = 0; i < 15; i++) {
          await gesture.moveBy(const Offset(12, 0));
        }
        await gesture.up();

        expect(source.maxConcurrent, 1);
        expect(source.startedFrames.length, lessThanOrEqualTo(2));

        source.gated = false;
        source.releaseAll();
        await tester.pumpAndSettle();

        final finalFrameIndex = deliveryFrameIndexFromPlayheadUs(
          playheadUs: session.playheadUs,
          fpsNumerator: 30,
          fpsDenominator: 1,
        );
        expect(finalFrameIndex, greaterThan(0));
        expect(source.maxConcurrent, 1);
        expect(source.startedFrames.length, lessThan(15));
        expect(monitorState.debugLastDeliveredFrameIndex, finalFrameIndex);

        final staticYuv = await compositor.composeProgramYuv420(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: {},
              captionEntries: [],
              captionFonts: [],
              clipGainsByClipId: {},
              includeEmbeddedAudioInProgramAudio: false,
            ),
            deliveryFrameIndex: finalFrameIndex,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final staticDisplay = fakeProgramYuv420ToDisplay(
          staticYuv,
          maxLongEdge: 0,
        );
        expect(
          monitorState.debugLastDisplayPixels!.rgba,
          equals(staticDisplay.rgba),
        );
      },
    );

    testWidgets(
      'scrubbing while playing pauses then seeks without stop, coalescing intermediate drag frames',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1100);
        tester.view.devicePixelRatio = 1;
        await tester.binding.setSurfaceSize(const Size(1600, 1100));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g55-play-scrub',
          assetId: 'asset-g55-audio',
          trackId: 'V1',
          durationUs: 2000000,
        );

        final source = _GatedFrameSource();
        final evaluator = _RecordingAudioEvaluator();
        final compositor = S1ProgramCompositor(
          canvasWidth: 32,
          canvasHeight: 18,
          nativeFrameSource: source.call,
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
              reason: 'G55 L2 play-then-scrub test',
            ),
            programCompositor: compositor,
            programAudioEvaluator: evaluator,
            programAudioScratchDirectory: '/tmp/studio-g55-l2-test',
          ),
        );
        await tester.pumpAndSettle();

        final monitorState = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        // Start playback so program audio is active.
        session.isPlaying = true;
        session.notifyListeners();
        await tester.pumpAndSettle();
        expect(monitorState.debugPlayedProgramAudio, isTrue);

        // Clear event log, gate compositor, and scrub rapidly 10 times while playing.
        evaluator.events.clear();
        source.startedFrames.clear();
        source.maxConcurrent = 0;
        source.gated = true;

        for (var k = 5; k <= 14; k++) {
          session.scrubTo(
            sequenceFrameTimeUs(frameIndex: k, fpsNum: 30, fpsDen: 1),
          );
        }

        expect(session.isPlaying, isFalse);
        expect(evaluator.events.where((e) => e == 'stop'), isEmpty);
        expect(evaluator.events.first, 'pause');
        expect(
          evaluator.events.where((e) => e.startsWith('seek:')),
          isNotEmpty,
        );
        expect(source.maxConcurrent, 1);
        expect(source.startedFrames, [5]);

        source.gated = false;
        source.releaseAll();
        await tester.pumpAndSettle();

        expect(evaluator.events.where((e) => e == 'stop'), isEmpty);
        expect(source.startedFrames, [5, 14]);
        expect(monitorState.debugLastDeliveredFrameIndex, 14);
      },
    );

    testWidgets(
      'live visual parameter preview in panel session during active playback updates next delivery frame without stopping playback or jumping playhead',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1100);
        tester.view.devicePixelRatio = 1;
        await tester.binding.setSurfaceSize(const Size(1600, 1100));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g55-live-param',
          assetId: 'asset-g55-param',
          trackId: 'V1',
          durationUs: 2000000,
        );

        final source = _GatedFrameSource();
        final evaluator = _RecordingAudioEvaluator();
        final compositor = S1ProgramCompositor(
          canvasWidth: 32,
          canvasHeight: 18,
          nativeFrameSource: source.call,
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
              reason: 'G55 L2 live visual parameter preview test',
            ),
            programCompositor: compositor,
            programAudioEvaluator: evaluator,
            programAudioScratchDirectory: '/tmp/studio-g55-l2-param',
          ),
        );
        await tester.pumpAndSettle();

        final monitorState = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        // Start playback and advance via audio clock to frame 5 (8000 samples).
        session.isPlaying = true;
        session.notifyListeners();
        await tester.pumpAndSettle();

        evaluator.status = const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 9600, // 200000us -> exact frame 6 @ 30fps
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        );
        monitorState.pollPlaybackClock();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(monitorState.debugLastDeliveredFrameIndex, 6);
        final playheadBeforePanel = session.playheadUs;
        final pixelsBeforeLut = Uint8List.fromList(
          monitorState.debugLastDisplayPixels!.rgba,
        );
        final undoBefore = session.undoDepth;

        // Open transactional panel session (CapCut-aligned) while playing.
        session.beginPanelSession(label: '调色');
        await tester.pump();
        expect(session.isPlaying, isTrue);
        expect(session.playheadUs, playheadBeforePanel);

        // Rapidly preview two LUT adjustments while playing.
        source.gated = true;
        source.startedFrames.clear();
        source.maxConcurrent = 0;

        final warmOutcome = session.professional.applyInspectorSequenceFileLut(_lutCubeWarm);
        final coolOutcome = session.professional.applyInspectorSequenceFileLut(_lutCubeCool);
        expect(warmOutcome.ok, isTrue, reason: warmOutcome.message);
        expect(coolOutcome.ok, isTrue, reason: coolOutcome.message);

        expect(session.isPlaying, isTrue);
        expect(session.playheadUs, playheadBeforePanel);
        expect(session.undoDepth, undoBefore, reason: 'live preview does not push undo');
        expect(source.maxConcurrent, 1);

        source.gated = false;
        source.releaseAll();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        // Displayed frame at k=5 must already reflect the latest Cool LUT.
        expect(session.isPlaying, isTrue);
        expect(session.playheadUs, playheadBeforePanel);
        expect(monitorState.debugLastDisplayPixels!.rgba, isNot(equals(pixelsBeforeLut)));

        // Advance playback clock to next delivery frame (k=9, 14400 samples).
        evaluator.status = const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 14400, // 300000us -> exact frame 9 @ 30fps
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        );
        monitorState.pollPlaybackClock();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        expect(session.isPlaying, isTrue);
        expect(monitorState.debugLastDeliveredFrameIndex, 9);

        // Verify frame 6 pixels match static compose with Cool LUT.
        final expectedYuv = await compositor.composeProgramYuv420(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: const {},
              captionEntries: const [],
              captionFonts: const [],
              clipGainsByClipId: const {},
              includeEmbeddedAudioInProgramAudio: false,
              programEffects: [
                for (final e in (session.professional.nleDocument.toJson()['effects'] as List? ?? const []))
                  if (e is Map) Map<String, dynamic>.from(e),
              ],
            ),
            deliveryFrameIndex: 9,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final expectedRgba = fakeProgramYuv420ToDisplay(
          expectedYuv,
          maxLongEdge: 0,
        ).rgba;
        expect(monitorState.debugLastDisplayPixels!.rgba, equals(expectedRgba));

        // Apply panel session -> 1 atomic undo step, playback stays uninterrupted.
        final playheadAtApply = session.playheadUs;
        expect(session.applyPanelSession(), isTrue);
        expect(session.isPlaying, isTrue);
        expect(session.playheadUs, playheadAtApply);
        expect(session.undoDepth, undoBefore + 1);

        // Stop playback cleanly before teardown.
        session.isPlaying = false;
        session.notifyListeners();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'live audio gain preview in panel session during active playback re-prepares audio without stopping playback, and cancel rolls back cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1100);
        tester.view.devicePixelRatio = 1;
        await tester.binding.setSurfaceSize(const Size(1600, 1100));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.insertClip(
          label: 'g55-audio-param',
          assetId: 'asset-g55-gain',
          trackId: 'V1',
          durationUs: 2000000,
        );
        final clipId = session.clips.last.id;

        final source = _GatedFrameSource();
        final evaluator = _RecordingAudioEvaluator();
        final compositor = S1ProgramCompositor(
          canvasWidth: 32,
          canvasHeight: 18,
          nativeFrameSource: source.call,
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
              reason: 'G55 L2 live audio gain preview test',
            ),
            programCompositor: compositor,
            programAudioEvaluator: evaluator,
            programAudioScratchDirectory: '/tmp/studio-g55-l2-gain',
          ),
        );
        await tester.pumpAndSettle();

        final monitorState = tester.state<ProgramCompositorMonitorState>(
          find.byType(ProgramCompositorMonitor),
        );

        session.isPlaying = true;
        session.notifyListeners();
        await tester.pumpAndSettle();
        final preparesBefore = evaluator.preparedProjects.length;
        final undoBefore = session.undoDepth;

        // Advance to frame 3 (4800 samples = 100000us).
        evaluator.status = const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 4800,
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        );
        monitorState.pollPlaybackClock();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final playheadAtPanelOpen = session.playheadUs;

        session.beginPanelSession(label: '音频增益');
        session.setClipGain(clipId, -6.0);
        session.setClipGain(clipId, -12.0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        expect(session.isPlaying, isTrue);
        expect(session.playheadUs, playheadAtPanelOpen);
        expect(session.undoDepth, undoBefore);
        expect(evaluator.preparedProjects.length, greaterThan(preparesBefore));

        // Advance clock while panel session is open, then cancel panel session.
        evaluator.status = const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 9600,
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        );
        monitorState.pollPlaybackClock();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(session.playheadUs, greaterThan(playheadAtPanelOpen));

        session.cancelPanelSession();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        expect(session.isPlaying, isTrue);
        expect(session.clips.firstWhere((c) => c.id == clipId).gainDb, 0.0);
        expect(session.undoDepth, undoBefore);

        // Playback clock must still advance cleanly after cancel while playing.
        final playheadAfterCancel = session.playheadUs;
        evaluator.status = const PlaybackAudioStatus(
          available: true,
          playing: true,
          presentedSample: 12000,
          sampleRate: 48000,
          clockSource: PlaybackAudioStatus.expectedPulseClockSource,
        );
        monitorState.pollPlaybackClock();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(session.playheadUs, greaterThanOrEqualTo(playheadAfterCancel));

        // Stop playback cleanly before teardown.
        session.isPlaying = false;
        session.notifyListeners();
        await tester.pumpAndSettle();
      },
    );
  });
}
