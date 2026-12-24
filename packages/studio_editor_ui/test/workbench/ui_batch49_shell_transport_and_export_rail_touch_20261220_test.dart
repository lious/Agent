import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group(
    'UI Batch 49: shell topbar/transport & export/delivery/interchange/review rail >=48dp touch + tooltips',
    () {
      Widget buildShell({
        required DesktopWorkbenchSession session,
        required CreationDraftsController drafts,
      }) {
        return MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: EditingBayTheme(
            child: Scaffold(
              body: DesktopWorkbenchShell(
                session: session,
                drafts: drafts,
                profile: StudioPlatformUxProfile.forKind(
                  StudioPlatformUxKind.linuxDesktop,
                ),
                controllers: ShellPanelControllers(),
                onBackToHub: () {},
                onOpenSettings: () {},
              ),
            ),
          ),
        );
      }

      void expectMinTouchIconButton(
        WidgetTester tester,
        String keyName, {
        String? expectedTooltip,
      }) {
        final finder = find.byKey(Key(keyName));
        expect(finder, findsOneWidget, reason: 'Expected IconButton($keyName)');
        final button = tester.widget<IconButton>(finder);
        expect(
          button.constraints?.minWidth,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: '$keyName must declare explicit minWidth >= 48dp',
        );
        expect(
          button.constraints?.minHeight,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: '$keyName must declare explicit minHeight >= 48dp',
        );
        final size = tester.getSize(finder);
        expect(
          size.width,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: '$keyName rendered width must be >= 48dp',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: '$keyName rendered height must be >= 48dp',
        );
        if (expectedTooltip != null) {
          expect(
            button.tooltip,
            equals(expectedTooltip),
            reason: '$keyName must expose tooltip "$expectedTooltip"',
          );
        }
      }

      testWidgets(
        'T1: 1280x800 _TopBar (3) and _Preview transport (3) IconButtons declare explicit >=48x48dp constraints with zero overflow',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final session = DesktopWorkbenchSession();
          final drafts = CreationDraftsController();
          addTearDown(session.dispose);
          addTearDown(drafts.dispose);

          await tester.pumpWidget(buildShell(session: session, drafts: drafts));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const <String>[
            'pro-interchange',
            'pro-render-queue',
            'p6-review-open',
            'workbench-frame-back',
            'workbench-play',
            'workbench-frame-forward',
          ]) {
            expectMinTouchIconButton(tester, keyName);
          }
        },
      );

      testWidgets(
        'T2: export, delivery-check, interchange, and review right rails enforce >=48x48dp constraints, Chinese tooltips, and close/back callbacks',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final session = DesktopWorkbenchSession();
          final drafts = CreationDraftsController();
          addTearDown(session.dispose);
          addTearDown(drafts.dispose);

          await tester.pumpWidget(buildShell(session: session, drafts: drafts));
          await tester.pumpAndSettle();

          // 1. Export rail
          session.openExportRail(includeDeliveryHost: true);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expectMinTouchIconButton(
            tester,
            'pro-export-rail-close',
            expectedTooltip: '关闭导出栏',
          );
          await tester.tap(find.byKey(const Key('pro-export-rail-close')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('pro-export-rail-close')), findsNothing);

          // 2. Delivery check rail (back to export + close)
          session.openDeliveryCheckRail();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expectMinTouchIconButton(
            tester,
            'pro-delivery-check-back',
            expectedTooltip: '返回导出',
          );
          expectMinTouchIconButton(
            tester,
            'pro-delivery-check-close',
            expectedTooltip: '关闭交付检查',
          );
          await tester.tap(find.byKey(const Key('pro-delivery-check-back')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('pro-export-rail-close')), findsOneWidget);

          session.openDeliveryCheckRail();
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('pro-delivery-check-close')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('pro-delivery-check-close')),
            findsNothing,
          );

          // 3. Interchange rail
          session.openInterchangeRail();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expectMinTouchIconButton(
            tester,
            'pro-interchange-rail-close',
            expectedTooltip: '关闭工程互通栏',
          );
          await tester.tap(find.byKey(const Key('pro-interchange-rail-close')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('pro-interchange-rail-close')),
            findsNothing,
          );

          // 4. Review rail
          session.openReviewRail();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expectMinTouchIconButton(
            tester,
            'pro-review-rail-close',
            expectedTooltip: '关闭审片与快照栏',
          );
          await tester.tap(find.byKey(const Key('pro-review-rail-close')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('pro-review-rail-close')), findsNothing);
        },
      );

      testWidgets(
        'T3: 390x844 portrait and 844x390 short-landscape transport IconButtons keep >=48x48dp with zero overflow',
        (tester) async {
          for (final viewport in const <Size>[Size(390, 844), Size(844, 390)]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;

            final session = DesktopWorkbenchSession();
            final drafts = CreationDraftsController();

            await tester.pumpWidget(
              buildShell(session: session, drafts: drafts),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Zero overflow at ${viewport.width}x${viewport.height}',
            );

            for (final keyName in const <String>[
              'workbench-frame-back',
              'workbench-play',
              'workbench-frame-forward',
            ]) {
              expectMinTouchIconButton(tester, keyName);
            }

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            session.dispose();
            drafts.dispose();
          }
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        },
      );
    },
  );
}
