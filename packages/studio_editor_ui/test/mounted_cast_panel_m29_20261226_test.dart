import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/mounted_cast_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

DesktopWorkbenchSession _createCastSession() {
  final session = DesktopWorkbenchSession();
  session.applyPrefab(
    assetId: 'look.hero',
    label: '主角小夏',
    type: 'characterLook',
  );
  session.applyPrefab(
    assetId: 'scene.studio_bay',
    label: '深色演播室',
    type: 'playScene',
  );
  session.applyPrefab(
    assetId: 'prop.clapper',
    label: '场记板道具',
    type: 'playProp',
  );
  return session;
}

Widget _wrapPanel(DesktopWorkbenchSession session, {bool controls = false}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: MountedCastPanel(session: session, controls: controls),
    ),
  );
}

void main() {
  group('Slice M29: MountedCastPanel dark bay & >=48dp touch', () {
    testWidgets(
      'T1: empty state hides; populated state renders EditingBayTokens surface, non-dismissible honesty badge & item cards',
      (tester) async {
        final emptySession = DesktopWorkbenchSession();
        await tester.pumpWidget(_wrapPanel(emptySession));
        expect(find.byKey(const Key('mounted-cast-panel')), findsNothing);
        expect(find.byKey(const Key('mounted-cast-honesty-badge')), findsNothing);

        final session = _createCastSession();
        await tester.pumpWidget(_wrapPanel(session));

        final panelFinder = find.byKey(const Key('mounted-cast-panel'));
        expect(panelFinder, findsOneWidget);
        final panelMaterial = tester.widget<Material>(panelFinder);
        expect(panelMaterial.color, const Color(EditingBayTokens.surface));
        expect(panelMaterial.clipBehavior, Clip.antiAlias);

        final badgeFinder = find.byKey(const Key('mounted-cast-honesty-badge'));
        expect(badgeFinder, findsOneWidget);
        expect(
          find.text('原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026'),
          findsOneWidget,
        );

        for (final prefab in session.appliedPrefabs.where(isCastPrefab)) {
          expect(
            find.byKey(Key('mounted-cast-item-${prefab.id}')),
            findsOneWidget,
          );
          expect(find.text(prefab.label), findsOneWidget);
        }
      },
    );

    testWidgets(
      'T2: controls=true preserves cast-view/cast-expression Keys with >=48x48dp touch & inline updates without dialogs',
      (tester) async {
        final session = _createCastSession();
        final hero = session.appliedPrefabs.firstWhere(
          (a) => a.assetId == 'look.hero',
        );
        await tester.pumpWidget(_wrapPanel(session, controls: true));

        final viewKey = Key('cast-view-${hero.id}');
        final exprKey = Key('cast-expression-${hero.id}');
        expect(find.byKey(viewKey), findsOneWidget);
        expect(find.byKey(exprKey), findsOneWidget);

        final viewSize = tester.getSize(find.byKey(viewKey));
        final exprSize = tester.getSize(find.byKey(exprKey));
        expect(viewSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(viewSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(exprSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(exprSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        await tester.tap(find.byKey(viewKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('left').last);
        await tester.pumpAndSettle();

        final updatedHero = session.appliedPrefabs.firstWhere(
          (a) => a.id == hero.id,
        );
        expect(updatedHero.view, 'left');
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(SimpleDialog), findsNothing);
      },
    );

    testWidgets(
      'T3: controls=false renders look/playScene/playProp cards with safe fallback preview without throwing',
      (tester) async {
        final session = _createCastSession();
        await tester.pumpWidget(_wrapPanel(session, controls: false));
        await tester.pumpAndSettle();

        expect(find.text('主角小夏'), findsOneWidget);
        expect(find.text('深色演播室'), findsOneWidget);
        expect(find.text('场记板道具'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 240dp inspector, 390x844, 844x390 & 1280x800',
      (tester) async {
        final session = _createCastSession();
        final viewports = <Size>[
          const Size(240, 720),
          const Size(390, 844),
          const Size(844, 390),
          const Size(1280, 800),
        ];

        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          for (final controls in <bool>[false, true]) {
            await tester.pumpWidget(_wrapPanel(session, controls: controls));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or exception at $size controls=$controls',
            );
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/mounted_cast_panel.dart', () {
      final source = File('lib/mounted_cast_panel.dart').readAsStringSync();
      final codeLines = source
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      expect(codeLines, contains('workbench_editing_bay_theme.dart'));
      expect(codeLines, contains('EditingBayTokens'));
      expect(codeLines, isNot(contains('package:flutter/material.dart')));
      expect(codeLines, isNot(contains('dart:io')));
      expect(codeLines, isNot(contains('dart:ffi')));
      expect(codeLines, isNot(contains('dart:isolate')));
      expect(codeLines, isNot(contains('dart:html')));
      expect(codeLines, isNot(contains('studio_sdk.dart')));
      expect(codeLines, isNot(contains('Color(0x')));
      expect(codeLines, isNot(contains('showDialog')));
      expect(codeLines, isNot(contains('AlertDialog')));
      expect(codeLines, isNot(contains('SimpleDialog')));
      expect(codeLines, isNot(contains('showModalBottomSheet')));
      expect(codeLines, isNot(contains('DateTime.now')));
      expect(codeLines, isNot(contains('Timer.')));
    });
  });
}
