import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_section_accordion.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SizedBox(width: 420, height: 1200, child: child),
    ),
  );
}

void main() {
  const groupIds = [
    'motion-core',
    'matting-mask',
    'edit-assist',
    'geometry-perspective',
    'blur-filter',
    'transitions',
  ];

  testWidgets(
    'T1: ProfessionalInspector 动效 tab mounts InspectorSectionAccordion with 6 default-expanded groups and >=48dp touch targets',
    (tester) async {
      final session = DesktopWorkbenchSession();

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动效',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(InspectorSectionAccordion), findsOneWidget);
      final searchFinder = find.byKey(const Key('inspector-motion-search'));
      final toggleAllFinder = find.byKey(
        const Key('inspector-groups-toggle-all'),
      );
      expect(searchFinder, findsOneWidget);
      expect(toggleAllFinder, findsOneWidget);
      expect(tester.getSize(searchFinder).height, greaterThanOrEqualTo(48.0));
      expect(
        tester.getSize(toggleAllFinder).height,
        greaterThanOrEqualTo(48.0),
      );

      for (final id in groupIds) {
        final header = find.byKey(Key('inspector-group-$id'));
        final body = find.byKey(Key('inspector-group-body-$id'));
        expect(header, findsOneWidget);
        expect(body, findsOneWidget);
        expect(tester.getSize(header).height, greaterThanOrEqualTo(48.0));
      }
    },
  );

  testWidgets(
    'T2: single group collapse and toggle-all collapse/expand work cleanly inline',
    (tester) async {
      final session = DesktopWorkbenchSession();

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动效',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collapse only blur-filter
      await tester.ensureVisible(
        find.byKey(const Key('inspector-group-blur-filter')),
      );
      await tester.tap(find.byKey(const Key('inspector-group-blur-filter')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('inspector-group-body-blur-filter')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('inspector-group-body-transitions')),
        findsOneWidget,
      );

      // Collapse all
      await tester.ensureVisible(
        find.byKey(const Key('inspector-groups-toggle-all')),
      );
      await tester.tap(find.byKey(const Key('inspector-groups-toggle-all')));
      await tester.pumpAndSettle();

      for (final id in groupIds) {
        expect(find.byKey(Key('inspector-group-body-$id')), findsNothing);
      }

      // Expand all
      await tester.tap(find.byKey(const Key('inspector-groups-toggle-all')));
      await tester.pumpAndSettle();

      for (final id in groupIds) {
        expect(find.byKey(Key('inspector-group-body-$id')), findsOneWidget);
      }
    },
  );

  testWidgets(
    'T3: Chinese & English keyword search filters groups, shows honest empty state, and clear button restores all 6 groups',
    (tester) async {
      final session = DesktopWorkbenchSession();

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动效',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final searchFinder = find.byKey(const Key('inspector-motion-search'));

      // Chinese keyword
      await tester.enterText(searchFinder, '模糊');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('inspector-group-blur-filter')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('inspector-group-transitions')),
        findsNothing,
      );

      // English keyword
      await tester.enterText(searchFinder, 'blur');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('inspector-group-blur-filter')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('inspector-group-matting-mask')),
        findsNothing,
      );

      // Honest empty state
      await tester.enterText(searchFinder, 'zzz-no-match');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('inspector-motion-search-empty')),
        findsOneWidget,
      );

      // Clear button restores all 6 groups
      final clearBtn = find.byKey(const Key('inspector-motion-search-clear'));
      expect(clearBtn, findsOneWidget);
      expect(tester.getSize(clearBtn).width, greaterThanOrEqualTo(48.0));
      expect(tester.getSize(clearBtn).height, greaterThanOrEqualTo(48.0));
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      for (final id in groupIds) {
        expect(find.byKey(Key('inspector-group-$id')), findsOneWidget);
      }
    },
  );

  testWidgets(
    'T4: 动态字幕 tab shows localized Chinese labels while preserving ValueKey and controller keys',
    (tester) async {
      final session = DesktopWorkbenchSession();

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动态字幕',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('主字幕文本'), findsOneWidget);
      expect(find.text('副字幕文本（双语）'), findsOneWidget);
      expect(find.text('主字幕语言代码（如 zh）'), findsOneWidget);
      expect(find.text('副字幕语言代码（如 en）'), findsOneWidget);

      expect(find.text('primaryText'), findsNothing);
      expect(find.text('secondaryText'), findsNothing);
      expect(find.text('primaryLanguage'), findsNothing);
      expect(find.text('secondaryLanguage'), findsNothing);

      final primaryField = find.byKey(
        ValueKey('${session.professional.clipId}-primaryText'),
      );
      expect(primaryField, findsOneWidget);
      await tester.enterText(primaryField, '你好剪辑台');
      await tester.pumpAndSettle();
      expect(session.professional.text('primaryText', ''), '你好剪辑台');
    },
  );
}
