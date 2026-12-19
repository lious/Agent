import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compact_workbench_drawer.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/prefab_asset_library_panel.dart';
import 'package:studio_editor_ui/professional_keymaps.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrapShell({
  required Size size,
  required DesktopWorkbenchSession session,
  required CreationDraftsController drafts,
  required ShellPanelControllers controllers,
  required StudioPlatformUxProfile profile,
  VoidCallback? onOpenSettings,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: DesktopWorkbenchShell(
            session: session,
            drafts: drafts,
            profile: profile,
            controllers: controllers,
            onBackToHub: () {},
            onOpenSettings: onOpenSettings ?? () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: narrow 390x844 viewport mounts CompactWorkbenchBottomBar with >=48x48dp buttons and zero overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        _wrapShell(
          size: const Size(390, 844),
          session: session,
          drafts: drafts,
          controllers: controllers,
          profile: StudioPlatformUxProfile.resolve(
            kindOverride: StudioPlatformUxKind.mobileCompact,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CompactWorkbenchBottomBar), findsOneWidget);
      for (final key in const [
        Key('compact-bottom-inspector-drawer-btn'),
        Key('compact-bottom-export-btn'),
        Key('compact-bottom-settings-btn'),
      ]) {
        final finder = find.byKey(key);
        expect(finder, findsOneWidget);
        final sz = tester.getSize(finder);
        expect(sz.width, greaterThanOrEqualTo(48.0));
        expect(sz.height, greaterThanOrEqualTo(48.0));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: tapping inspector drawer button opens inline non-modal CompactInspectorDrawer and close button dismisses it',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        _wrapShell(
          size: const Size(390, 844),
          session: session,
          drafts: drafts,
          controllers: controllers,
          profile: StudioPlatformUxProfile.resolve(
            kindOverride: StudioPlatformUxKind.mobileCompact,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('compact-inspector-drawer')), findsNothing);
      await tester.tap(
        find.byKey(const Key('compact-bottom-inspector-drawer-btn')),
      );
      await tester.pumpAndSettle();

      final drawerFinder = find.byKey(const Key('compact-inspector-drawer'));
      expect(drawerFinder, findsOneWidget);
      expect(tester.getSize(drawerFinder).height, lessThanOrEqualTo(844 * 0.6));

      final closeBtn = find.byKey(const Key('compact-inspector-drawer-close'));
      expect(closeBtn, findsOneWidget);
      expect(tester.getSize(closeBtn).width, greaterThanOrEqualTo(48.0));
      expect(tester.getSize(closeBtn).height, greaterThanOrEqualTo(48.0));

      await tester.tap(closeBtn);
      await tester.pumpAndSettle();
      expect(drawerFinder, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: landscape 844x390 and tablet 768x1024 viewports adapt cleanly and PrefabAssetLibraryPanel clamps height responsively',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: const MediaQuery(
            data: MediaQueryData(size: Size(844, 390)),
            child: Scaffold(
              body: SingleChildScrollView(child: PrefabAssetLibraryPanel()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(PrefabAssetLibraryPanel.title));
      await tester.pumpAndSettle();

      final boxFinder = find.byKey(const Key('prefab-asset-browser-box'));
      expect(boxFinder, findsOneWidget);
      expect(tester.getSize(boxFinder).height, lessThanOrEqualTo(260.0));
      expect(tester.getSize(boxFinder).height, greaterThanOrEqualTo(240.0));
      expect(tester.takeException(), isNull);

      // Tablet 768x1024 medium layout renders without overflow
      tester.view.physicalSize = const Size(768, 1024);
      final session = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        _wrapShell(
          size: const Size(768, 1024),
          session: session,
          drafts: drafts,
          controllers: controllers,
          profile: StudioPlatformUxProfile.resolve(
            kindOverride: StudioPlatformUxKind.macOSDesktop,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: showProfessionalKeymaps adapts width on narrow 390x844 viewport with zero overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      late BuildContext capturedContext;

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: MediaQuery(
            data: const MediaQueryData(size: Size(390, 844)),
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  capturedContext = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // ignore: unawaited_futures
      showProfessionalKeymaps(
        capturedContext,
        session.professional,
        DesktopInteractionPlatform.linux,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pro-keymap-presets')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
