import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(body: child),
);

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(const PrefabAssetBrowser()));
  await _waitForCatalog(tester);
}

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
  testWidgets('browser search and subcategory chips narrow the expanded catalog', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('prefab-search-field')), findsOneWidget);
    expect(find.byKey(const Key('prefab-asset-count')), findsOneWidget);
    expect(find.byKey(const Key('prefab-license-badge')), findsOneWidget);
    expect(find.textContaining('CC0-1.0'), findsWidgets);
    expect(find.textContaining('original procedural'), findsWidgets);

    await tester.tap(find.byKey(const Key('prefab-category-lutCube')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-subcategory-row')), findsOneWidget);
    expect(find.byKey(const Key('prefab-subcategory-cyberNight')), findsOneWidget);
    await tester.tap(find.byKey(const Key('prefab-subcategory-cyberNight')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-card-lut.cyber-night-neon')), findsOneWidget);
    expect(find.byKey(const Key('prefab-card-lut.neutral-calibration')), findsNothing);

    await tester.enterText(find.byKey(const Key('prefab-search-field')), 'sodium');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-card-lut.cyber-night-sodium')), findsOneWidget);
    expect(find.byKey(const Key('prefab-card-lut.cyber-night-neon')), findsNothing);
  });

  testWidgets('expanded catalog still shows honesty copy and existing preview keys', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text(PrefabAssetBrowser.honestyCopy), findsOneWidget);
    await tester.tap(find.byKey(const Key('prefab-category-sticker')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-thumb-sticker.star')), findsOneWidget);
    expect(find.byKey(const Key('prefab-card-sticker.waveform')), findsOneWidget);
    await tester.tap(find.byKey(const Key('prefab-category-captionStyle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-caption-preview-caption.style.outline-poster')), findsOneWidget);
    expect(find.byKey(const Key('prefab-caption-preview-caption.style.neon-cyan')), findsOneWidget);
    await tester.tap(find.byKey(const Key('prefab-category-transitionPreset')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-transition-diagram-transition.dissolve.medium')), findsOneWidget);
    expect(find.byKey(const Key('prefab-transition-diagram-transition.luma-wipe.highlight-first')), findsOneWidget);
  });
}
