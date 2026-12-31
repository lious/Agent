import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  setUp(() {
    WorkbenchThemeStore.resetForTest();
    PrefabLibraryPreferencesStore.shared.clear();
  });

  tearDown(() {
    WorkbenchThemeStore.resetForTest();
    PrefabLibraryPreferencesStore.shared.clear();
  });

  group('Slice M48: WorkbenchThemeHost, QuickBar & Prefab Dynamic Skin', () {
    testWidgets(
      'T1: WorkbenchThemeStore & WorkbenchThemeHost sync palette across subtrees and resetForTest restores defaults',
      (tester) async {
        EditingBayPalette? observedA;
        EditingBayPalette? observedB;
        EditingBayThemeController? outsideController;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (outerContext) {
                outsideController = WorkbenchThemeHost.maybeControllerOf(
                  outerContext,
                );
                return WorkbenchThemeHost(
                  child: Builder(
                    builder: (innerContext) {
                      final ctrl = WorkbenchThemeHost.controllerOf(innerContext);
                      observedA = EditingBayPalette.of(innerContext);
                      return Column(
                        children: [
                          Builder(
                            builder: (otherContext) {
                              observedB = EditingBayPalette.of(otherContext);
                              return Text(ctrl.skinMode.displayName);
                            },
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),
        );

        expect(outsideController, isNull);
        expect(observedA, isNotNull);
        expect(observedB, isNotNull);
        expect(observedA!.surface, EditingBayTokens.surface);
        expect(observedB!.accent, EditingBayTokens.accent);

        WorkbenchThemeStore.shared.setSkinMode(EditingBaySkinMode.lightStudio);
        WorkbenchThemeStore.shared.setAccentPreset(
          EditingBayAccentPreset.emerald,
        );
        await tester.pump();

        final expectedLightEmerald = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.emerald,
        );
        expect(observedA!.surface, expectedLightEmerald.surface);
        expect(observedB!.surface, expectedLightEmerald.surface);
        expect(observedA!.accent, expectedLightEmerald.accent);
        expect(observedB!.accent, expectedLightEmerald.accent);

        WorkbenchThemeStore.resetForTest();
        await tester.pump();
        expect(WorkbenchThemeStore.shared.isDefault, isTrue);
        expect(observedA!.surface, EditingBayTokens.surface);
        expect(observedB!.accent, EditingBayTokens.accent);
      },
    );

    testWidgets(
      'T2: WorkbenchThemeQuickBar cycles 4 skins, switches 4 accents, toggles inline panel without modal, and exposes semantics',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              home: WorkbenchThemeHost(
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: WorkbenchThemeQuickBar(),
                    ),
                  ),
                ),
              ),
            ),
          );

          expect(find.byKey(WorkbenchThemeQuickBar.quickBarKey), findsOneWidget);
          expect(
            find.byKey(WorkbenchThemeSwitcherPanel.panelKey),
            findsNothing,
          );

          // Live region on status label
          final statusNode = tester.getSemantics(
            find.byKey(WorkbenchThemeQuickBar.statusLabelKey),
          );
          expect(statusNode.flagsCollection.isLiveRegion, isTrue);

          // Cycle all 4 skin modes in order
          final cycleFinder = find.byKey(
            WorkbenchThemeQuickBar.cycleSkinButtonKey,
          );
          expect(
            WorkbenchThemeStore.shared.skinMode,
            EditingBaySkinMode.darkPro,
          );
          await tester.tap(cycleFinder);
          await tester.pump();
          expect(
            WorkbenchThemeStore.shared.skinMode,
            EditingBaySkinMode.lightStudio,
          );
          await tester.tap(cycleFinder);
          await tester.pump();
          expect(
            WorkbenchThemeStore.shared.skinMode,
            EditingBaySkinMode.highContrastDark,
          );
          await tester.tap(cycleFinder);
          await tester.pump();
          expect(
            WorkbenchThemeStore.shared.skinMode,
            EditingBaySkinMode.highContrastLight,
          );
          await tester.tap(cycleFinder);
          await tester.pump();
          expect(
            WorkbenchThemeStore.shared.skinMode,
            EditingBaySkinMode.darkPro,
          );

          // Accent quick buttons & selected semantics
          final amberFinder = find.byKey(
            WorkbenchThemeQuickBar.accentDotKey(EditingBayAccentPreset.amber),
          );
          await tester.tap(amberFinder);
          await tester.pump();
          expect(
            WorkbenchThemeStore.shared.accentPreset,
            EditingBayAccentPreset.amber,
          );
          final amberNode = tester.getSemantics(amberFinder);
          expect(amberNode.flagsCollection.isButton, isTrue);
          expect(amberNode.flagsCollection.isSelected, Tristate.isTrue);

          // Inline expand/collapse of full WorkbenchThemeSwitcherPanel (no dialog)
          final expandFinder = find.byKey(
            WorkbenchThemeQuickBar.expandPanelButtonKey,
          );
          await tester.tap(expandFinder);
          await tester.pump();
          expect(
            find.byKey(WorkbenchThemeSwitcherPanel.panelKey),
            findsOneWidget,
          );
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);

          await tester.tap(expandFinder);
          await tester.pump();
          expect(
            find.byKey(WorkbenchThemeSwitcherPanel.panelKey),
            findsNothing,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: prefab_shell_wiring responds dynamically to WorkbenchThemeHost skins/accents and stays identical under legacy darkPro theme',
      (tester) async {
        const applied = <AppliedPrefab>[
          AppliedPrefab(
            id: 'applied-1',
            assetId: 'lut.warm',
            label: '暖色胶片',
            type: 'lutCube',
          ),
        ];

        // 1) Legacy EditingBayTokens.themeData() keeps exact darkPro surface
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: Column(
                children: [
                  AppliedPrefabStatusBar(items: applied, onRemove: (_) {}),
                  Expanded(
                    child: WorkbenchPrefabMediaPane(
                      onApply: (_) {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        Material paneMaterial = tester.widget<Material>(
          find.byKey(const Key('workbench-prefab-media-pane')),
        );
        expect(paneMaterial.color, const Color(EditingBayTokens.surface));

        // 2) Under WorkbenchThemeHost, switching to lightStudio + coral updates pane & hub live
        await tester.pumpWidget(
          MaterialApp(
            home: WorkbenchThemeHost(
              child: Scaffold(
                body: Column(
                  children: [
                    AppliedPrefabStatusBar(items: applied, onRemove: (_) {}),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: CreationHubTemplateGallery(
                                      compact: true,
                              onUseTemplate: (_) {},
                            ),
                          ),
                          Expanded(
                            child: WorkbenchPrefabMediaPane(
                                      onApply: (_) {},
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        WorkbenchThemeStore.shared.setSkinMode(EditingBaySkinMode.lightStudio);
        WorkbenchThemeStore.shared.setAccentPreset(
          EditingBayAccentPreset.coral,
        );
        await tester.pump();

        final lightCoral = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.coral,
        );
        paneMaterial = tester.widget<Material>(
          find.byKey(const Key('workbench-prefab-media-pane')),
        );
        expect(paneMaterial.color, lightCoral.surfaceColor);

        final hubMaterial = tester.widget<Material>(
          find.descendant(
            of: find.byType(CreationHubTemplateGallery),
            matching: find.byType(Material),
          ).first,
        );
        expect(hubMaterial.color, lightCoral.surfaceColor);

        final selectedChip = tester.widget<ChoiceChip>(
          find.byKey(const Key('workbench-prefab-lane-playCover')),
        );
        expect(selectedChip.selectedColor, lightCoral.accentColor);

        // Switch to highContrastDark + emerald
        WorkbenchThemeStore.shared.setSkinMode(
          EditingBaySkinMode.highContrastDark,
        );
        WorkbenchThemeStore.shared.setAccentPreset(
          EditingBayAccentPreset.emerald,
        );
        await tester.pump();

        final hcEmerald = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.highContrastDark,
          accentPreset: EditingBayAccentPreset.emerald,
        );
        paneMaterial = tester.widget<Material>(
          find.byKey(const Key('workbench-prefab-media-pane')),
        );
        expect(paneMaterial.color, hcEmerald.surfaceColor);
      },
    );

    testWidgets(
      'T4: WorkbenchThemeQuickBar has zero overflow and >=48x48dp touch targets across 3 viewports',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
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
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: WorkbenchThemeQuickBar(initiallyExpanded: true),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          final keysToCheck = <Key>[
            WorkbenchThemeQuickBar.cycleSkinButtonKey,
            WorkbenchThemeQuickBar.expandPanelButtonKey,
            for (final preset in EditingBayAccentPreset.values)
              WorkbenchThemeQuickBar.accentDotKey(preset),
          ];
          for (final key in keysToCheck) {
            final rect = tester.getRect(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height at $size',
            );
          }
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );

    test('T5: static Web-safe, redline, dynamic-token & copy guards', () {
      final switcherCode = File(
        'lib/workbench_theme_switcher_panel.dart',
      ).readAsStringSync();
      final prefabCode = File(
        'lib/prefab_shell_wiring.dart',
      ).readAsStringSync();

      for (final entry in <String, String>{
        'workbench_theme_switcher_panel.dart': switcherCode,
        'prefab_shell_wiring.dart': prefabCode,
      }.entries) {
        final code = entry.value;
        expect(code, isNot(contains('dart:io')), reason: entry.key);
        expect(code, isNot(contains('dart:ffi')), reason: entry.key);
        expect(code, isNot(contains('dart:isolate')), reason: entry.key);
        expect(code, isNot(contains('dart:html')), reason: entry.key);
        expect(
          code,
          isNot(contains('package:flutter/material.dart')),
          reason: entry.key,
        );
        expect(
          code,
          isNot(contains('package:studio_sdk/studio_sdk.dart')),
          reason: entry.key,
        );
        expect(code, isNot(contains('DateTime.now')), reason: entry.key);
        expect(code, isNot(contains('Timer.')), reason: entry.key);
        expect(code, isNot(contains('showDialog')), reason: entry.key);
        expect(code, isNot(contains('AlertDialog')), reason: entry.key);
        expect(code, isNot(contains('SimpleDialog')), reason: entry.key);
        expect(
          code,
          isNot(contains('showModalBottomSheet')),
          reason: entry.key,
        );
        expect(code, isNot(contains('Color(0x')), reason: entry.key);
        expect(code, isNot(contains('剪映式')), reason: entry.key);
      }

      // prefab_shell_wiring.dart must read all UI colors dynamically from EditingBayPalette.of(context)
      expect(prefabCode, contains('EditingBayPalette.of(context)'));
      expect(prefabCode, isNot(contains('Color(EditingBayTokens.')));
    });
  });
}
