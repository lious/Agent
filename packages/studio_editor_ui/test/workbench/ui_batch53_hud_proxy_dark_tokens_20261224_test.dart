import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/playback_perf_hud_strip.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group(
    'UI Batch 53: proxy prerender bar & playback perf HUD EditingBayTokens dark semantics',
    () {
      testWidgets(
        'T1: SmartPreRenderStatusBar and BackgroundIdleSchedulerStatusBar use EditingBayTokens status colors with zero overflow at 1280x800 and 390x844',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          for (final size in const [Size(1280, 800), Size(390, 844)]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              MaterialApp(
                theme: EditingBayTokens.themeData(),
                home: Scaffold(
                  body: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SmartPreRenderStatusBar(session: session),
                      BackgroundIdleSchedulerStatusBar(session: session),
                    ],
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final boltIcon = tester.widget<Icon>(find.byIcon(Icons.bolt));
            expect(boltIcon.color, const Color(EditingBayTokens.statusOk));

            final validText = tester.widget<Text>(
              find.byKey(const Key('smart-prerender-valid-count')),
            );
            expect(
              validText.style?.color,
              const Color(EditingBayTokens.statusOk),
            );

            final warnIcon =
                tester.widget<Icon>(find.byIcon(Icons.warning_amber));
            expect(warnIcon.color, const Color(EditingBayTokens.statusError));

            final staleText = tester.widget<Text>(
              find.byKey(const Key('smart-prerender-stale-count')),
            );
            expect(
              staleText.style?.color,
              const Color(EditingBayTokens.statusError),
            );

            final scheduleIcon =
                tester.widget<Icon>(find.byIcon(Icons.schedule));
            expect(
              scheduleIcon.color,
              const Color(EditingBayTokens.statusInfo),
            );
          }
        },
      );

      testWidgets(
        'T2: PlaybackPerfHudStrip uses EditingBayTokens accent and statusOk with zero overflow at 1280x800 and 390x844',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          for (final size in const [Size(1280, 800), Size(390, 844)]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              MaterialApp(
                theme: EditingBayTokens.themeData(),
                home: Scaffold(
                  body: PlaybackPerfHudStrip(session: session),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final speedIcon = tester.widget<Icon>(find.byIcon(Icons.speed));
            expect(speedIcon.color, const Color(EditingBayTokens.accent));

            final prerenderText = tester.widget<Text>(
              find.byKey(const Key('playback-perf-hud-prerender')),
            );
            expect(
              prerenderText.style?.color,
              const Color(EditingBayTokens.statusOk),
            );
          }
        },
      );
    },
  );
}
