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
  group('UI Batch 47: _Cheatsheet responsive fit & topbar >=48dp touch', () {
    Widget buildShell({
      required DesktopWorkbenchSession session,
      required CreationDraftsController drafts,
      required VoidCallback onBack,
      required VoidCallback onSettings,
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
              onBackToHub: onBack,
              onOpenSettings: onSettings,
            ),
          ),
        ),
      );
    }

    testWidgets(
      'T1: 390x844 cheatsheet fits cleanly with zero overflow and >=48x48dp close button',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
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

        await tester.pumpWidget(
          buildShell(
            session: session,
            drafts: drafts,
            onBack: () {},
            onSettings: () {},
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final cardFinder = find.byKey(const Key('workbench-cheatsheet'));
        expect(cardFinder, findsOneWidget);
        final cardSize = tester.getSize(cardFinder);
        expect(cardSize.width, lessThanOrEqualTo(516 - 24));
        expect(cardSize.height, lessThanOrEqualTo(844 - 24));

        final closeFinder = find.byKey(const Key('workbench-cheatsheet-close'));
        expect(closeFinder, findsOneWidget);
        final closeSize = tester.getSize(closeFinder);
        expect(closeSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(closeSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        await tester.tap(closeFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('workbench-cheatsheet')), findsNothing);
      },
    );

    testWidgets(
      'T2: 390x516 short compact viewport cheatsheet fits cleanly, absorbs inner tap, and dismisses on outer scrim',
      (tester) async {
        tester.view.physicalSize = const Size(390, 516);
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

        await tester.pumpWidget(
          buildShell(
            session: session,
            drafts: drafts,
            onBack: () {},
            onSettings: () {},
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final cardFinder = find.byKey(const Key('workbench-cheatsheet'));
        expect(cardFinder, findsOneWidget);
        final cardSize = tester.getSize(cardFinder);
        expect(cardSize.width, lessThanOrEqualTo(420));
        expect(cardSize.height, lessThanOrEqualTo(516 - 24));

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
      'T3: desktop topbar core IconButtons enforce >=48x48dp touch targets',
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

        var backTapped = false;
        var settingsTapped = false;

        await tester.pumpWidget(
          buildShell(
            session: session,
            drafts: drafts,
            onBack: () => backTapped = true,
            onSettings: () => settingsTapped = true,
          ),
        );
        await tester.pumpAndSettle();

        for (final keyName in const [
          'workbench-back-to-hub',
          'workbench-cheatsheet-toggle',
          'workbench-settings',
        ]) {
          final finder = find.byKey(Key(keyName));
          expect(finder, findsOneWidget);
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName width must be >= 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName height must be >= 48dp',
          );
        }

        await tester.tap(find.byKey(const Key('workbench-back-to-hub')));
        await tester.tap(find.byKey(const Key('workbench-settings')));
        await tester.pumpAndSettle();
        expect(backTapped, isTrue);
        expect(settingsTapped, isTrue);
      },
    );
  });
}
