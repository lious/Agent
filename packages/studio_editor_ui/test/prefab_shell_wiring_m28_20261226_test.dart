import 'dart:ui' show Tristate;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Future<void> _pumpFramed(
  WidgetTester tester,
  Widget child, {
  Size surfaceSize = const Size(1280, 800),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(body: child),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M28: prefab_shell_wiring dark bay & >=48dp touch polish', () {
    testWidgets(
      'T1: dark editing bay Material(surface, antiAlias) + legacy keys + active lane badge',
      (tester) async {
        await _pumpFramed(
          tester,
          SizedBox(
            width: 420,
            height: 680,
            child: CreationHubTemplateGallery(onUseTemplate: (_) {}),
          ),
        );

        final hubMaterial = tester.widget<Material>(
          find.ancestor(
            of: find.byKey(const Key('creation-hub-templates-title')),
            matching: find.byType(Material),
          ).first,
        );
        expect(hubMaterial.color, const Color(EditingBayTokens.surface));
        expect(hubMaterial.clipBehavior, Clip.antiAlias);
        expect(
          find.byKey(const Key('creation-hub-templates-gallery')),
          findsOneWidget,
        );

        await _pumpFramed(
          tester,
          SizedBox(
            width: 420,
            height: 680,
            child: WorkbenchPrefabMediaPane(onApply: (_) {}),
          ),
        );

        final paneMaterial = tester.widget<Material>(
          find.byKey(const Key('workbench-prefab-media-pane')),
        );
        expect(paneMaterial.color, const Color(EditingBayTokens.surface));
        expect(paneMaterial.clipBehavior, Clip.antiAlias);
        expect(
          find.byKey(const Key('workbench-media-library-title')),
          findsOneWidget,
        );

        final badgeFinder = find.byKey(
          const Key('workbench-prefab-active-lane-badge'),
        );
        expect(badgeFinder, findsOneWidget);
        expect(
          find.descendant(of: badgeFinder, matching: find.textContaining('模板')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('workbench-prefab-lane-lutCube')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: badgeFinder, matching: find.textContaining('滤镜')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: 9 CapCut lane chips satisfy >=48x48dp, Semantics(button, selected) & accent highlight',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await _pumpFramed(
            tester,
            SizedBox(
              width: 960,
              height: 680,
              child: WorkbenchPrefabMediaPane(onApply: (_) {}),
            ),
          );

          const laneKeys = <String>[
            'workbench-prefab-lane-lutCube',
            'workbench-prefab-lane-sticker',
            'workbench-prefab-lane-captionStyle',
            'workbench-prefab-lane-transitionPreset',
            'workbench-prefab-lane-playCover',
            'workbench-prefab-lane-looks',
            'workbench-prefab-lane-scenes',
            'workbench-prefab-lane-props',
            'workbench-prefab-lane-all',
          ];

          for (final keyName in laneKeys) {
            final finder = find.byKey(Key(keyName));
            expect(finder, findsOneWidget);
            final size = tester.getSize(finder);
            expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }

          final selectedChip = tester.widget<ChoiceChip>(
            find.byKey(const Key('workbench-prefab-lane-playCover')),
          );
          expect(selectedChip.selected, isTrue);
          expect(
            selectedChip.selectedColor,
            const Color(EditingBayTokens.accent),
          );

          final stickerFinder = find.byKey(
            const Key('workbench-prefab-lane-sticker'),
          );
          await tester.tap(stickerFinder);
          await tester.pumpAndSettle();

          final stickerChip = tester.widget<ChoiceChip>(stickerFinder);
          expect(stickerChip.selected, isTrue);
          final stickerSem = tester.getSemantics(stickerFinder);
          expect(
            stickerSem.getSemanticsData().flagsCollection.isButton,
            isTrue,
          );
          expect(
            stickerSem.getSemanticsData().flagsCollection.isSelected,
            Tristate.isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: AppliedPrefabStatusBar dark surfaceRaised, count badge, >=48dp & inline remove',
      (tester) async {
        final removed = <String>[];
        await _pumpFramed(
          tester,
          AppliedPrefabStatusBar(items: const [], onRemove: removed.add),
        );
        expect(find.byKey(const Key('workbench-applied-prefabs')), findsNothing);

        const items = <AppliedPrefab>[
          AppliedPrefab(
            id: 'ap-1',
            assetId: 'lut-warm-01',
            label: '暖阳胶片',
            type: 'lutCube',
          ),
          AppliedPrefab(
            id: 'ap-2',
            assetId: 'sticker-spark-01',
            label: '星光贴纸',
            type: 'sticker',
          ),
        ];

        await _pumpFramed(
          tester,
          AppliedPrefabStatusBar(items: items, onRemove: removed.add),
        );

        final countBadge = find.byKey(
          const Key('workbench-applied-prefabs-count-badge'),
        );
        expect(countBadge, findsOneWidget);
        expect(
          find.descendant(
            of: countBadge,
            matching: find.textContaining('已应用 2 项'),
          ),
          findsOneWidget,
        );

        final barMaterial = tester.widget<Material>(
          find.ancestor(
            of: find.byKey(const Key('workbench-applied-prefabs')),
            matching: find.byType(Material),
          ).first,
        );
        expect(
          barMaterial.color,
          const Color(EditingBayTokens.surfaceRaised),
        );
        expect(barMaterial.clipBehavior, Clip.antiAlias);

        final chipFinder = find.byKey(const Key('workbench-applied-ap-1'));
        expect(chipFinder, findsOneWidget);
        expect(
          tester.getSize(chipFinder).height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
        );

        final deleteIcon = find.descendant(
          of: chipFinder,
          matching: find.byType(Icon),
        );
        await tester.tap(deleteIcon);
        await tester.pumpAndSettle();
        expect(removed, ['ap-1']);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 240dp narrow, 390x844, 844x390, 1280x800 & compact heights',
      (tester) async {
        const items = <AppliedPrefab>[
          AppliedPrefab(
            id: 'ap-1',
            assetId: 'lut-warm-01',
            label: '暖阳胶片 LUT 预设',
            type: 'lutCube',
          ),
        ];
        const viewports = <Size>[
          Size(240, 480),
          Size(390, 844),
          Size(844, 390),
          Size(1280, 800),
        ];
        for (final size in viewports) {
          await _pumpFramed(
            tester,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppliedPrefabStatusBar(items: items, onRemove: (_) {}),
                Expanded(child: WorkbenchPrefabMediaPane(onApply: (_) {})),
              ],
            ),
            surfaceSize: size,
          );
          expect(tester.takeException(), isNull);
        }

        // Compact heights (32dp hides title & lanes; 60dp shows title only).
        for (final h in <double>[32, 60]) {
          await _pumpFramed(
            tester,
            SizedBox(
              width: 300,
              height: h,
              child: WorkbenchPrefabMediaPane(onApply: (_) {}),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('T5: static Web-safe, EditingBayTokens & zero-modal redline guard', () {
      final src = File('lib/prefab_shell_wiring.dart').readAsStringSync();
      expect(src, contains('workbench_editing_bay_theme.dart'));
      expect(src, contains('EditingBayTokens'));
      for (final forbidden in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_sdk/studio_sdk.dart',
        'package:flutter/material.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(
          src.contains(forbidden),
          isFalse,
          reason: 'Forbidden token found in lib/prefab_shell_wiring.dart: $forbidden',
        );
      }
    });
  });
}
