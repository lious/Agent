import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_hub.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_monitor.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

void main() {
  CreationDraftsController seedDrafts() => CreationDraftsController(
    seed: [
      CreationDraft(
        id: 'draft-demo-1',
        title: '产品开箱预告',
        kind: CreationDraftKind.marketing,
        updatedAt: DateTime(2026, 12, 19, 10, 0),
      ),
      CreationDraft(
        id: 'draft-demo-2',
        title: '周末短片草稿',
        kind: CreationDraftKind.video,
        updatedAt: DateTime(2026, 12, 19, 11, 0),
      ),
    ],
  );

  Widget wrapHub({
    required CreationDraftsController drafts,
    required StudioPlatformUxProfile profile,
    ValueChanged<CreationDraft>? onOpenDraft,
  }) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: CreationHubScreen(
          drafts: drafts,
          profile: profile,
          onOpenDraft: onOpenDraft ?? (_) {},
          onHubAction: (_) {},
          onOpenSettings: () {},
        ),
      ),
    );
  }

  group('UI Batch 39: CreationHub inline draft actions & workbench tokens', () {
    testWidgets(
      'T1: draft menu opens inline without modal Dialog and toggles closed',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final drafts = seedDrafts();
        addTearDown(drafts.dispose);
        CreationDraft? opened;
        await tester.pumpWidget(
          wrapHub(
            drafts: drafts,
            profile: StudioPlatformUxProfile.resolve(width: 1280),
            onOpenDraft: (d) => opened = d,
          ),
        );

        final menuBtn = find.byKey(
          const Key('creation-hub-draft-menu-draft-demo-1'),
        );
        await tester.ensureVisible(menuBtn);
        await tester.tap(menuBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('creation-hub-inline-draft-panel-draft-demo-1')),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(find.byKey(const Key('draft-menu-open')), findsOneWidget);
        expect(find.byKey(const Key('draft-menu-rename')), findsOneWidget);
        expect(find.byKey(const Key('draft-menu-duplicate')), findsOneWidget);
        expect(find.byKey(const Key('draft-menu-delete')), findsOneWidget);

        await tester.tap(find.byKey(const Key('creation-hub-inline-cancel')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('creation-hub-inline-draft-panel-draft-demo-1')),
          findsNothing,
        );

        await tester.tap(menuBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('draft-menu-open')));
        await tester.pumpAndSettle();
        expect(opened?.id, 'draft-demo-1');
        expect(
          find.byKey(const Key('creation-hub-inline-draft-panel-draft-demo-1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T2: inline rename edits title with zero Dialog and closes on confirm',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final drafts = seedDrafts();
        addTearDown(drafts.dispose);
        await tester.pumpWidget(
          wrapHub(
            drafts: drafts,
            profile: StudioPlatformUxProfile.resolve(width: 1280),
          ),
        );

        final menuBtn = find.byKey(
          const Key('creation-hub-draft-menu-draft-demo-1'),
        );
        await tester.ensureVisible(menuBtn);
        await tester.tap(menuBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('draft-menu-rename')));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsNothing);
        expect(
          find.byKey(const Key('creation-hub-rename-field')),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const Key('creation-hub-rename-field')),
          '页内重命名工程',
        );
        await tester.tap(find.byKey(const Key('creation-hub-rename-confirm')));
        await tester.pumpAndSettle();

        expect(
          drafts.drafts.any(
            (d) => d.id == 'draft-demo-1' && d.title == '页内重命名工程',
          ),
          isTrue,
        );
        expect(
          find.byKey(const Key('creation-hub-inline-draft-panel-draft-demo-1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T3: inline delete confirmation supports cancel and confirm without Dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final drafts = seedDrafts();
        addTearDown(drafts.dispose);
        final before = drafts.drafts.length;
        await tester.pumpWidget(
          wrapHub(
            drafts: drafts,
            profile: StudioPlatformUxProfile.resolve(width: 1280),
          ),
        );

        final menuBtn = find.byKey(
          const Key('creation-hub-draft-menu-draft-demo-1'),
        );
        await tester.ensureVisible(menuBtn);
        await tester.tap(menuBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('draft-menu-delete')));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsNothing);
        expect(
          find.byKey(const Key('creation-hub-confirm-delete')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('creation-hub-inline-cancel')));
        await tester.pumpAndSettle();
        expect(drafts.drafts.length, before);

        await tester.tap(menuBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('draft-menu-delete')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('creation-hub-confirm-delete')));
        await tester.pumpAndSettle();

        expect(drafts.drafts.length, before - 1);
        expect(drafts.drafts.any((d) => d.id == 'draft-demo-1'), isFalse);
      },
    );

    testWidgets(
      'T4: compact phone layout (390x844) has no overflow and >=48dp touch targets',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final drafts = seedDrafts()..setSection(CreationHubSection.drafts);
        addTearDown(drafts.dispose);
        await tester.pumpWidget(
          wrapHub(
            drafts: drafts,
            profile: StudioPlatformUxProfile.resolve(width: 390),
          ),
        );

        final menuBtn = find.byKey(
          const Key('creation-hub-draft-menu-draft-demo-1'),
        );
        await tester.ensureVisible(menuBtn);
        await tester.tap(menuBtn);
        await tester.pumpAndSettle();

        for (final keyName in const [
          'draft-menu-open',
          'draft-menu-rename',
          'draft-menu-duplicate',
          'draft-menu-delete',
          'creation-hub-inline-cancel',
        ]) {
          final size = tester.getSize(find.byKey(Key(keyName)));
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName width must be >= 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName height must be >= 48dp',
          );
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T5: WorkbenchProgramMonitor uses EditingBayTokens.canvas in dark mode',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = StudioWorkbenchController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: WorkbenchProgramMonitor(controller: controller),
            ),
          ),
        );

        final monitorMaterial = tester.widget<Material>(
          find.byKey(const Key('workbench-program-monitor')),
        );
        expect(monitorMaterial.color, const Color(EditingBayTokens.canvas));
      },
    );
  });
}
