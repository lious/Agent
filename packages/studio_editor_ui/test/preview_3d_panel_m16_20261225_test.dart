import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/preview_3d_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _host(EditorPreview3DController controller) => MaterialApp(
  theme: EditingBayTokens.themeData().copyWith(
    splashFactory: NoSplash.splashFactory,
  ),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Preview3DPanel(controller: controller),
    ),
  ),
);

Future<void> _pumpAndExpand(
  WidgetTester tester,
  EditorPreview3DController controller, {
  Size size = const Size(1280, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(_host(controller));
  await tester.tap(find.text('glTF / 3D preview'));
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M16: Preview3DPanel dark hierarchy, camera redo & >=48dp touch', () {
    testWidgets(
      'T1: status badge, dynamic accent highlight, semantic cards & permanent honesty locks',
      (tester) async {
        final controller = EditorPreview3DController();
        addTearDown(controller.dispose);
        await _pumpAndExpand(tester, controller);

        // Permanent honesty lock intact.
        expect(find.byKey(const Key('i061-honesty-badge')), findsOneWidget);
        expect(controller.i061Claimed, isFalse);
        expect(controller.v026Claimed, isFalse);
        expect(controller.gpuPbrRendererQualified, isFalse);
        expect(controller.externalFetchPerformed, isFalse);
        expect(controller.networkRequestCount, 0);

        // Idle status badge & Load unit cube highlighted with accent/onAccent.
        final idleBadge = find.byKey(const Key('preview-3d-status-badge'));
        expect(idleBadge, findsOneWidget);
        expect(
          find.descendant(of: idleBadge, matching: find.textContaining('Idle')),
          findsOneWidget,
        );

        final cubeBtnIdle = tester.widget<OutlinedButton>(
          find.byKey(const Key('preview-3d-load-cube')),
        );
        expect(
          cubeBtnIdle.style?.backgroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          cubeBtnIdle.style?.foregroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.onAccent),
        );

        // Load unit cube -> Admitted status badge, stats card, cube de-emphasized.
        await tester.ensureVisible(
          find.byKey(const Key('preview-3d-load-cube')),
        );
        await tester.tap(find.byKey(const Key('preview-3d-load-cube')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('preview-3d-status-badge')),
            matching: find.textContaining('Admitted'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('preview-3d-stats')), findsOneWidget);
        final cubeBtnAdmitted = tester.widget<OutlinedButton>(
          find.byKey(const Key('preview-3d-load-cube')),
        );
        expect(
          cubeBtnAdmitted.style?.backgroundColor?.resolve(<WidgetState>{}),
          isNot(const Color(EditingBayTokens.accent)),
        );

        // Trigger refusal -> Refused status badge & error card, networkRequestCount == 0.
        await tester.ensureVisible(
          find.byKey(const Key('preview-3d-load-external')),
        );
        await tester.tap(find.byKey(const Key('preview-3d-load-external')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('preview-3d-status-badge')),
            matching: find.textContaining('Refused'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('preview-3d-error')), findsOneWidget);
        expect(controller.networkRequestCount, 0);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T2: wired Redo camera button completes camera undo/redo history loop',
      (tester) async {
        final controller = EditorPreview3DController();
        addTearDown(controller.dispose);
        await _pumpAndExpand(tester, controller);

        await tester.ensureVisible(
          find.byKey(const Key('preview-3d-load-cube')),
        );
        await tester.tap(find.byKey(const Key('preview-3d-load-cube')));
        await tester.pumpAndSettle();

        final redoFinder = find.byKey(const Key('preview-3d-redo'));
        final undoFinder = find.byKey(const Key('preview-3d-undo'));
        expect(redoFinder, findsOneWidget);
        expect(
          tester.widget<OutlinedButton>(redoFinder).onPressed,
          isNull,
        );

        await tester.ensureVisible(
          find.byKey(const Key('preview-3d-yaw-right')),
        );
        await tester.tap(find.byKey(const Key('preview-3d-yaw-right')));
        await tester.pumpAndSettle();
        final frameAfterYaw = controller.frame;
        expect(controller.canUndo, isTrue);
        expect(controller.canRedo, isFalse);
        expect(tester.widget<OutlinedButton>(undoFinder).onPressed, isNotNull);
        expect(tester.widget<OutlinedButton>(redoFinder).onPressed, isNull);

        await tester.ensureVisible(undoFinder);
        await tester.tap(undoFinder);
        await tester.pumpAndSettle();
        expect(controller.canRedo, isTrue);
        expect(tester.widget<OutlinedButton>(redoFinder).onPressed, isNotNull);

        await tester.ensureVisible(redoFinder);
        await tester.tap(redoFinder);
        await tester.pumpAndSettle();
        expect(controller.canRedo, isFalse);
        expect(controller.frame, isNotNull);
        expect(controller.frame!.lines.length, frameAfterYaw!.lines.length);
      },
    );

    testWidgets(
      'T3: all 12 fixture & camera action buttons satisfy >=48x48dp touch targets',
      (tester) async {
        final controller = EditorPreview3DController();
        addTearDown(controller.dispose);
        await _pumpAndExpand(tester, controller);

        const buttonKeys = <Key>[
          Key('preview-3d-load-cube'),
          Key('preview-3d-load-extension'),
          Key('preview-3d-load-external'),
          Key('preview-3d-yaw-left'),
          Key('preview-3d-yaw-right'),
          Key('preview-3d-pitch-up'),
          Key('preview-3d-pitch-down'),
          Key('preview-3d-zoom-in'),
          Key('preview-3d-zoom-out'),
          Key('preview-3d-reset'),
          Key('preview-3d-undo'),
          Key('preview-3d-redo'),
        ];

        for (final key in buttonKeys) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget, reason: 'Missing $key');
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width ${size.width} < ${EditingBayTokens.minTouch}',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height ${size.height} < ${EditingBayTokens.minTouch}',
          );
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 1280x800, 390x844, 844x390 and zero dialogs',
      (tester) async {
        for (final viewport in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          final controller = EditorPreview3DController();
          addTearDown(controller.dispose);
          controller.loadUnitCube();
          await _pumpAndExpand(tester, controller, size: viewport);

          expect(tester.takeException(), isNull, reason: 'Viewport $viewport');
          expect(find.byKey(const Key('preview-3d-viewport')), findsOneWidget);
          final vpSize = tester.getSize(
            find.byKey(const Key('preview-3d-viewport')),
          );
          expect(vpSize.width, lessThanOrEqualTo(viewport.width));
          expect(vpSize.height, greaterThan(0));
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );

    test('T5: static Web-safe and redline guard on preview_3d_panel.dart', () {
      final raw = File('lib/preview_3d_panel.dart').readAsStringSync();
      final code = raw
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      const forbidden = <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'syncLock',
      ];
      for (final token in forbidden) {
        expect(
          code.contains(token),
          isFalse,
          reason: 'Forbidden token found in preview_3d_panel.dart: $token',
        );
      }
    });
  });
}
