import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/closed_items_entry_shell.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:flutter/foundation.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

ProjectDocument _av() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return ProjectDocument.fromJson(d);
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(1200, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(theme: ThemeData(splashFactory: NoSplash.splashFactory), home: Scaffold(body: child)));
  await tester.pump();
}

void main() {
  test('six platforms list hover and touch rules separately', () {
    expect(ClosedItemsPlatform.macOS.usesHover, isTrue);
    expect(ClosedItemsPlatform.windows.usesHover, isTrue);
    expect(ClosedItemsPlatform.linux.usesHover, isTrue);
    expect(ClosedItemsPlatform.web.usesHover, isTrue);
    expect(ClosedItemsPlatform.iOS.usesHover, isFalse);
    expect(ClosedItemsPlatform.android.usesHover, isFalse);
    expect(ClosedItemsPlatform.iOS.minTouchTarget, minTouchLogicalPx);
    expect(ClosedItemsPlatform.android.minTouchTarget, minTouchLogicalPx);
    expect(minTouchLogicalPx, 48);
  });

  test('resolve keeps Windows and Android distinct from UX kind collapse', () {
    expect(
      ClosedItemsPlatformX.resolve(
        kind: StudioPlatformUxKind.linuxDesktop,
        targetPlatform: TargetPlatform.windows,
      ),
      ClosedItemsPlatform.windows,
    );
    expect(
      ClosedItemsPlatformX.resolve(
        kind: StudioPlatformUxKind.linuxDesktop,
        targetPlatform: TargetPlatform.linux,
      ),
      ClosedItemsPlatform.linux,
    );
    expect(
      ClosedItemsPlatformX.resolve(
        kind: StudioPlatformUxKind.mobileCompact,
        targetPlatform: TargetPlatform.android,
      ),
      ClosedItemsPlatform.android,
    );
    expect(
      ClosedItemsPlatformX.resolve(
        kind: StudioPlatformUxKind.mobileCompact,
        targetPlatform: TargetPlatform.iOS,
      ),
      ClosedItemsPlatform.iOS,
    );
  });

  testWidgets('speed curve expands in-page with honest reverse/freeze/smooth codes', (
    tester,
  ) async {
    final c = ClosedItemsEntryController();
    addTearDown(c.dispose);
    await _pump(
      tester,
      child: ClosedItemsEntryShell(
        controller: c,
        platform: ClosedItemsPlatform.linux,
      ),
    );
    expect(find.byKey(const Key('closed-speed-curve-entry')), findsOneWidget);
    await tester.tap(find.byKey(const Key('closed-speed-curve-expand')));
    await tester.pump();
    expect(find.byKey(const Key('closed-speed-reverse-code')), findsOneWidget);
    expect(find.text(retimeDirectionUnsupported), findsWidgets);
    expect(find.byKey(const Key('closed-speed-freeze-code')), findsOneWidget);
    expect(find.byKey(const Key('closed-speed-smooth-code')), findsOneWidget);
    expect(find.text(speedP2NotPositiveRate), findsWidgets);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('auto-close shows AUTO_CLOSE_NOT_INVENTED; ordinary modes stay selectable', (
    tester,
  ) async {
    final c = ClosedItemsEntryController();
    addTearDown(c.dispose);
    var mode = 'reject';
    await _pump(
      tester,
      child: AnimatedBuilder(
        animation: c,
        builder: (_, __) => ClosedItemsEntryShell(
          controller: c,
          platform: ClosedItemsPlatform.web,
          moveMode: mode,
          onMoveModeSelected: (m) => mode = m,
        ),
      ),
    );
    expect(find.byKey(const Key('closed-move-mode-reject')), findsOneWidget);
    expect(find.byKey(const Key('closed-move-mode-overwrite')), findsOneWidget);
    expect(find.byKey(const Key('closed-move-mode-insert')), findsOneWidget);
    expect(find.byKey(const Key('closed-move-mode-auto-close-code')), findsOneWidget);
    expect(find.text(autoCloseNotInvented), findsOneWidget);
    await tester.tap(find.byKey(const Key('closed-move-mode-insert')));
    await tester.pump();
    expect(mode, 'insert');
  });

  testWidgets('enter nested opens in-page readonly breadcrumb, not a dialog', (
    tester,
  ) async {
    final c = ClosedItemsEntryController();
    addTearDown(c.dispose);
    // Build a nest via MakeCompound so openNested has a target.
    var serial = 0;
    final versions = <String, int>{};
    ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
      p,
      op,
      newId: () => 'ui-${serial++}',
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
    p = edit(p, MakeCompound([id, 'mid'], 'seq-ui-child', 'Child'));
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

    final nest = nestId();
    await _pump(
      tester,
      child: ClosedItemsEntryShell(
        controller: c,
        platform: ClosedItemsPlatform.macOS,
        onEnterNested: () => c.enterNestedReadonly(project: p, nestClipId: nest),
      ),
    );
    expect(find.byKey(const Key('closed-enter-nested')), findsOneWidget);
    expect(find.byKey(const Key('closed-nested-readonly-note')), findsOneWidget);
    await tester.tap(find.byKey(const Key('closed-enter-nested')));
    await tester.pump();
    expect(find.byKey(const Key('closed-nested-surface')), findsOneWidget);
    expect(find.byKey(const Key('closed-nested-readonly-chip')), findsOneWidget);
    expect(find.byKey(const Key('closed-nested-readonly-body')), findsOneWidget);
    expect(find.byKey(const Key('closed-nested-summary-head')), findsOneWidget);
    expect(find.textContaining('子时间线只读内容'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.nestedMarksPersistableEdit, isFalse);
    expect(c.nested?.sequence['id'], isNotNull);
    await tester.tap(find.byKey(const Key('closed-nested-breadcrumb-parent')));
    await tester.pump();
    expect(find.byKey(const Key('closed-items-entry-shell')), findsOneWidget);
  });

  testWidgets('cut point opens in-page transition area without conflict choices', (
    tester,
  ) async {
    final c = ClosedItemsEntryController();
    addTearDown(c.dispose);
    c.openCutTransition('cut-1');
    await _pump(
      tester,
      child: ClosedItemsEntryShell(
        controller: c,
        platform: ClosedItemsPlatform.iOS,
      ),
    );
    expect(find.byKey(const Key('closed-cut-transition-panel')), findsOneWidget);
    expect(find.byKey(const Key('closed-cut-no-conflict-note')), findsOneWidget);
    expect(find.textContaining('不预选'), findsOneWidget);
    expect(find.textContaining('边界冻结'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    final close = find.byKey(const Key('closed-cut-transition-close'));
    final box = tester.getSize(close);
    expect(box.width >= 48 || box.height >= 48, isTrue);
  });

  testWidgets('keyframes honesty note keeps channel coloring scope', (tester) async {
    final c = ClosedItemsEntryController();
    addTearDown(c.dispose);
    await _pump(
      tester,
      child: ClosedItemsEntryShell(
        controller: c,
        platform: ClosedItemsPlatform.android,
      ),
    );
    expect(find.byKey(const Key('closed-keyframes-honesty')), findsOneWidget);
    expect(find.textContaining('workbench-keyframes-expand'), findsOneWidget);
    expect(find.textContaining('不定空行'), findsOneWidget);
  });
}
