import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/bezier_curve_editor_card.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

void main() {
  group(
    'UI Batch 50: BezierCurveEditorCard & PlayPresentationHostPage >=48dp touch + tooltip',
    () {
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
        'T1: BezierCurveEditorCard undo/redo buttons declare explicit >=48x48dp constraints at 1280x800 and 390x844 with zero overflow',
        (tester) async {
          final track = KeyframeTrack(
            property: 'opacity',
            keys: <BezierKeyframe>[
              BezierKeyframe(time: 0.0, value: 0.0),
              BezierKeyframe(time: 1.0, value: 1.0),
            ],
          );

          for (final viewport in const <Size>[Size(1280, 800), Size(390, 844)]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;

            await tester.pumpWidget(
              MaterialApp(
                theme: EditingBayTokens.themeData(),
                home: EditingBayTheme(
                  child: Scaffold(
                    body: SingleChildScrollView(
                      child: BezierCurveEditorCard(track: track),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Zero overflow at ${viewport.width}x${viewport.height}',
            );

            expectMinTouchIconButton(
              tester,
              'motion-undo',
              expectedTooltip: '撤销曲线编辑',
            );
            expectMinTouchIconButton(
              tester,
              'motion-redo',
              expectedTooltip: '重做曲线编辑',
            );
          }

          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        },
      );

      testWidgets(
        'T2: PlayPresentationHostPage back button declares explicit >=48x48dp constraints, Chinese tooltip, and fires onBack at 1280x800 and 390x844',
        (tester) async {
          for (final kind in const <PlayPresentationKind>[
            PlayPresentationKind.crew,
            PlayPresentationKind.mystery,
          ]) {
            for (final viewport in const <Size>[
              Size(1280, 800),
              Size(390, 844),
            ]) {
              tester.view.physicalSize = viewport;
              tester.view.devicePixelRatio = 1.0;

              var backCount = 0;
              final controller = PlayPresentationController(kind: kind);
              await tester.pumpWidget(
                MaterialApp(
                  theme: EditingBayTokens.themeData(),
                  home: EditingBayTheme(
                    child: PlayPresentationHostPage(
                      controller: controller,
                      onBack: () => backCount++,
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason:
                    'Zero overflow for $kind at ${viewport.width}x${viewport.height}',
              );

              expectMinTouchIconButton(
                tester,
                'play-host-back',
                expectedTooltip: '返回',
              );

              await tester.tap(find.byKey(const Key('play-host-back')));
              await tester.pumpAndSettle();
              expect(backCount, equals(1));

              controller.dispose();
            }
          }

          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        },
      );
    },
  );
}
