import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/prefab_asset_library_panel.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _host() => const MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(child: PrefabAssetLibraryPanel()),
  ),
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
  testWidgets('workbench panel expands to the prefab browser and honesty badge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_host());
    await tester.tap(find.byKey(PrefabAssetLibraryPanel.panelKey));
    await tester.pumpAndSettle();
    await _waitForCatalog(tester);
    expect(find.text(PrefabAssetLibraryPanel.title), findsOneWidget);
    expect(find.byKey(PrefabAssetBrowser.honestyKey), findsOneWidget);
    expect(find.text(PrefabAssetBrowser.honestyCopy), findsOneWidget);
    expect(find.byKey(const Key('prefab-card-lut.neutral-calibration')), findsOneWidget);
    expect(find.byType(PrefabAssetBrowser), findsOneWidget);
  });

  testWidgets('panel can preview a packed sticker thumbnail from AssetBundle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_host());
    await tester.tap(find.byKey(PrefabAssetLibraryPanel.panelKey));
    await tester.pumpAndSettle();
    await _waitForCatalog(tester);
    await tester.tap(find.byKey(const Key('prefab-category-sticker')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('prefab-search-field')), 'star burst');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-thumb-sticker.star')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('prefab-card-sticker.star')));
    await tester.tap(find.byKey(const Key('prefab-card-sticker.star')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-detail-license')), findsOneWidget);
    expect(find.byKey(const Key('prefab-detail-sha256')), findsOneWidget);
  });
}
