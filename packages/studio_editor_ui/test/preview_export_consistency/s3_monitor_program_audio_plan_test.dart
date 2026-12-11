import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import '../support/fake_program_yuv420.dart';

/// Product-shell monitor shares program-audio plan with S1; cannot play yet.
void main() {
  testWidgets(
    'ProgramCompositorMonitor records shared plan with previewCanPlay false',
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
          effectEvaluationId: 'audio-plan-0',
        ),
        width: 64,
        height: 36,
        rgba: Uint8List(64 * 36 * 4),
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: (_) => full,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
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
            reason: 'S3 program-audio plan test; executor unused',
          ),
          programCompositor: compositor,
        ),
      );
      await tester.pumpAndSettle();

      final state = tester.state<ProgramCompositorMonitorState>(
        find.byType(ProgramCompositorMonitor),
      );
      final plan = state.debugLastProgramAudioPlan;
      expect(plan, isNotNull);
      expect(plan!.previewCanPlayProgramAudio, isFalse);
      expect(plan.exportMayIncludeProgramAudio, isFalse);
      expect(plan.includeEmbeddedAudioInProgramAudio, isFalse);
      expect(plan.limiterChoice.enabled, isFalse);
    },
  );
}
