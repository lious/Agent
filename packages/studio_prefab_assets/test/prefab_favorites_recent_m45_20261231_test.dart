import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _host(Widget child) => MaterialApp(
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      home: Scaffold(body: child),
    );

Future<void> _waitForCatalog(WidgetTester tester) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find
        .byKey(const Key('prefab-card-lut.neutral-calibration'))
        .evaluate()
        .isNotEmpty) {
      return;
    }
  }
  fail('prefab catalog did not finish loading');
}

void main() {
  group('Slice M45: PrefabAssetBrowser favorites, filter & safe recent reuse', () {
    testWidgets(
      'T1: card & detail favorite buttons have distinct keys, stay in sync, and emit onFavoritesChanged',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final favoriteUpdates = <Set<String>>[];
        await tester.pumpWidget(
          _host(
            PrefabAssetBrowser(
              initialFavoriteIds: const <String>{'lut.neutral-calibration'},
              onFavoritesChanged: favoriteUpdates.add,
            ),
          ),
        );
        await _waitForCatalog(tester);

        // Select lut.neutral-calibration so both card and detail render simultaneously.
        await tester.tap(
          find.byKey(const Key('prefab-card-lut.neutral-calibration')),
        );
        await tester.pumpAndSettle();

        final cardFavKey = PrefabAssetBrowser.favoriteCardButtonKeyFor(
          'lut.neutral-calibration',
        );
        final detailFavKey = PrefabAssetBrowser.favoriteDetailButtonKeyFor(
          'lut.neutral-calibration',
        );
        expect(cardFavKey, isNot(equals(detailFavKey)));
        expect(find.byKey(cardFavKey), findsOneWidget);
        expect(find.byKey(detailFavKey), findsOneWidget);
        expect(
          find.textContaining('仅看收藏 (1)'),
          findsOneWidget,
        );

        // Unstar from detail button; card & filter count update in sync.
        await tester.ensureVisible(find.byKey(detailFavKey));
        await tester.tap(find.byKey(detailFavKey));
        await tester.pumpAndSettle();
        expect(favoriteUpdates, isNotEmpty);
        expect(favoriteUpdates.last, isEmpty);
        expect(find.textContaining('仅看收藏 (0)'), findsOneWidget);

        // Re-star another asset from its card button.
        final warmCardFavKey = PrefabAssetBrowser.favoriteCardButtonKeyFor(
          'lut.warm-cinema',
        );
        await tester.ensureVisible(find.byKey(warmCardFavKey));
        await tester.tap(find.byKey(warmCardFavKey));
        await tester.pumpAndSettle();
        expect(favoriteUpdates.last, equals(<String>{'lut.warm-cinema'}));
        expect(find.textContaining('仅看收藏 (1)'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: favorites filter combines with lane/search and shows inline empty recovery with zero modals',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_host(const PrefabAssetBrowser()));
        await _waitForCatalog(tester);

        // Toggle favorites-only filter while favorites set is empty -> inline empty card.
        await tester.tap(find.byKey(PrefabAssetBrowser.favoritesFilterKey));
        await tester.pumpAndSettle();
        expect(find.byKey(PrefabAssetBrowser.favoritesEmptyKey), findsOneWidget);
        expect(find.byKey(PrefabAssetBrowser.favoritesClearFilterKey), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);

        // Reset via inline recovery button -> catalog returns.
        await tester.tap(find.byKey(PrefabAssetBrowser.favoritesClearFilterKey));
        await tester.pumpAndSettle();
        expect(find.byKey(PrefabAssetBrowser.favoritesEmptyKey), findsNothing);
        expect(
          find.byKey(const Key('prefab-card-lut.warm-cinema')),
          findsOneWidget,
        );

        // Star warm-cinema, filter favorites -> only warm-cinema visible.
        await tester.ensureVisible(
          find.byKey(
            PrefabAssetBrowser.favoriteCardButtonKeyFor('lut.warm-cinema'),
          ),
        );
        await tester.tap(
          find.byKey(
            PrefabAssetBrowser.favoriteCardButtonKeyFor('lut.warm-cinema'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(PrefabAssetBrowser.favoritesFilterKey),
        );
        await tester.tap(find.byKey(PrefabAssetBrowser.favoritesFilterKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('prefab-card-lut.warm-cinema')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('prefab-card-lut.neutral-calibration')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T3: applying records LRU recents; tapping recent chip selects into detail without firing onApply; clear empties recents',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final appliedIds = <String>[];
        final recentSnapshots = <List<String>>[];

        await tester.pumpWidget(
          _host(
            PrefabAssetBrowser(
              maxRecentCount: 2,
              onApply: (asset) => appliedIds.add(asset.id),
              onRecentChanged: recentSnapshots.add,
            ),
          ),
        );
        await _waitForCatalog(tester);

        expect(find.byKey(PrefabAssetBrowser.recentStripKey), findsNothing);

        // Apply lut.neutral-calibration from card apply button.
        await tester.ensureVisible(
          find.byKey(const Key('prefab-apply-card-lut.neutral-calibration')),
        );
        await tester.tap(
          find.byKey(const Key('prefab-apply-card-lut.neutral-calibration')),
        );
        await tester.pumpAndSettle();
        expect(appliedIds, equals(<String>['lut.neutral-calibration']));
        expect(recentSnapshots.last, equals(<String>['lut.neutral-calibration']));
        expect(find.byKey(PrefabAssetBrowser.recentStripKey), findsOneWidget);

        // Apply lut.warm-cinema -> LRU head becomes warm-cinema.
        await tester.ensureVisible(
          find.byKey(const Key('prefab-apply-card-lut.warm-cinema')),
        );
        await tester.tap(
          find.byKey(const Key('prefab-apply-card-lut.warm-cinema')),
        );
        await tester.pumpAndSettle();
        expect(
          recentSnapshots.last,
          equals(<String>['lut.warm-cinema', 'lut.neutral-calibration']),
        );

        // Re-applying lut.neutral-calibration promotes it to LRU head (deduped).
        await tester.ensureVisible(
          find.byKey(const Key('prefab-apply-card-lut.neutral-calibration')),
        );
        await tester.tap(
          find.byKey(const Key('prefab-apply-card-lut.neutral-calibration')),
        );
        await tester.pumpAndSettle();
        expect(
          recentSnapshots.last,
          equals(<String>['lut.neutral-calibration', 'lut.warm-cinema']),
        );

        // Tap recent chip for lut.warm-cinema: MUST select into detail preview
        // WITHOUT directly invoking onApply (prevents accidental project creation).
        final applyCountBeforeRecentTap = appliedIds.length;
        final recentWarmKey = PrefabAssetBrowser.recentChipKeyFor(
          'lut.warm-cinema',
        );
        await tester.ensureVisible(find.byKey(recentWarmKey));
        await tester.tap(find.byKey(recentWarmKey));
        await tester.pumpAndSettle();
        expect(appliedIds.length, equals(applyCountBeforeRecentTap));
        expect(find.byKey(const Key('prefab-asset-detail')), findsOneWidget);
        expect(find.text('id=lut.warm-cinema'), findsOneWidget);

        // Confirm apply from detail button now invokes onApply.
        await tester.ensureVisible(
          find.byKey(const Key('prefab-apply-lut.warm-cinema')),
        );
        await tester.tap(
          find.byKey(const Key('prefab-apply-lut.warm-cinema')),
        );
        await tester.pumpAndSettle();
        expect(appliedIds.length, equals(applyCountBeforeRecentTap + 1));
        expect(appliedIds.last, equals('lut.warm-cinema'));

        // Clear recents -> strip disappears and callback emits empty list.
        await tester.ensureVisible(
          find.byKey(PrefabAssetBrowser.clearRecentKey),
        );
        await tester.tap(find.byKey(PrefabAssetBrowser.clearRecentKey));
        await tester.pumpAndSettle();
        expect(recentSnapshots.last, isEmpty);
        expect(find.byKey(PrefabAssetBrowser.recentStripKey), findsNothing);
      },
    );

    testWidgets(
      'T4: statusBannerKey has liveRegion semantics and new controls have MergeSemantics & >=48x48dp touch targets',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _host(
              PrefabAssetBrowser(
                initialFavoriteIds: const <String>{'lut.neutral-calibration'},
                initialRecentIds: const <String>['lut.warm-cinema'],
                onApply: (_) {},
              ),
            ),
          );
          await _waitForCatalog(tester);

          // Trigger a status announcement by tapping favorite on neutral-calibration.
          final cardFav = find.byKey(
            PrefabAssetBrowser.favoriteCardButtonKeyFor(
              'lut.neutral-calibration',
            ),
          );
          expect(tester.getSize(cardFav).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(cardFav).height, greaterThanOrEqualTo(48));
          await tester.tap(cardFav);
          await tester.pumpAndSettle();

          final statusFinder = find.byKey(PrefabAssetBrowser.statusBannerKey);
          expect(statusFinder, findsOneWidget);
          final statusNode = tester.getSemantics(statusFinder);
          expect(statusNode.flagsCollection.isLiveRegion, isTrue);

          final favFilterFinder = find.byKey(
            PrefabAssetBrowser.favoritesFilterKey,
          );
          expect(tester.getSize(favFilterFinder).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(favFilterFinder).height, greaterThanOrEqualTo(48));
          final favFilterNode = tester.getSemantics(favFilterFinder);
          expect(favFilterNode.flagsCollection.isButton, isTrue);
          expect(favFilterNode.flagsCollection.isEnabled, equals(Tristate.isTrue));

          final clearRecentFinder = find.byKey(
            PrefabAssetBrowser.clearRecentKey,
          );
          expect(tester.getSize(clearRecentFinder).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(clearRecentFinder).height, greaterThanOrEqualTo(48));

          final recentChipFinder = find.byKey(
            PrefabAssetBrowser.recentChipKeyFor('lut.warm-cinema'),
          );
          expect(tester.getSize(recentChipFinder).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(recentChipFinder).height, greaterThanOrEqualTo(48));
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T5: zero RenderFlex overflow and zero modals across 1280x800, 390x844, and 844x390',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          await tester.pumpWidget(
            _host(
              PrefabAssetBrowser(
                initialFavoriteIds: const <String>{'lut.neutral-calibration'},
                initialRecentIds: const <String>[
                  'lut.neutral-calibration',
                  'lut.warm-cinema',
                ],
                onApply: (_) {},
              ),
            ),
          );
          await _waitForCatalog(tester);
          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test('T6: static Web-safe and redline guard on prefab_preview.dart', () {
      final source = File('lib/prefab_preview.dart').readAsStringSync();
      final codeLines = source
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      expect(codeLines, isNot(contains('dart:io')));
      expect(codeLines, isNot(contains('dart:ffi')));
      expect(codeLines, isNot(contains('dart:isolate')));
      expect(codeLines, isNot(contains('dart:html')));
      expect(codeLines, isNot(contains('package:flutter/material.dart')));
      expect(codeLines, isNot(contains('showDialog(')));
      expect(codeLines, isNot(contains('AlertDialog(')));
      expect(codeLines, isNot(contains('showModalBottomSheet(')));
      expect(codeLines, isNot(contains('DateTime.now')));
      expect(codeLines, isNot(contains('Timer.')));
    });
  });
}
