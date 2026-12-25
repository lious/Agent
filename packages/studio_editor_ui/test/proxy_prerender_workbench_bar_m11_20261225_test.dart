import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrapAllBars(DesktopWorkbenchSession session) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: PreferProxyPreviewSwitch(session: session),
                ),
                SmartPreRenderStatusBar(session: session),
                BackgroundIdleSchedulerStatusBar(session: session),
              ],
            ),
          );
        },
      ),
    ),
  );
}

void _expectNoModals() {
  expect(find.byType(Dialog), findsNothing);
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(SimpleDialog), findsNothing);
  expect(find.byType(BottomSheet), findsNothing);
}

void main() {
  group(
    'Slice M11: proxy_prerender_workbench_bar.dart dark hierarchy & >=48dp touch targets',
    () {
      testWidgets(
        'T1: status bars use EditingBayTokens.surface + hairline top border and semantic/accent tokens',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapAllBars(session));
          await tester.pumpAndSettle();

          final smartBar = tester.widget<Material>(
            find.byKey(const Key('smart-prerender-status-bar')),
          );
          expect(smartBar.color, const Color(EditingBayTokens.surface));

          final bgBar = tester.widget<Material>(
            find.byKey(const Key('p10-bg-scheduler-status-bar')),
          );
          expect(bgBar.color, const Color(EditingBayTokens.surface));

          final smartBorder = tester.widget<DecoratedBox>(
            find.descendant(
              of: find.byKey(const Key('smart-prerender-status-bar')),
              matching: find.byType(DecoratedBox),
            ).first,
          );
          final smartDecoration = smartBorder.decoration as BoxDecoration;
          expect(
            smartDecoration.border?.top.color,
            const Color(EditingBayTokens.hairline),
          );

          final bgBorder = tester.widget<DecoratedBox>(
            find.descendant(
              of: find.byKey(const Key('p10-bg-scheduler-status-bar')),
              matching: find.byType(DecoratedBox),
            ).first,
          );
          final bgDecoration = bgBorder.decoration as BoxDecoration;
          expect(
            bgDecoration.border?.top.color,
            const Color(EditingBayTokens.hairline),
          );

          final proxyChip = tester.widget<FilterChip>(
            find.byKey(const Key('prefer-proxy-preview-toggle')),
          );
          expect(
            proxyChip.selectedColor,
            const Color(EditingBayTokens.accent),
          );
          expect(
            proxyChip.backgroundColor,
            const Color(EditingBayTokens.surfaceRaised),
          );

          final bgChip = tester.widget<FilterChip>(
            find.byKey(const Key('p10-bg-scheduler-playing-toggle')),
          );
          expect(
            bgChip.selectedColor,
            const Color(EditingBayTokens.accent),
          );
          expect(
            bgChip.backgroundColor,
            const Color(EditingBayTokens.surfaceRaised),
          );
        },
      );

      testWidgets(
        'T2: all 7 interactive controls enforce >=48x48dp touch targets at 1280x800',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapAllBars(session));
          await tester.pumpAndSettle();

          const allControlKeys = <Key>[
            Key('prefer-proxy-preview-toggle'),
            Key('high-res-proxy-generate'),
            Key('smart-prerender-run-dirty'),
            Key('smart-prerender-seed-demo'),
            Key('p10-bg-scheduler-playing-toggle'),
            Key('p10-bg-scheduler-seed'),
            Key('p10-bg-scheduler-refresh'),
          ];

          for (final key in allControlKeys) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget, reason: 'Missing control $key');
            final size = tester.getSize(finder);
            expect(
              size.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: 'Control $key width ${size.width} < 48dp',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: 'Control $key height ${size.height} < 48dp',
            );
          }
        },
      );

      testWidgets(
        'T3: inline actions update session state immediately with zero modals',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapAllBars(session));
          await tester.pumpAndSettle();

          final initialProxy = session.preferProxyForEdit;
          await tester.tap(find.byKey(const Key('prefer-proxy-preview-toggle')));
          await tester.pumpAndSettle();
          expect(session.preferProxyForEdit, isNot(initialProxy));
          _expectNoModals();

          await tester.tap(find.byKey(const Key('smart-prerender-seed-demo')));
          await tester.pumpAndSettle();
          expect(
            session.preRenderValidCount + session.preRenderStaleCount,
            greaterThan(0),
          );
          _expectNoModals();

          final initialSimPlaying = session.backgroundSchedulerSimPlaying;
          await tester.tap(
            find.byKey(const Key('p10-bg-scheduler-playing-toggle')),
          );
          await tester.pumpAndSettle();
          expect(
            session.backgroundSchedulerSimPlaying,
            isNot(initialSimPlaying),
          );
          _expectNoModals();

          await tester.tap(find.byKey(const Key('p10-bg-scheduler-seed')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('p10-bg-scheduler-refresh')));
          await tester.pumpAndSettle();
          expect(session.backgroundSchedulerNote, isNotNull);
          _expectNoModals();
        },
      );

      testWidgets(
        'T4: 1280x800, 390x844, and 844x390 render zero overflow, zero modals, and >=48x48dp visible controls',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          for (final viewport in const [
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(_wrapAllBars(session));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or exception at $viewport',
            );
            _expectNoModals();

            const alwaysVisibleKeys = <Key>[
              Key('prefer-proxy-preview-toggle'),
              Key('smart-prerender-run-dirty'),
              Key('smart-prerender-seed-demo'),
              Key('p10-bg-scheduler-playing-toggle'),
              Key('p10-bg-scheduler-seed'),
              Key('p10-bg-scheduler-refresh'),
            ];
            for (final key in alwaysVisibleKeys) {
              final size = tester.getSize(find.byKey(key));
              expect(
                size.width,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: '$key width ${size.width} < 48dp at $viewport',
              );
              expect(
                size.height,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: '$key height ${size.height} < 48dp at $viewport',
              );
            }
          }
        },
      );

      test(
        'T5: static Web-safe and redline guard on proxy_prerender_workbench_bar.dart',
        () {
          final source = File(
            'lib/proxy_prerender_workbench_bar.dart',
          ).readAsStringSync();
          const forbidden = <String>[
            'package:flutter/material.dart',
            'dart:io',
            'dart:ffi',
            'dart:isolate',
            'dart:html',
            'Color(0x',
            'showDialog(',
            'AlertDialog(',
            'showModalBottomSheet(',
            'DateTime.now',
            'Timer.',
            'syncLock',
          ];
          for (final token in forbidden) {
            expect(
              source.contains(token),
              isFalse,
              reason: 'Forbidden token found: $token',
            );
          }
        },
      );
    },
  );
}
