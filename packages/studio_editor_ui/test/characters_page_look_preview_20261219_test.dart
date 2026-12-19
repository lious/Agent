import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData.dark(),
  home: Scaffold(body: child),
);

Future<void> _pumpCharactersPage(
  WidgetTester tester, {
  bool compact = false,
}) async {
  tester.view.physicalSize = compact
      ? const Size(420, 1400)
      : const Size(1280, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(CharactersPage(onBack: () {}, compact: compact)));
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
}

void main() {
  testWidgets(
    'T1: CharactersPage mounts CharacterLookPreview with honesty badge and removes placeholder copy',
    (tester) async {
      await _pumpCharactersPage(tester);

      expect(find.byKey(CharacterLookPreview.panelKey), findsOneWidget);
      expect(find.byKey(CharacterLookPreview.honestyKey), findsOneWidget);
      expect(find.text(CharacterLookPreview.honestyCopy), findsOneWidget);
      expect(find.text('占位预制'), findsNothing);
      expect(find.byKey(const Key('characters-open-voice-clone')), findsOneWidget);
    },
  );

  testWidgets(
    'T2: tapping character lane cards syncs CharacterLookPreview bidirectionally',
    (tester) async {
      await _pumpCharactersPage(tester);

      final anchorCard = find.byKey(const Key('character-lane-look-anchor'));
      final blazeCard = find.byKey(const Key('character-lane-look-blaze'));
      final coveCard = find.byKey(const Key('character-lane-look-cove'));

      expect(
        find.descendant(of: anchorCard, matching: find.text('当前预览')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: blazeCard, matching: find.text('点击预览三视图')),
        findsOneWidget,
      );

      await tester.tap(blazeCard);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: blazeCard, matching: find.text('当前预览')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: anchorCard, matching: find.text('点击预览三视图')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-look-view-mystery-detective-front')),
        findsOneWidget,
      );

      await tester.tap(coveCard);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: coveCard, matching: find.text('当前预览')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('prefab-look-view-urban-director-front')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('prefab-character-chip-example-traveler')),
      );
      await tester.tap(
        find.byKey(const Key('prefab-character-chip-example-traveler')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: anchorCard, matching: find.text('当前预览')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T3: inline three-view & expression switching, >=48dp cards, and compact layout',
    (tester) async {
      await _pumpCharactersPage(tester);

      for (final id in const ['look-anchor', 'look-blaze', 'look-cove']) {
        final size = tester.getSize(find.byKey(Key('character-lane-$id')));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      await tester.ensureVisible(
        find.byKey(const Key('prefab-look-role-left')),
      );
      await tester.tap(find.byKey(const Key('prefab-look-role-left')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('prefab-look-view-example-traveler-left')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('prefab-look-expression-surprised')),
      );
      await tester.tap(
        find.byKey(const Key('prefab-look-expression-surprised')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          const Key('prefab-look-expression-view-example-traveler-surprised'),
        ),
        findsOneWidget,
      );

      await _pumpCharactersPage(tester, compact: true);
      expect(find.byKey(CharacterLookPreview.panelKey), findsOneWidget);
      expect(find.text('占位预制'), findsNothing);
    },
  );
}
