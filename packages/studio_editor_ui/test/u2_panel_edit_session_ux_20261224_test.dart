import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _harness(Widget child, {Size size = const Size(1280, 800)}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('Slice U2: PanelEditSessionBar UX (Desktop banner & Mobile bottom bar)', () {
    testWidgets('Desktop (>=600dp): renders in-page inspector banner, >=48x48dp targets, zero dialogs, Cancel & Apply work', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      // Pre-existing undo + redo stack
      session.professional.set('exposure', 0.15);
      session.professional.set('exposure', 0.30);
      session.undo();
      expect(session.undoDepth, 1);
      expect(session.redoDepth, 1);
      final beforeJson = session.toProjectJson();

      session.professional.openPanelSession('调色');

      await tester.pumpWidget(
        _harness(
          AnimatedBuilder(
            animation: session,
            builder: (context, _) => ProfessionalInspector(
              controller: session.professional,
              tab: session.professional.inspectorTab,
            ),
          ),
          size: const Size(1280, 800),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('panel-session-desktop-banner')), findsOneWidget);
      expect(find.byKey(const Key('panel-session-mobile-bar')), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);

      final cancelFinder = find.byKey(const Key('panel-session-cancel-btn'));
      final applyFinder = find.byKey(const Key('panel-session-apply-btn'));
      expect(cancelFinder, findsOneWidget);
      expect(applyFinder, findsOneWidget);

      final cancelSize = tester.getSize(cancelFinder);
      final applySize = tester.getSize(applyFinder);
      expect(cancelSize.width, greaterThanOrEqualTo(48));
      expect(cancelSize.height, greaterThanOrEqualTo(48));
      expect(applySize.width, greaterThanOrEqualTo(48));
      expect(applySize.height, greaterThanOrEqualTo(48));

      // Live preview edits
      session.professional.set('exposure', 0.75);
      session.professional.set('contrast', 0.85);
      await tester.pumpAndSettle();
      expect(session.undoDepth, 1);
      expect(session.redoDepth, 1);

      // Tap Cancel -> rolls back & preserves redo stack
      await tester.tap(cancelFinder);
      await tester.pumpAndSettle();
      expect(session.hasActivePanelSession, isFalse);
      expect(session.toProjectJson(), beforeJson);
      expect(session.undoDepth, 1);
      expect(session.redoDepth, 1);

      // Re-open session, tweak multiple parameters, tap Apply -> 1 atomic undo step
      session.professional.openPanelSession('调色');
      session.professional.set('exposure', 0.65);
      session.professional.set('saturation', 1.40);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('panel-session-apply-btn')));
      await tester.pumpAndSettle();
      expect(session.hasActivePanelSession, isFalse);
      expect(session.undoDepth, 2);
      expect(session.redoDepth, 0);
      final appliedJson = session.toProjectJson();

      session.undo();
      expect(session.toProjectJson(), beforeJson);
      session.redo();
      expect(session.toProjectJson(), appliedJson);
    });

    testWidgets('Mobile (<600dp): renders bottom Cancel/Apply bar, >=48x48dp targets, zero dialogs, zero overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final beforeJson = session.toProjectJson();

      session.professional.openPanelSession('调色');

      await tester.pumpWidget(
        _harness(
          AnimatedBuilder(
            animation: session,
            builder: (context, _) => SizedBox(
              width: 390,
              height: 420,
              child: ProfessionalInspector(
                controller: session.professional,
                tab: session.professional.inspectorTab,
              ),
            ),
          ),
          size: const Size(390, 844),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('panel-session-mobile-bar')), findsOneWidget);
      expect(find.byKey(const Key('panel-session-desktop-banner')), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);

      final cancelSize = tester.getSize(find.byKey(const Key('panel-session-cancel-btn')));
      final applySize = tester.getSize(find.byKey(const Key('panel-session-apply-btn')));
      expect(cancelSize.width, greaterThanOrEqualTo(48));
      expect(cancelSize.height, greaterThanOrEqualTo(48));
      expect(applySize.width, greaterThanOrEqualTo(48));
      expect(applySize.height, greaterThanOrEqualTo(48));

      session.professional.set('exposure', 0.8);
      session.professional.set('contrast', 0.9);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('panel-session-apply-btn')));
      await tester.pumpAndSettle();
      expect(session.hasActivePanelSession, isFalse);
      expect(session.undoDepth, 1);

      session.undo();
      expect(session.toProjectJson(), beforeJson);
    });

    testWidgets('W8: dragging a ProfessionalInspector slider coalesces into ONE undo step', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.selectInspector('调色');

      await tester.pumpWidget(
        _harness(
          AnimatedBuilder(
            animation: session,
            builder: (context, _) => ProfessionalInspector(
              controller: session.professional,
              tab: session.professional.inspectorTab,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sliderFinder = find.byKey(const Key('pro-lift'));
      expect(sliderFinder, findsOneWidget);
      await tester.ensureVisible(sliderFinder);
      await tester.pumpAndSettle();

      final beforeVal = session.professional.number('lift', 0);
      await tester.drag(sliderFinder, const Offset(80, 0));
      await tester.pumpAndSettle();

      expect(session.hasActivePanelSession, isFalse);
      expect(session.undoDepth, 1);
      expect(session.professional.number('lift', 0), isNot(closeTo(beforeVal, 1e-6)));

      session.undo();
      expect(session.professional.number('lift', 0), closeTo(beforeVal, 1e-6));
    });

    testWidgets('Desktop tab switch with unapplied session shows inline prompt (zero dialogs) and switches after Apply', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.openPanelSession('调色');
      session.professional.set('exposure', 0.55);

      await tester.pumpWidget(
        _harness(
          AnimatedBuilder(
            animation: session,
            builder: (context, _) => ProfessionalInspector(
              controller: session.professional,
              tab: session.professional.inspectorTab,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Request switching tab while unapplied changes exist
      session.professional.selectInspector('动效');
      await tester.pumpAndSettle();

      // Stays on 调色 until user chooses Apply or Cancel; zero dialogs
      expect(session.professional.inspectorTab, '调色');
      expect(session.professional.pendingInspectorTab, '动效');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);

      await tester.tap(find.byKey(const Key('panel-session-apply-btn')));
      await tester.pumpAndSettle();

      expect(session.hasActivePanelSession, isFalse);
      expect(session.professional.inspectorTab, '动效');
      expect(session.professional.pendingInspectorTab, isNull);
      expect(session.undoDepth, 1);
    });

    testWidgets('DesktopWorkbenchShell disables toolbar Undo/Redo during active panel session', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);
      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);
      session.professional.set('exposure', 0.25);
      session.professional.openPanelSession('调色');

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: DesktopWorkbenchShell(
              session: session,
              drafts: drafts,
              profile: StudioPlatformUxProfile.resolve(
                kindOverride: StudioPlatformUxKind.linuxDesktop,
              ),
              controllers: controllers,
              onBackToHub: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('panel-session-desktop-banner')), findsOneWidget);
      final undoBtn = tester.widget<IconButton>(
        find.byKey(const Key('workbench-undo')),
      );
      expect(undoBtn.onPressed, isNull);
    });
  });

  group('Slice U2: W11 Redline static scan', () {
    test('new U2 files use zero flutter/material.dart, zero dart:io, zero dialogs', () {
      final files = [
        File('lib/workbench_history_facade.dart'),
        File('lib/panel_edit_session_bar.dart'),
      ];
      for (final file in files) {
        expect(file.existsSync(), isTrue, reason: '${file.path} must exist');
        final src = file.readAsStringSync();
        expect(src, isNot(contains('package:flutter/material.dart')));
        expect(src, isNot(contains("import 'dart:io'")));
        expect(src, isNot(contains('package:studio_sdk/studio_sdk.dart')));
        expect(src, isNot(contains('showDialog')));
        expect(src, isNot(contains('AlertDialog')));
        expect(src, isNot(contains('SimpleDialog')));
      }
      final barSrc = File('lib/panel_edit_session_bar.dart').readAsStringSync();
      expect(barSrc, contains('package:material_ui/material_ui.dart'));
      expect(barSrc, contains('EditingBayTokens'));
    });
  });
}
