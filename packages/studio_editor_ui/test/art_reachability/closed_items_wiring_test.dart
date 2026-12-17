import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/closed_items_entry_shell.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_timeline.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

ProjectDocument _av() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return ProjectDocument.fromJson(d);
}

({ProjectDocument project, String nestId}) _nestedProject() {
  var serial = 0;
  final versions = <String, int>{};
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
        p,
        op,
        newId: () => 'wire-${serial++}',
        nextVersion: (id) =>
            '${versions.update(id, (v) => v + 1, ifAbsent: () => 10)}',
      );
  var p = _av();
  String videoId() {
    for (final t in p.toJson()['sequences'][0]['tracks']) {
      if (t['kind'] != 'video') continue;
      for (final c in t['items']) {
        if (c['source'] != null) return c['id'] as String;
      }
    }
    throw StateError('no video');
  }

  final id = videoId();
  p = edit(p, SplitClip(id, Q.of(1), 'mid'));
  p = edit(p, MakeCompound([id, 'mid'], 'seq-wire-child', 'Child'));
  String nestId() {
    for (final t in p.toJson()['sequences'][0]['tracks']) {
      if (t['kind'] != 'video') continue;
      for (final c in t['items']) {
        if (c['source'] != null && c['source']['kind'] == 'sequence') {
          return c['id'] as String;
        }
      }
    }
    throw StateError('no nest');
  }

  return (project: p, nestId: nestId());
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1400, 900));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'inspector enter nested replaces timeline area with openNested summary',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final built = _nestedProject();
      session.professional.bindNleDocument(built.project);
      final platform = ClosedItemsPlatform.linux;

      await _pump(
        tester,
        AnimatedBuilder(
          animation: Listenable.merge([session, session.closedItems]),
          builder: (context, _) {
            final nested = session.closedItems.nested;
            return Row(
              children: [
                SizedBox(
                  width: 360,
                  child: ProfessionalInspector(
                    controller: session.professional,
                    tab: '动效',
                    closedItemsPlatform: platform,
                  ),
                ),
                Expanded(
                  child: nested == null
                      ? const Center(
                          child: Text('parent-timeline', key: Key('parent-tl')),
                        )
                      : NestedTimelineBreadcrumbSurface(
                          state: nested,
                          platform: platform,
                          onReturn: session.closedItems.returnToParent,
                        ),
                ),
              ],
            );
          },
        ),
      );

      expect(find.byKey(const Key('parent-tl')), findsOneWidget);
      expect(find.byKey(const Key('closed-enter-nested')), findsOneWidget);
      await tester.tap(find.byKey(const Key('closed-enter-nested')));
      await tester.pump();
      expect(find.byKey(const Key('closed-nested-surface')), findsOneWidget);
      expect(find.byKey(const Key('closed-nested-readonly-body')), findsOneWidget);
      expect(find.byKey(const Key('closed-nested-summary-head')), findsOneWidget);
      expect(find.textContaining('子时间线只读内容'), findsNothing);
      expect(session.closedItems.nestedMarksPersistableEdit, isFalse);
      expect(find.byType(AlertDialog), findsNothing);
      // Legacy toggles remain visible but cannot be opened or write the curve.
      final reverse = tester.widget<SwitchListTile>(
        find.byKey(const Key('closed-legacy-reverse-disabled')),
      );
      final freeze = tester.widget<SwitchListTile>(
        find.byKey(const Key('closed-legacy-freeze-disabled')),
      );
      expect(reverse.onChanged, isNull);
      expect(freeze.onChanged, isNull);
      expect(reverse.value, isFalse);
      expect(freeze.value, isFalse);
      await tester.tap(find.byKey(const Key('closed-legacy-reverse-disabled')));
      await tester.tap(find.byKey(const Key('closed-legacy-freeze-disabled')));
      await tester.pump();
      expect(session.professional.ramp.reverse, isFalse);
      expect(session.professional.ramp.freezes, isEmpty);
    },
  );

  testWidgets('editing-bay transition capsule opens in-page cut panel', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await _pump(
      tester,
      SizedBox(
        height: 320,
        child: WorkbenchTimeline(controller: controller),
      ),
    );
    expect(find.byKey(const Key('workbench-transition-tx-v1-dissolve')), findsOneWidget);
    await tester.tap(find.byKey(const Key('workbench-transition-tx-v1-dissolve')));
    await tester.pump();
    expect(find.byKey(const Key('closed-cut-transition-panel')), findsOneWidget);
    expect(find.byKey(const Key('closed-cut-no-conflict-note')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('Windows and Android resolve without claiming six-end pass from Linux kind', () {
    final win = ClosedItemsPlatformX.resolve(
      kind: StudioPlatformUxKind.linuxDesktop,
      targetPlatform: TargetPlatform.windows,
      interaction: DesktopInteractionPlatform.windows,
    );
    final andy = ClosedItemsPlatformX.resolve(
      kind: StudioPlatformUxKind.mobileCompact,
      targetPlatform: TargetPlatform.android,
    );
    expect(win, ClosedItemsPlatform.windows);
    expect(andy, ClosedItemsPlatform.android);
    expect(win == ClosedItemsPlatform.linux, isFalse);
  });
}
