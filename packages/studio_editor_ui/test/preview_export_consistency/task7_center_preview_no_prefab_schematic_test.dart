import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/default_workbench_live_preview.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// User t506u: everything on the timeline that takes part in rendering should
/// be based on the NLE project. The center program preview must only host
/// [ProgramCompositorMonitor]. The schematic [DefaultWorkbenchLivePreview]
/// (controls: false) draws session appliedPrefabs LUT / transition / caption
/// style labels and must not be stacked under the center monitor.
///
/// The sidebar instance (controls: true) is keyframe / strength controls and
/// stays.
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
        reason: 'Task7 center preview schematic test; executor unused',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

bool _isInside(Element ancestor, Element node) {
  var found = false;
  node.visitAncestorElements((e) {
    if (identical(e, ancestor)) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

void main() {
  testWidgets(
    'center preview hosts ProgramCompositorMonitor without schematic DefaultWorkbenchLivePreview',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await pumpShell(tester, session);

      final monitors = find
          .byType(ProgramCompositorMonitor)
          .evaluate()
          .toList();
      expect(
        monitors,
        hasLength(1),
        reason: 'Center program preview must keep ProgramCompositorMonitor.',
      );
      final monitor = monitors.single;

      // Column inside _Preview that stacks the monitor with siblings.
      Element? previewColumn;
      monitor.visitAncestorElements((e) {
        if (e.widget is Column) {
          previewColumn = e;
          return false;
        }
        return true;
      });
      expect(previewColumn, isNotNull);

      final schematicInCenter = find
          .byType(DefaultWorkbenchLivePreview)
          .evaluate()
          .where((e) => !(e.widget as DefaultWorkbenchLivePreview).controls)
          .where((e) => _isInside(previewColumn!, e))
          .toList();
      expect(
        schematicInCenter,
        isEmpty,
        reason:
            'User t506u: center program preview must not stack the '
            'appliedPrefabs LUT/transition/caption schematic under the '
            'program compositor monitor.',
      );

      final sidebarControls = find
          .byType(DefaultWorkbenchLivePreview)
          .evaluate()
          .where((e) => (e.widget as DefaultWorkbenchLivePreview).controls)
          .toList();
      expect(
        sidebarControls,
        isNotEmpty,
        reason: 'Sidebar keyframe/strength controls must remain.',
      );
    },
  );
}
