import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/mounted_cast_panel.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// User t506u follow-up: center program preview must not stack
/// [MountedCastPanel] (controls: false) under the compositor monitor, and
/// [Phase6MonitorOverlayBar] must keep aspect / safe-zone chips while dropping
/// the separate 180×120「预览叠层」schematic (p6-safezone-painter).
///
/// Sidebar MountedCastPanel(controls: true) stays.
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
        reason: 'Task7 center cast/safezone schematic test; executor unused',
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

Element? _previewColumnFor(Element monitor) {
  Element? previewColumn;
  monitor.visitAncestorElements((e) {
    if (e.widget is Column) {
      previewColumn = e;
      return false;
    }
    return true;
  });
  return previewColumn;
}

void main() {
  testWidgets(
    'center preview has no MountedCastPanel schematic; sidebar controls stay',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await pumpShell(tester, session);

      final monitors =
          find.byType(ProgramCompositorMonitor).evaluate().toList();
      expect(monitors, hasLength(1));
      final previewColumn = _previewColumnFor(monitors.single);
      expect(previewColumn, isNotNull);

      final castInCenter = find
          .byType(MountedCastPanel)
          .evaluate()
          .where((e) => !(e.widget as MountedCastPanel).controls)
          .where((e) => _isInside(previewColumn!, e))
          .toList();
      expect(
        castInCenter,
        isEmpty,
        reason:
            'User t506u: center program preview must not stack MountedCastPanel '
            '「原创 2D 占位」under the program compositor monitor.',
      );

      final sidebarCast = find
          .byType(MountedCastPanel)
          .evaluate()
          .where((e) => (e.widget as MountedCastPanel).controls)
          .toList();
      expect(
        sidebarCast,
        isNotEmpty,
        reason: 'Sidebar MountedCastPanel pose/expression controls must remain.',
      );
    },
  );

  testWidgets(
    'Phase6MonitorOverlayBar keeps aspect/safe chips without 预览叠层 schematic',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await pumpShell(tester, session);

      expect(find.byType(Phase6MonitorOverlayBar), findsOneWidget);
      expect(find.byKey(const Key('p6-monitor-aspect-16:9')), findsOneWidget);
      expect(find.byKey(const Key('p6-safe-youtubeShorts')), findsOneWidget);

      expect(
        find.byKey(const Key('p6-safezone-painter')),
        findsNothing,
        reason:
            'User t506u: center must not show the 180×120 预览叠层 safe-zone '
            'schematic; it is not a program frame.',
      );
      expect(
        find.byKey(const Key('p6-monitor-overlay-label')),
        findsNothing,
      );
      expect(find.text('预览叠层'), findsNothing);
    },
  );
}
