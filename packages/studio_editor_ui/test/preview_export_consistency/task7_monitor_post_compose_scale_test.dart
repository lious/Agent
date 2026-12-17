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

/// Task 7 Step 2: when a native frame source is present, center monitor shows
/// the compositor's post-compose program frame under program-compositor-frame.
/// User t536u: no long-edge-128 bitmap shrink; layout fits it into the panel.
Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  S1ProgramCompositor? compositor,
}) async {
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
      session: s,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      renderExecutor: const UnavailableRenderExecutor(
        reason: 'Task7 scale test; executor unused',
      ),
      programCompositor: compositor,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'program-compositor-frame displays the compositor program frame from source',
    (tester) async {
      final full = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'native-wiring-0',
        ),
        width: 160,
        height: 90,
        rgba: Uint8List.fromList(
          List<int>.generate(160 * 90 * 4, (i) => i & 0xff),
        ),
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 160,
        canvasHeight: 90,
        nativeFrameSource: (_) => full,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await pumpShell(tester, session, compositor: compositor);

      expect(find.byKey(const Key('program-compositor-frame')), findsOneWidget);
      expect(find.byKey(const Key('program-compositor-scaled')), findsOneWidget);

      final state = tester.state<ProgramCompositorMonitorState>(
        find.byType(ProgramCompositorMonitor),
      );
      final display = state.debugLastDisplayPixels;
      expect(display, isNotNull);
      expect(display!.frame.effectEvaluationId, 'native-wiring-0');
      // User t536u: product monitor shows the compositor's own program frame
      // (no long-edge-128 bitmap shrink); layout fits it into the panel.
      expect(display.width, 160);
      expect(display.height, 90);
    },
  );
}
