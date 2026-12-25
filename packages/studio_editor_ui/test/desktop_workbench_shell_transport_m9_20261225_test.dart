import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group(
    'Slice M9: DesktopWorkbenchShell preview timecode visibility & transport touch targets',
    () {
      testWidgets(
        'T1: 1280x800 keeps workbench-preview inside preview viewport without scrolling and syncs with transport timecode',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            StudioDesktopShellApp(
              session: session,
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: 1280,
              useBackgroundJsonEncode: false,
            ),
          );
          await tester.pumpAndSettle();

          final previewTimecodeFinder = find.byKey(
            const Key('workbench-preview'),
          );
          final transportTimecodeFinder = find.byKey(
            const Key('workbench-timecode'),
          );
          expect(previewTimecodeFinder, findsOneWidget);
          expect(transportTimecodeFinder, findsOneWidget);

          final previewScrollFinder = find
              .ancestor(
                of: previewTimecodeFinder,
                matching: find.byType(SingleChildScrollView),
              )
              .first;
          final previewViewportRect = tester.getRect(previewScrollFinder);
          final previewTimecodeRect = tester.getRect(previewTimecodeFinder);
          expect(
            previewTimecodeRect.top,
            greaterThanOrEqualTo(previewViewportRect.top - 0.5),
            reason:
                'workbench-preview top (${previewTimecodeRect.top}) must stay inside preview viewport (${previewViewportRect.top})',
          );
          expect(
            previewTimecodeRect.bottom,
            lessThanOrEqualTo(previewViewportRect.bottom + 0.5),
            reason:
                'workbench-preview bottom (${previewTimecodeRect.bottom}) must be visible without scrolling inside preview viewport (${previewViewportRect.bottom})',
          );

          final transportTimecodeRect = tester.getRect(transportTimecodeFinder);
          expect(transportTimecodeRect.top, greaterThanOrEqualTo(0));
          expect(transportTimecodeRect.bottom, lessThanOrEqualTo(800));

          final beforeText =
              tester.widget<Text>(previewTimecodeFinder).data ?? '';
          await tester.tap(find.byKey(const Key('workbench-frame-forward')));
          await tester.pumpAndSettle();

          final afterPreviewText =
              tester.widget<Text>(previewTimecodeFinder).data ?? '';
          final afterTransportText =
              tester.widget<Text>(transportTimecodeFinder).data ?? '';
          expect(afterPreviewText, isNot(equals(beforeText)));
          expect(afterTransportText, equals(afterPreviewText));
        },
      );

      testWidgets(
        'T2: all 7 transport controls meet >=48x48dp touch targets and mark-in/out work inline without modals',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            StudioDesktopShellApp(
              session: session,
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: 1280,
              useBackgroundJsonEncode: false,
            ),
          );
          await tester.pumpAndSettle();

          const transportKeys = <String>[
            'workbench-frame-back',
            'workbench-play',
            'workbench-frame-forward',
            'workbench-mark-in',
            'workbench-mark-out',
            'slip',
            'slide',
          ];

          for (final keyName in transportKeys) {
            final finder = find.byKey(Key(keyName));
            expect(finder, findsOneWidget, reason: 'Missing $keyName');
            final size = tester.getSize(finder);
            expect(
              size.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$keyName width ${size.width} < 48dp',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$keyName height ${size.height} < 48dp',
            );
          }

          await tester.tap(find.byKey(const Key('workbench-mark-in')));
          await tester.pumpAndSettle();
          expect(session.inPointUs, isNotNull);

          await tester.tap(find.byKey(const Key('workbench-frame-forward')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('workbench-mark-out')));
          await tester.pumpAndSettle();
          expect(session.outPointUs, isNotNull);
          expect(find.byType(AlertDialog), findsNothing);
        },
      );

      testWidgets(
        'T3: timecode uses tabular figures + textPrimary and transport bar uses EditingBayTokens surface + top hairline',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            StudioDesktopShellApp(
              session: session,
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: 1280,
              useBackgroundJsonEncode: false,
            ),
          );
          await tester.pumpAndSettle();

          final transportBarFinder = find.byKey(
            const Key('workbench-transport-bar'),
          );
          expect(transportBarFinder, findsOneWidget);
          final barWidget = tester.widget<DecoratedBox>(transportBarFinder);
          final decoration = barWidget.decoration as BoxDecoration;
          expect(decoration.color, equals(const Color(EditingBayTokens.surface)));
          final border = decoration.border as Border;
          expect(
            border.top.color,
            equals(const Color(EditingBayTokens.hairline)),
          );
          expect(border.top.width, equals(1.0));

          final transportTimecode = tester.widget<Text>(
            find.byKey(const Key('workbench-timecode')),
          );
          expect(
            transportTimecode.style?.color,
            equals(const Color(EditingBayTokens.textPrimary)),
          );
          expect(
            transportTimecode.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          final previewTimecode = tester.widget<Text>(
            find.byKey(const Key('workbench-preview')),
          );
          expect(
            previewTimecode.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );
        },
      );

      testWidgets(
        'T4: four viewports (1280x800, 390x844, 844x390, 844x360) render with zero overflow and zero modals',
        (tester) async {
          const viewports = <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
            Size(844, 360),
          ];

          for (final size in viewports) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            final session = DesktopWorkbenchSession();
            final errors = <FlutterErrorDetails>[];
            final prevOnError = FlutterError.onError;
            FlutterError.onError = errors.add;
            try {
              await tester.pumpWidget(
                StudioDesktopShellApp(
                  session: session,
                  initialRoute: StudioDesktopRoute.workbench,
                  initialWidth: size.width,
                  useBackgroundJsonEncode: false,
                ),
              );
              await tester.pumpAndSettle();

              expect(find.byType(DesktopWorkbenchShell), findsOneWidget);
              if (size.width >= 844) {
                expect(find.byKey(const Key('workbench-timecode')), findsOneWidget);
              }
              expect(find.byType(AlertDialog), findsNothing);
            } finally {
              await tester.pumpWidget(const SizedBox.shrink());
              await tester.pump();
              FlutterError.onError = prevOnError;
              session.dispose();
            }

            expect(
              errors,
              isEmpty,
              reason:
                  'Expected zero FlutterError / RenderFlex overflow at ${size.width}x${size.height}, got: ${errors.map((e) => e.exceptionAsString()).join(" | ")}',
            );
          }

          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        },
      );

      test(
        'T5: static Web-safe and redline guard on desktop_workbench_shell.dart',
        () {
          final file = File('lib/desktop_workbench_shell.dart');
          expect(file.existsSync(), isTrue);
          final source = file.readAsStringSync();

          const forbiddenPatterns = <String>[
            "import 'dart:io'",
            "import 'dart:ffi'",
            "import 'dart:isolate'",
            "import 'dart:html'",
            'package:flutter/material.dart',
            'package:studio_sdk/studio_sdk.dart',
            'showDialog(',
            'AlertDialog(',
            'SimpleDialog(',
            'showModalBottomSheet(',
            'syncLock',
          ];
          for (final pattern in forbiddenPatterns) {
            expect(
              source.contains(pattern),
              isFalse,
              reason: 'Forbidden pattern "$pattern" found in desktop_workbench_shell.dart',
            );
          }

          final hardcodedColorPattern = RegExp(r'Color\(\s*0x[0-9a-fA-F]+\s*\)');
          expect(
            hardcodedColorPattern.hasMatch(source),
            isFalse,
            reason:
                'Hardcoded Color(0x...) found in desktop_workbench_shell.dart; use EditingBayTokens',
          );
        },
      );
    },
  );
}
