import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _host(Widget child) => MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(body: child),
    );

Future<void> _waitForCatalog(WidgetTester tester, Key targetKey) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byKey(targetKey).evaluate().isNotEmpty) {
      return;
    }
  }
  fail('prefab catalog did not render $targetKey in time');
}

void main() {
  group('Slice M46: PrefabLibraryPreferencesStore dual-host wiring', () {
    test(
      'T1: store deduplicates, clamps recents, notifies listeners, and round-trips deterministic JSON',
      () {
        final store = PrefabLibraryPreferencesStore(maxRecentCount: 2);
        var notifications = 0;
        store.addListener(() => notifications++);

        store.updateFavorites(<String>{'lut.warm-cinema', ''});
        expect(store.favoriteIds, equals(<String>{'lut.warm-cinema'}));
        expect(notifications, equals(1));

        // Identical update is a no-op (no redundant notification).
        store.updateFavorites(<String>{'lut.warm-cinema'});
        expect(notifications, equals(1));

        store.updateRecents(<String>[
          'lut.warm-cinema',
          'lut.neutral-calibration',
          'lut.warm-cinema',
          'cover.neon-vibe',
        ]);
        expect(
          store.recentIds,
          equals(<String>['lut.warm-cinema', 'lut.neutral-calibration']),
        );
        expect(notifications, equals(2));

        final json = store.toJson();
        final restored = PrefabLibraryPreferencesStore(maxRecentCount: 2);
        restored.applyJson(json);
        expect(restored.favoriteIds, equals(store.favoriteIds));
        expect(restored.recentIds, equals(store.recentIds));

        store.clear();
        expect(store.favoriteIds, isEmpty);
        expect(store.recentIds, isEmpty);
        expect(notifications, equals(3));
      },
    );

    testWidgets(
      'T2: WorkbenchPrefabMediaPane preserves favorites & recents across unmount/remount',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final prefs = PrefabLibraryPreferencesStore();
        final applied = <String>[];

        await tester.pumpWidget(
          _host(
            WorkbenchPrefabMediaPane(
              preferences: prefs,
              onApply: (asset) => applied.add(asset.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to 滤镜 lane so lut.warm-cinema is visible.
        await tester.tap(find.byKey(const Key('workbench-prefab-lane-lutCube')));
        await _waitForCatalog(
          tester,
          const Key('prefab-card-lut.warm-cinema'),
        );

        final favKey = PrefabAssetBrowser.favoriteCardButtonKeyFor(
          'lut.warm-cinema',
        );
        await tester.ensureVisible(find.byKey(favKey));
        await tester.tap(find.byKey(favKey));
        await tester.pumpAndSettle();

        final applyKey = const Key('prefab-apply-card-lut.warm-cinema');
        await tester.ensureVisible(find.byKey(applyKey));
        await tester.tap(find.byKey(applyKey));
        await tester.pumpAndSettle();

        expect(prefs.favoriteIds, contains('lut.warm-cinema'));
        expect(prefs.recentIds, contains('lut.warm-cinema'));
        expect(applied, equals(<String>['lut.warm-cinema']));

        // Close (unmount) the pane completely.
        await tester.pumpWidget(_host(const SizedBox.shrink()));
        await tester.pumpAndSettle();

        // Reopen (remount) a fresh WorkbenchPrefabMediaPane with the same store.
        await tester.pumpWidget(
          _host(
            WorkbenchPrefabMediaPane(
              preferences: prefs,
              onApply: (asset) => applied.add(asset.id),
            ),
          ),
        );
        await _waitForCatalog(tester, PrefabAssetBrowser.recentStripKey);

        expect(find.textContaining('仅看收藏 (1)'), findsOneWidget);
        expect(
          find.byKey(PrefabAssetBrowser.recentChipKeyFor('lut.warm-cinema')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: WorkbenchPrefabMediaPane & CreationHubTemplateGallery share live state when mounted together',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final prefs = PrefabLibraryPreferencesStore();

        await tester.pumpWidget(
          _host(
            Row(
              children: [
                Expanded(
                  child: WorkbenchPrefabMediaPane(
                    preferences: prefs,
                    onApply: (_) {},
                  ),
                ),
                Expanded(
                  child: CreationHubTemplateGallery(
                    preferences: prefs,
                    onUseTemplate: (_) {},
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch workbench pane to 滤镜 lane and star lut.warm-cinema.
        await tester.tap(find.byKey(const Key('workbench-prefab-lane-lutCube')));
        await _waitForCatalog(
          tester,
          const Key('prefab-card-lut.warm-cinema'),
        );

        final favFinder = find.descendant(
          of: find.byKey(const Key('workbench-prefab-media-pane')),
          matching: find.byKey(
            PrefabAssetBrowser.favoriteCardButtonKeyFor('lut.warm-cinema'),
          ),
        );
        await tester.ensureVisible(favFinder);
        await tester.tap(favFinder);
        await tester.pumpAndSettle();

        // Both hosts reflect 仅看收藏 (1) immediately via didUpdateWidget sync.
        expect(find.textContaining('仅看收藏 (1)'), findsNWidgets(2));
      },
    );

    testWidgets(
      'T4: tapping synced recent chip in CreationHubTemplateGallery previews without triggering onUseTemplate',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final prefs = PrefabLibraryPreferencesStore()
          ..updateRecents(<String>['lut.warm-cinema']);
        var createdCount = 0;

        await tester.pumpWidget(
          _host(
            CreationHubTemplateGallery(
              preferences: prefs,
              onUseTemplate: (_) => createdCount++,
            ),
          ),
        );
        await _waitForCatalog(
          tester,
          PrefabAssetBrowser.recentChipKeyFor('lut.warm-cinema'),
        );

        await tester.tap(
          find.byKey(PrefabAssetBrowser.recentChipKeyFor('lut.warm-cinema')),
        );
        await tester.pumpAndSettle();

        // Must NOT create a new project directly; only selects into detail preview.
        expect(createdCount, equals(0));
        expect(find.byKey(const Key('prefab-asset-detail')), findsOneWidget);
        expect(find.text('id=lut.warm-cinema'), findsOneWidget);
      },
    );

    testWidgets(
      'T5: zero overflow across 3 viewports, zero modals, and static Web-safe redline guard',
      (tester) async {
        final prefs = PrefabLibraryPreferencesStore()
          ..updateFavorites(<String>{'lut.warm-cinema'})
          ..updateRecents(<String>['lut.warm-cinema']);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          await tester.pumpWidget(
            _host(
              CreationHubTemplateGallery(
                preferences: prefs,
                compact: size.width < 600,
                onUseTemplate: (_) {},
              ),
            ),
          );
          await _waitForCatalog(
            tester,
            PrefabAssetBrowser.recentChipKeyFor('lut.warm-cinema'),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();

        final src = File('lib/prefab_shell_wiring.dart').readAsStringSync();
        final code = src
            .split('\n')
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');
        expect(code, isNot(contains('dart:io')));
        expect(code, isNot(contains('dart:ffi')));
        expect(code, isNot(contains('dart:isolate')));
        expect(code, isNot(contains('dart:html')));
        expect(code, isNot(contains('package:flutter/material.dart')));
        expect(code, isNot(contains('DateTime.now')));
        expect(code, isNot(contains('Timer.')));
        expect(code, isNot(contains('Color(0x')));
        expect(code, isNot(contains('showDialog(')));
      },
    );
  });
}
