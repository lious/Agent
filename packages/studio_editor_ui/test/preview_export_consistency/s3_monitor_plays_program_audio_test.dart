import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

final class _FakePlayEvaluator implements ProductShellProgramAudioEvaluator {
  int prepareCount = 0;
  int playCount = 0;
  ProductShellProgramAudioEvaluation? last;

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
      sampleCount: 4800,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.25,
    );
    return last!;
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
  }) {
    playCount++;
    last = evaluation;
  }

  @override
  void stopProgramAudio() {}
}

void main() {
  testWidgets(
    'ProgramCompositorMonitor prepares and plays shared program audio when evaluator bound',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1100);
      tester.view.devicePixelRatio = 1;
      await tester.binding.setSurfaceSize(const Size(1600, 1100));
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final full = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'play-audio-0',
        ),
        width: 64,
        height: 36,
        rgba: Uint8List(64 * 36 * 4),
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: (_) => full,
      );
      final fake = _FakePlayEvaluator();
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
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
          programCompositor: compositor,
          programAudioEvaluator: fake,
          programAudioScratchDirectory: '/tmp/studio-program-audio-test',
        ),
      );
      await tester.pumpAndSettle();

      final state = tester.state<ProgramCompositorMonitorState>(
        find.byType(ProgramCompositorMonitor),
      );
      expect(state.debugLastProgramAudioPlan, isNotNull);
      expect(state.debugLastProgramAudioPlan!.previewCanPlayProgramAudio, isTrue);
      expect(state.debugPlayedProgramAudio, isTrue);
      expect(fake.prepareCount, greaterThan(0));
      expect(fake.playCount, greaterThan(0));
      expect(state.debugLastProgramAudioEvaluation?.path, endsWith('mix.f32'));
    },
  );
}
