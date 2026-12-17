import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// Task 7 / Task 6 gap: product export path must call bindExportTimelineClone
/// when export starts (enqueue creates the clone + binds it), so the existing
/// render-queue dialog can show export-clone marks. Do not invent new controls.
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
        reason: 'Task7 export-bind test; executor unused for enqueue',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'product enqueue binds export timeline clone and queue shows marks',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await pumpShell(tester, session);

      expect(session.professional.exportTimelineClone, isNull);

      await tester.tap(find.byKey(const Key('pro-render-queue')));
      await tester.pumpAndSettle();
      final enqueue = find.byKey(const Key('pro-queue-enqueue-h264'));
      await tester.ensureVisible(enqueue);
      await tester.pumpAndSettle();
      await tester.tap(enqueue);
      await tester.pumpAndSettle();

      expect(
        session.professional.exportTimelineClone,
        isNotNull,
        reason:
            'Product export start must create+bind ExportTimelineClone via '
            'bindExportTimelineClone so queue marks work.',
      );
      expect(
        session.professional.exportClonePresentationHints?.marksAsExportClone,
        isTrue,
      );
      // Task is fixed at enqueue for this export job.
      expect(
        session.professional.exportClonePresentationHints
            ?.inProgressExportUsesTaskFixedContent,
        isTrue,
      );

      // Re-open or already open dialog should show marks without new controls.
      expect(find.byKey(const Key('pro-queue-export-clone-mark')), findsOneWidget);
      expect(
        find.byKey(const Key('pro-queue-export-task-fixed-mark')),
        findsOneWidget,
      );
    },
  );
}
