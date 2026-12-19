import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  Widget buildShell({
    required DesktopWorkbenchSession session,
    required CreationDraftsController drafts,
  }) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: EditingBayTheme(
        child: Scaffold(
          body: DesktopWorkbenchShell(
            session: session,
            drafts: drafts,
            profile: StudioPlatformUxProfile.forKind(
              StudioPlatformUxKind.linuxDesktop,
            ),
            controllers: ShellPanelControllers(),
            onBackToHub: () {},
            onOpenSettings: () {},
          ),
        ),
      ),
    );
  }

  group('UI Batch 48: 844x390 short landscape ProTimelineEditor overflow fix', () {
    testWidgets(
      'T1: 844x390 short landscape mounts DesktopWorkbenchShell with zero RenderFlex overflow',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        final drafts = CreationDraftsController();
        addTearDown(session.dispose);
        addTearDown(drafts.dispose);

        await tester.pumpWidget(buildShell(session: session, drafts: drafts));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
        expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 844x390 short landscape with _Cheatsheet open has zero overflow and clamped card',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        final drafts = CreationDraftsController();
        addTearDown(session.dispose);
        addTearDown(drafts.dispose);
        session.handleShortcut(DesktopShortcutId.toggleCheatsheet);

        await tester.pumpWidget(buildShell(session: session, drafts: drafts));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final cardFinder = find.byKey(const Key('workbench-cheatsheet'));
        expect(cardFinder, findsOneWidget);
        final cardSize = tester.getSize(cardFinder);
        expect(cardSize.width, lessThanOrEqualTo(420));
        expect(cardSize.height, lessThanOrEqualTo(390 - 24));

        // Tapping inside the cheatsheet card must not dismiss it.
        await tester.tap(find.text('快捷键速查'));
        await tester.pumpAndSettle();
        expect(cardFinder, findsOneWidget);

        // Tapping the outer scrim dismisses it.
        await tester.tapAt(const Offset(8, 8));
        await tester.pumpAndSettle();
        expect(cardFinder, findsNothing);
      },
    );

    testWidgets(
      'T3: standard 1280x800 desktop viewport preserves ProTimelineEditor layout cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        final drafts = CreationDraftsController();
        addTearDown(session.dispose);
        addTearDown(drafts.dispose);

        await tester.pumpWidget(buildShell(session: session, drafts: drafts));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
        expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
      },
    );
  });
}
