import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compact_workbench_drawer.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_hub.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

void main() {
  setUp(() {
    WorkbenchThemeStore.resetForTest();
  });

  tearDown(() {
    WorkbenchThemeStore.resetForTest();
  });

  group('Slice M49: App Shell Theme Host & QuickBar Wiring', () {
    testWidgets(
      'T1: StudioDesktopShellApp mounts WorkbenchThemeHost at root and updates MaterialApp theme live',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final customController = EditingBayThemeController();
        addTearDown(customController.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialWidth: 1280,
            themeController: customController,
          ),
        );
        await tester.pump();

        final ctx = tester.element(find.byKey(CreationHubScreen.screenKey));
        expect(WorkbenchThemeHost.maybeControllerOf(ctx), same(customController));
        expect(
          EditingBayPalette.of(ctx).surface,
          EditingBayTokens.surface,
        );

        customController.setSkinMode(EditingBaySkinMode.lightStudio);
        customController.setAccentPreset(EditingBayAccentPreset.emerald);
        await tester.pumpAndSettle();

        final expected = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.emerald,
        );
        final updatedCtx = tester.element(
          find.byKey(CreationHubScreen.screenKey),
        );
        expect(EditingBayPalette.of(updatedCtx).surface, expected.surface);
        expect(EditingBayPalette.of(updatedCtx).accent, expected.accent);
      },
    );

    testWidgets(
      'T2: CreationHubScreen top bar toggles inline WorkbenchThemeQuickBar and switches skin/accent without modal',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            const StudioDesktopShellApp(
              initialRoute: StudioDesktopRoute.hub,
              initialWidth: 1280,
            ),
          );
          await tester.pump();

          final toggleFinder = find.byKey(CreationHubScreen.themeToggleKey);
          expect(toggleFinder, findsOneWidget);
          expect(find.byKey(WorkbenchThemeQuickBar.quickBarKey), findsNothing);

          final rect = tester.getRect(toggleFinder);
          expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(rect.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

          await tester.tap(toggleFinder);
          await tester.pump();
          expect(find.byKey(WorkbenchThemeQuickBar.quickBarKey), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);

          final toggleSemantics = tester.getSemantics(toggleFinder);
          expect(toggleSemantics.flagsCollection.isButton, isTrue);
          expect(toggleSemantics.flagsCollection.isSelected, Tristate.isTrue);

          await tester.tap(
            find.byKey(WorkbenchThemeQuickBar.cycleSkinButtonKey),
          );
          await tester.pump();
          expect(
            WorkbenchThemeStore.shared.skinMode,
            EditingBaySkinMode.lightStudio,
          );

          await tester.tap(
            find.byKey(
              WorkbenchThemeQuickBar.accentDotKey(
                EditingBayAccentPreset.emerald,
              ),
            ),
          );
          await tester.pump();
          expect(
            WorkbenchThemeStore.shared.accentPreset,
            EditingBayAccentPreset.emerald,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: DesktopWorkbenchShell top bar toggles inline WorkbenchThemeQuickBar and updates skin live without disrupting session',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final drafts = CreationDraftsController();
        final session = DesktopWorkbenchSession();
        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            drafts: drafts,
            session: session,
          ),
        );
        await tester.pump();

        final toggleFinder = find.byKey(DesktopWorkbenchShell.themeToggleKey);
        expect(toggleFinder, findsOneWidget);
        expect(find.byKey(WorkbenchThemeQuickBar.quickBarKey), findsNothing);

        final rect = tester.getRect(toggleFinder);
        expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(rect.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        await tester.tap(toggleFinder);
        await tester.pump();
        expect(find.byKey(WorkbenchThemeQuickBar.quickBarKey), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);

        await tester.tap(find.byKey(WorkbenchThemeQuickBar.cycleSkinButtonKey));
        await tester.pump();
        await tester.tap(find.byKey(WorkbenchThemeQuickBar.cycleSkinButtonKey));
        await tester.pump();
        await tester.tap(
          find.byKey(
            WorkbenchThemeQuickBar.accentDotKey(EditingBayAccentPreset.amber),
          ),
        );
        await tester.pump();

        expect(
          WorkbenchThemeStore.shared.skinMode,
          EditingBaySkinMode.highContrastDark,
        );
        expect(
          WorkbenchThemeStore.shared.accentPreset,
          EditingBayAccentPreset.amber,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: CompactInspectorDrawer exposes inline theme toggle with >=48x48dp target and zero overflow across 3 viewports',
      (tester) async {
        const viewports = <Size>[
          Size(390, 844),
          Size(844, 390),
          Size(1280, 800),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: WorkbenchThemeHost(
                child: Scaffold(
                  body: Stack(
                    children: [
                      CompactInspectorDrawer(
                        key: ValueKey<Size>(size),
                        maxHeight: size.height,
                        landscapeCompact:
                            size.width > size.height && size.height <= 480,
                        onClose: () {},
                        child: const Center(child: Text('检查器内容')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          final toggleFinder = find.byKey(
            CompactInspectorDrawer.themeToggleKey,
          );
          expect(toggleFinder, findsOneWidget);
          final rect = tester.getRect(toggleFinder);
          expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(rect.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

          await tester.tap(toggleFinder);
          await tester.pump();
          expect(find.byKey(WorkbenchThemeQuickBar.quickBarKey), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('T5: static Web-safe, zero-modal & copy guard on all 4 shell files', () {
      for (final rel in const <String>[
        'lib/studio_desktop_shell_app.dart',
        'lib/creation_hub.dart',
        'lib/desktop_workbench_shell.dart',
        'lib/compact_workbench_drawer.dart',
      ]) {
        final code = File(rel).readAsStringSync();
        expect(code, isNot(contains('dart:ffi')), reason: rel);
        expect(code, isNot(contains('dart:isolate')), reason: rel);
        expect(code, isNot(contains('dart:html')), reason: rel);
        expect(
          code,
          isNot(contains('package:flutter/material.dart')),
          reason: rel,
        );
        expect(code, isNot(contains('showDialog')), reason: rel);
        expect(code, isNot(contains('AlertDialog')), reason: rel);
        expect(code, isNot(contains('showModalBottomSheet')), reason: rel);
        expect(code, isNot(contains('剪映式')), reason: rel);
        for (final staticColorToken in const <String>[
          'EditingBayTokens.canvas',
          'EditingBayTokens.surface',
          'EditingBayTokens.surfaceRaised',
          'EditingBayTokens.hairline',
          'EditingBayTokens.accent',
          'EditingBayTokens.onAccent',
          'EditingBayTokens.textPrimary',
          'EditingBayTokens.textSecondary',
          'EditingBayTokens.statusError',
        ]) {
          expect(
            code,
            isNot(contains(staticColorToken)),
            reason: '$rel must read $staticColorToken dynamically via EditingBayPalette.of(context)',
          );
        }
      }
    });

    testWidgets(
      'T6: lightStudio and highContrastLight update draft card, smart captions rail & compact bottom bar surfaces with WCAG contrast',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final mode in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          final expected = EditingBayPalette.resolve(
            skinMode: mode,
            accentPreset: const EditingBayThemePreferences().accentPreset,
          );
          final minRatio = mode == EditingBaySkinMode.highContrastLight
              ? 7.0
              : 4.5;

          final controller = EditingBayThemeController(
            initial: EditingBayThemePreferences(skinMode: mode),
          );
          addTearDown(controller.dispose);
          final drafts = CreationDraftsController();

          // 1. Creation Hub draft card surface & contrast
          await tester.pumpWidget(
            StudioDesktopShellApp(
              key: ValueKey<String>('m49-r3-hub-${mode.name}'),
              initialRoute: StudioDesktopRoute.hub,
              initialWidth: 1280,
              drafts: drafts,
              themeController: controller,
            ),
          );
          await tester.pump();

          final draftCardFinder = find.byKey(
            CreationHubScreen.draftCardKey(drafts.drafts.first.id),
          );
          expect(draftCardFinder, findsOneWidget);
          final draftCardMaterial = tester.widget<Material>(draftCardFinder);
          expect(
            draftCardMaterial.color,
            expected.surfaceColor,
            reason: 'draft card surface must track $mode',
          );
          expect(
            WorkbenchVisualAuditor.contrastRatio(
              expected.textPrimary,
              draftCardMaterial.color!.toARGB32(),
            ),
            greaterThanOrEqualTo(minRatio),
            reason: 'draft card text contrast must pass WCAG for $mode',
          );

          // 2. Desktop workbench smart captions rail surface & contrast
          final session = DesktopWorkbenchSession();
          session.rightRail = WorkbenchRightRailKind.smartCaptions;
          await tester.pumpWidget(
            StudioDesktopShellApp(
              key: ValueKey<String>('m49-r3-wb-${mode.name}'),
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: 1280,
              drafts: drafts,
              session: session,
              themeController: controller,
            ),
          );
          await tester.pump();

          final captionsRailFinder = find.byKey(
            const Key('shell-smart-captions-rail'),
          );
          expect(captionsRailFinder, findsOneWidget);
          final captionsRailMaterial = tester.widget<Material>(
            captionsRailFinder,
          );
          expect(
            captionsRailMaterial.color,
            expected.surfaceColor,
            reason: 'smart captions rail surface must track $mode',
          );
          expect(
            WorkbenchVisualAuditor.contrastRatio(
              expected.textPrimary,
              captionsRailMaterial.color!.toARGB32(),
            ),
            greaterThanOrEqualTo(minRatio),
            reason: 'smart captions rail text contrast must pass WCAG for $mode',
          );

          // 3. Compact bottom toolbar surface & contrast
          await tester.pumpWidget(
            WorkbenchThemeHost(
              controller: controller,
              child: Builder(
                builder: (ctx) => MaterialApp(
                  theme: controller.themeData,
                  home: Scaffold(
                    body: CompactWorkbenchBottomBar(
                      inspectorOpen: false,
                      onToggleInspector: () {},
                      onOpenExport: () {},
                      onOpenSettings: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          final bottomBarMaterial = tester.widget<Material>(
            find
                .ancestor(
                  of: find.byKey(const Key('compact-workbench-bottom-bar')),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(
            bottomBarMaterial.color,
            expected.surfaceRaisedColor,
            reason: 'compact bottom bar surface must track $mode',
          );
          expect(
            WorkbenchVisualAuditor.contrastRatio(
              expected.textPrimary,
              bottomBarMaterial.color!.toARGB32(),
            ),
            greaterThanOrEqualTo(minRatio),
            reason: 'compact bottom bar text contrast must pass WCAG for $mode',
          );
        }
      },
    );
  });
}
