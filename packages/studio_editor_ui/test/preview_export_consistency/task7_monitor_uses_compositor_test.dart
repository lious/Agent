import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// Task 7 Step 1 TDD gate.
///
/// Center program preview must host a surface keyed
/// `program-compositor-frame` that displays [ProgramCompositor] /
/// [RealtimePlaybackOutlet] program frames (post-compose proportional
/// scale allowed). Schematic LUT/transition canvas is not that path.
///
/// Expected RED until product-shell wiring. Product preview and export
/// remain inconsistent. Do not merge old stage-1 two-consumer crop code.
Future<void> pumpShell(WidgetTester tester, DesktopWorkbenchSession s) async {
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
        reason: 'Task7 monitor wiring test; executor unused',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'center preview hosts program-compositor-frame from RealtimePlaybackOutlet',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await pumpShell(tester, session);

      expect(
        find.byKey(const Key('program-compositor-frame')),
        findsOneWidget,
        reason:
            'Task 7 Step 1: workbench center must display compositor program '
            'frames (key program-compositor-frame). Not wired yet.',
      );
    },
  );
}
