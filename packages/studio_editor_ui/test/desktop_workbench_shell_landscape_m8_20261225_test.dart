import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';

Future<void> _openMediaBin(WidgetTester tester) async {
  final compactMediaTab = find.byKey(const Key('workbench-compact-media-tab'));
  if (compactMediaTab.evaluate().isNotEmpty) {
    await tester.tap(compactMediaTab);
    await tester.pumpAndSettle();
  }
  final binTab = find.byKey(const Key('media-bin-tab'));
  if (binTab.evaluate().isNotEmpty) {
    await tester.ensureVisible(binTab);
    await tester.pumpAndSettle();
    await tester.tap(binTab);
    await tester.pumpAndSettle();
  }
}

void main() {
  group('Slice M8: DesktopWorkbenchShell ultra-short landscape overflow fix', () {
    testWidgets(
      'T1: full StudioDesktopShellApp renders at 844x390 with zero RenderFlex overflow and zero modals',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await tester.pumpWidget(
            StudioDesktopShellApp(
              session: session,
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: 844,
              useBackgroundJsonEncode: false,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(DesktopWorkbenchShell), findsOneWidget);
          expect(find.byKey(const Key('workbench-preview')), findsOneWidget);
          expect(find.byType(AlertDialog), findsNothing);
        } finally {
          FlutterError.onError = prevOnError;
        }
        expect(
          errors,
          isEmpty,
          reason:
              'Expected zero FlutterError / RenderFlex overflow at 844x390, got: ${errors.map((e) => e.exceptionAsString()).join(" | ")}',
        );
      },
    );

    testWidgets(
      'T2: 844x390 reaches MediaBinPanel and expands asset lifecycle toggle with >=48x48dp target and zero secondary overflow',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await tester.pumpWidget(
            StudioDesktopShellApp(
              session: session,
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: 844,
              useBackgroundJsonEncode: false,
            ),
          );
          await tester.pumpAndSettle();

          await _openMediaBin(tester);
          expect(find.byType(MediaBinPanel), findsOneWidget);

          final compactScroll =
              find.byKey(const Key('workbench-left-media-compact-scroll'));
          expect(compactScroll, findsOneWidget);
          final compactScrollable = find.descendant(
            of: compactScroll,
            matching: find.byType(Scrollable),
          );
          final compactState =
              tester.state<ScrollableState>(compactScrollable.first);
          compactState.position.jumpTo(compactState.position.maxScrollExtent);
          await tester.pumpAndSettle();

          final mediaListView = find.descendant(
            of: find.byType(MediaBinPanel),
            matching: find.byType(CustomScrollView),
          );
          final mediaScrollable = find.descendant(
            of: mediaListView.first,
            matching: find.byType(Scrollable),
          );
          final mediaState =
              tester.state<ScrollableState>(mediaScrollable.first);
          mediaState.position.jumpTo(mediaState.position.maxScrollExtent);
          await tester.pumpAndSettle();

          final toggle =
              find.byKey(const Key('media-bin-asset-lifecycle-toggle'));
          expect(toggle, findsOneWidget);
          await tester.ensureVisible(toggle);
          await tester.pumpAndSettle();

          expect(toggle, findsOneWidget);
          final rect = tester.getRect(toggle);
          expect(rect.width, greaterThanOrEqualTo(48.0));
          expect(rect.height, greaterThanOrEqualTo(48.0));

          final toggleInkWell = tester.widget<InkWell>(toggle);
          toggleInkWell.onTap!();
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: toggle,
              matching: find.byIcon(Icons.expand_less),
            ),
            findsOneWidget,
          );
          expect(find.byType(AlertDialog), findsNothing);
        } finally {
          FlutterError.onError = prevOnError;
        }
        expect(
          errors,
          isEmpty,
          reason:
              'Expected zero overflow while expanding MediaBinPanel lifecycle strip at 844x390: ${errors.map((e) => e.exceptionAsString()).join(" | ")}',
        );
      },
    );

    testWidgets(
      'T3: standard desktop (1280x800) and mobile portrait (390x844) have zero regressions or overflow',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final size in const [Size(1280, 800), Size(390, 844)]) {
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
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = prevOnError;
            session.dispose();
          }
          expect(
            errors,
            isEmpty,
            reason:
                'Expected zero overflow at ${size.width}x${size.height}: ${errors.map((e) => e.exceptionAsString()).join(" | ")}',
          );
        }
      },
    );

    testWidgets(
      'T4: extreme short landscape stress test (844x360) stays overflow-free',
      (tester) async {
        tester.view.physicalSize = const Size(844, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await tester.pumpWidget(
            StudioDesktopShellApp(
              session: session,
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: 844,
              useBackgroundJsonEncode: false,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(DesktopWorkbenchShell), findsOneWidget);
          expect(find.byType(AlertDialog), findsNothing);
        } finally {
          FlutterError.onError = prevOnError;
        }
        expect(
          errors,
          isEmpty,
          reason:
              'Expected zero overflow at 844x360 stress viewport: ${errors.map((e) => e.exceptionAsString()).join(" | ")}',
        );
      },
    );

    test(
      'T5: static Web-safe & redline guard on desktop_workbench_shell.dart',
      () {
        final src = File('lib/desktop_workbench_shell.dart').readAsStringSync();
        expect(src.contains("import 'dart:io'"), isFalse);
        expect(src.contains("import 'dart:ffi'"), isFalse);
        expect(src.contains("import 'dart:isolate'"), isFalse);
        expect(src.contains("import 'dart:html'"), isFalse);
        expect(src.contains("package:flutter/material.dart"), isFalse);
        expect(src.contains("package:studio_sdk/studio_sdk.dart"), isFalse);
        expect(src.contains("Color(0x"), isFalse);
        expect(src.contains("syncLock"), isFalse);
        expect(src.contains("EditingBayTokens."), isTrue);
      },
    );
  });
}
