import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _host(Widget child, {ThemeData? theme, bool reduced = false}) =>
    MaterialApp(
      theme: theme ?? ThemeData(splashFactory: NoSplash.splashFactory),
      builder: reduced
          ? (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            )
          : null,
      home: Scaffold(body: child),
    );

Future<void> _pumpBrowser(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 4200);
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

Future<void> _openLooks(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('prefab-category-lookView')));
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byKey(CharacterLookPreview.panelKey).evaluate().isNotEmpty &&
        find
            .byKey(const Key('prefab-character-chip-mystery-detective'))
            .evaluate()
            .isNotEmpty) {
      return;
    }
  }
  fail('character look preview did not appear');
}

void main() {
  testWidgets(
    'looks lane switches character, role, and expression without claiming 3D gates',
    (tester) async {
      await _pumpBrowser(tester);
      await _openLooks(tester);
      expect(find.byKey(CharacterLookPreview.honestyKey), findsOneWidget);
      expect(find.text(CharacterLookPreview.honestyCopy), findsOneWidget);
      expect(find.text(PrefabAssetBrowser.honestyCopy), findsOneWidget);
      expect(
        find.byKey(const Key('prefab-character-chip-example-traveler')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('prefab-look-role-front')), findsOneWidget);
      expect(
        find.byKey(const Key('prefab-look-expression-smile')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-card-look.example-traveler.front')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-card-look.mystery-detective.front')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('prefab-character-chip-mystery-detective')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('prefab-look-outfit-mystery-detective-default')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-look-personality-mystery-detective')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-look-play-types-mystery-detective')),
        findsOneWidget,
      );
      expect(find.textContaining('mystery'), findsWidgets);

      await tester.tap(find.byKey(const Key('prefab-look-role-left')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('prefab-look-view-mystery-detective-left')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('prefab-look-expression-surprised')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          const Key('prefab-look-expression-view-mystery-detective-surprised'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'scene and prop lanes show 16:9 backgrounds and transparent prop tiles',
    (tester) async {
      await _pumpBrowser(tester);
      await tester.tap(find.byKey(const Key('prefab-category-playScene')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('prefab-card-play-scene.vintage-study')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-card-play-scene.neon-rain-street')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-thumb-play-scene.theater-stage')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('prefab-subcategory-row')), findsOneWidget);

      await tester.tap(find.byKey(const Key('prefab-category-playProp')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('prefab-card-play-prop.magnifier')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-thumb-play-prop.clapperboard')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('prefab-subcategory-clueTool')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('prefab-card-play-prop.magnifier')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-card-play-prop.clapperboard')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'character preview keeps I-055 paper theme and zeroes motion when reduced',
    (tester) async {
      tester.view.physicalSize = const Size(800, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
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
      await tester.pumpWidget(
        _host(
          const PrefabAssetBrowser(),
          theme: ThemeData(
            colorScheme: paper,
            splashFactory: NoSplash.splashFactory,
          ),
          reduced: true,
        ),
      );
      await _waitForCatalog(tester);
      final context = tester.element(find.byType(PrefabAssetBrowser));
      expect(PrefabBayColors.chromeDuration(context), Duration.zero);
      final material = tester.widget<Material>(
        find.byKey(const Key('prefab-browser-canvas')),
      );
      expect(material.color, const Color(0xFFFFFFFF));
      await _openLooks(tester);
      expect(find.text(CharacterLookPreview.honestyCopy), findsOneWidget);
    },
  );
}
