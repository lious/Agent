import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _host(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(body: child),
);

Future<void> _pump(WidgetTester tester, {ThemeData? theme}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(const PrefabAssetBrowser(), theme: theme));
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
  testWidgets('browser shows the honesty badge and does not claim unfinished gates', (
    tester,
  ) async {
    PrefabRegistry? seen;
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _host(
        PrefabAssetBrowser(
          onClaimCheck: (registry) => seen = registry,
        ),
      ),
    );
    await _waitForCatalog(tester);
    expect(find.byKey(PrefabAssetBrowser.honestyKey), findsOneWidget);
    expect(find.text(PrefabAssetBrowser.honestyCopy), findsOneWidget);
    expect(seen, isNotNull);
    expect(seen!.i061Claimed, isFalse);
    expect(seen!.v026Claimed, isFalse);
    expect(seen!.i055Claimed, isFalse);
    expect(seen!.i036CharacterPackMutated, isFalse);
    expect(find.byKey(const Key('prefab-registry-summary')), findsOneWidget);
    expect(find.textContaining('CC0-1.0'), findsWidgets);
  });

  testWidgets('selecting a LUT card verifies bytes and shows a swatch plus digest', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('prefab-category-lutCube')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('prefab-card-lut.warm-cinema')));
    await tester.tap(find.byKey(const Key('prefab-card-lut.warm-cinema')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-asset-detail')), findsOneWidget);
    expect(find.byKey(const Key('prefab-detail-license')), findsOneWidget);
    expect(find.byKey(const Key('prefab-detail-sha256')), findsOneWidget);
    expect(find.textContaining('commercial=true'), findsWidgets);
    expect(find.byKey(const Key('prefab-lut-swatch-lut.warm-cinema')), findsWidgets);
  });

  testWidgets('an applied I-055 high-contrast theme is not overwritten by the dark bay', (
    tester,
  ) async {
    const paper = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF000000),
      onPrimary: Color(0xFFFFFFFF),
      secondary: Color(0xFF000000),
      onSecondary: Color(0xFFFFFFFF),
      error: Color(0xFF7A0000),
      onError: Color(0xFFFFFFFF),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF000000),
    );
    await _pump(
      tester,
      theme: ThemeData(colorScheme: paper, splashFactory: NoSplash.splashFactory),
    );
    final material = tester.widget<Material>(
      find.byKey(const Key('prefab-browser-canvas')),
    );
    expect(material.color, const Color(0xFFFFFFFF));
    expect(find.text(PrefabAssetBrowser.honestyCopy), findsOneWidget);
  });

  testWidgets('category chips filter the list without dropping the honesty badge', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('prefab-category-lutCube')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-card-lut.neutral-calibration')), findsOneWidget);
    expect(find.byKey(const Key('prefab-card-sticker.star')), findsNothing);
    expect(find.byKey(PrefabAssetBrowser.honestyKey), findsOneWidget);
  });

  testWidgets('filter and cover cards show LUT swatches, transition diagrams, and caption lettering', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('prefab-lut-swatch-lut.neutral-calibration')), findsOneWidget);
    expect(find.byKey(const Key('prefab-card-grid')), findsOneWidget);
    await tester.tap(find.byKey(const Key('prefab-category-transitionPreset')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-transition-diagram-transition.dissolve.medium')), findsOneWidget);
    expect(find.byKey(const Key('prefab-transition-diagram-transition.luma-wipe.soft')), findsOneWidget);
    expect(find.byKey(const Key('prefab-card-sticker.star')), findsNothing);
    await tester.tap(find.byKey(const Key('prefab-category-captionStyle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefab-caption-preview-caption.style.outline-poster')), findsOneWidget);
    expect(find.byKey(const Key('prefab-caption-preview-caption.style.bar-readable')), findsOneWidget);
    expect(find.byKey(const Key('prefab-caption-preview-caption.style.high-contrast-bottom')), findsOneWidget);
  });

  testWidgets('reduced motion zeroes chrome duration and leaves the catalog visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Scaffold(body: PrefabAssetBrowser()),
      ),
    );
    await _waitForCatalog(tester);
    final context = tester.element(find.byType(PrefabAssetBrowser));
    expect(PrefabBayColors.chromeDuration(context), Duration.zero);
    expect(find.byKey(PrefabAssetBrowser.honestyKey), findsOneWidget);
    expect(find.byType(PrefabLutSwatch), findsWidgets);
  });
}
