// UI Batch 51 TDD (2026-12-24): final 2 missing Chinese tooltips on
// non-barrel IconButtons in studio_editor_ui:
//   - closed_items_entry_shell.dart: CutPointTransitionPanel close button
//   - inspector_speed_curve_editor.dart: InspectorSpeedCurveEditor point delete
// Cloud Linux widget tests only; not six-platform device acceptance.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/closed_items_entry_shell.dart';
import 'package:studio_editor_ui/inspector_speed_curve_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

doc.ProjectDocument _threeClipsDoc() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['locked'] = false;
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  group('UI Batch 51: final 2 IconButton Chinese tooltips', () {
    testWidgets(
      'T1: CutPointTransitionPanel close button exposes Chinese tooltip, >=48dp touch, zero overflow, and fires onClose at 1280x800 and 390x844',
      (WidgetTester tester) async {
        for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
          var closed = 0;
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CutPointTransitionPanel(
                    platform: ClosedItemsPlatform.linux,
                    cutId: 'cut-01',
                    onClose: () => closed += 1,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final closeFinder = find.byKey(
            const Key('closed-cut-transition-close'),
          );
          expect(closeFinder, findsOneWidget);
          final btn = tester.widget<IconButton>(closeFinder);
          expect(
            btn.tooltip,
            '关闭页内转场区',
            reason: 'closed-cut-transition-close must expose Chinese tooltip',
          );
          final size = tester.getSize(closeFinder);
          expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

          await tester.tap(closeFinder);
          await tester.pumpAndSettle();
          expect(closed, 1);
        }
      },
    );

    testWidgets(
      'T2: InspectorSpeedCurveEditor point delete IconButton exposes Chinese tooltip, >=48dp touch, zero overflow, and deletes extra point at 1280x800 and 390x844',
      (WidgetTester tester) async {
        for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          session.professional.bindNleDocument(_threeClipsDoc());
          session.selectClip('clip-0');
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: InspectorSpeedCurveEditor(
                    controller: session.professional,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Add a 3rd control point so delete buttons are enabled.
          final addPointBtn = find.byKey(
            const Key('inspector-speed-curve-add-point'),
          );
          await tester.ensureVisible(addPointBtn);
          await tester.tap(addPointBtn);
          await tester.pumpAndSettle();

          for (var i = 0; i < 3; i++) {
            final delFinder = find.byKey(
              Key('inspector-speed-curve-point-$i-delete'),
            );
            expect(delFinder, findsOneWidget);
            final btn = tester.widget<IconButton>(delFinder);
            expect(
              btn.tooltip,
              '删除控制点',
              reason:
                  'inspector-speed-curve-point-$i-delete must expose Chinese tooltip',
            );
            final size = tester.getSize(delFinder);
            expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(
              size.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
          }

          final delLast = find.byKey(
            const Key('inspector-speed-curve-point-2-delete'),
          );
          await tester.ensureVisible(delLast);
          await tester.tap(delLast);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('inspector-speed-curve-point-2-delete')),
            findsNothing,
          );
        }
      },
    );
  });
}
