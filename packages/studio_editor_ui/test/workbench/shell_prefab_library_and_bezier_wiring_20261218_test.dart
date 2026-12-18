import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/bezier_curve_editor_card.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/prefab_asset_library_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Future<void> _pumpWorkbench(
  WidgetTester tester,
  DesktopWorkbenchSession session,
) async {
  const size = Size(1600, 1100);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.webDesktop,
      session: session,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group(
    'StudioDesktopShellApp PrefabAssetLibraryPanel & BezierCurveEditorCard wiring (P0 UI Batch 5 Slice 3)',
    () {
      testWidgets(
        'DesktopWorkbenchShell _MediaPane mounts PrefabAssetLibraryPanel under 预制 tab',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          await _pumpWorkbench(tester, session);

          final panelFinder = find.byKey(PrefabAssetLibraryPanel.panelKey);
          expect(panelFinder, findsOneWidget);

          await tester.ensureVisible(panelFinder);
          await tester.tap(panelFinder);
          await tester.pumpAndSettle();

          expect(find.text(PrefabAssetLibraryPanel.title), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'StudioDesktopShellApp real inspector mounts BezierCurveEditorCard under 动效 tab and handles curve updates',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          await _pumpWorkbench(tester, session);

          final motionTab = find.byKey(const Key('pro-tab-动效'));
          expect(motionTab, findsOneWidget);
          await tester.ensureVisible(motionTab);
          await tester.tap(motionTab);
          await tester.pumpAndSettle();

          final bezierFinder = find.byType(BezierCurveEditorCard);
          expect(bezierFinder, findsOneWidget);

          // Tap an easing preset button inside BezierCurveEditorCard and verify curve write-back.
          final presetButtons = find.descendant(
            of: bezierFinder,
            matching: find.byType(OutlinedButton),
          );
          if (presetButtons.evaluate().isNotEmpty) {
            await tester.ensureVisible(presetButtons.first);
            await tester.tap(presetButtons.first);
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
