import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/panel_edit_session_bar.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_history_facade.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// Group A #1 (Undo/Redo) CapCut / Adobe alignment:
/// panel-session shortcut routing to local undo/redo, PanelEditSessionBar
/// local undo/redo buttons, and semantic history labels.
/// Cloud Linux static + serial widget test scope only.

double _gain(DesktopWorkbenchSession s, String id) =>
    s.clips.firstWhere((c) => c.id == id).gainDb;

Widget _host(Widget child) => MaterialApp(
  theme: EditingBayTokens.themeData(),
  home: Scaffold(
    backgroundColor: const Color(EditingBayTokens.canvas),
    body: Align(alignment: Alignment.topCenter, child: child),
  ),
);

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('Group A #1 panel shortcut routing & semantic history', () {
    test('T1: Cmd/Ctrl+Z and redo shortcuts route to the panel local stack', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final globalDepth = s.undoDepth;

      s.beginPanelSession(label: '调色');
      s.setClipGain('clip-a1', -3.0);
      s.setClipGain('clip-a1', -6.0);
      expect(s.panelLocalUndoDepth, 2);
      expect(s.panelLocalRedoDepth, 0);
      expect(s.canUndoActiveScope, isTrue);
      expect(s.canRedoActiveScope, isFalse);

      s.handleShortcut(DesktopShortcutId.undo);
      expect(_gain(s, 'clip-a1'), -3.0);
      expect(s.panelLocalUndoDepth, 1);
      expect(s.panelLocalRedoDepth, 1);
      expect(s.canRedoActiveScope, isTrue);
      expect(s.hasActivePanelSession, isTrue);
      expect(s.undoDepth, globalDepth, reason: 'global stack untouched');

      s.handleShortcut(DesktopShortcutId.undo);
      expect(_gain(s, 'clip-a1'), 0.0);
      expect(s.panelLocalUndoDepth, 0);
      expect(s.canUndoActiveScope, isFalse);

      s.handleShortcut(DesktopShortcutId.redo);
      expect(_gain(s, 'clip-a1'), -3.0);
      s.handleShortcut(DesktopShortcutId.redo);
      expect(_gain(s, 'clip-a1'), -6.0);
      expect(s.panelLocalRedoDepth, 0);
      expect(s.undoDepth, globalDepth);
    });

    test('T1b: outside a panel session shortcuts keep global undo/redo', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.setClipGain('clip-a1', -4.0);
      expect(s.canUndoActiveScope, isTrue);
      s.handleShortcut(DesktopShortcutId.undo);
      expect(_gain(s, 'clip-a1'), 0.0);
      expect(s.canRedoActiveScope, isTrue);
      s.handleShortcut(DesktopShortcutId.redo);
      expect(_gain(s, 'clip-a1'), -4.0);
      expect(s.undoActiveScope(), isTrue);
      expect(_gain(s, 'clip-a1'), 0.0);
      expect(s.undoActiveScope(), isFalse);
      expect(s.redoActiveScope(), isTrue);
      expect(_gain(s, 'clip-a1'), -4.0);
      expect(s.redoActiveScope(), isFalse);
    });

    test('T2: empty local stack never penetrates the global stack; direct '
        'undo()/redo() stay fail-closed during a panel session', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.setClipGain('clip-a1', -2.0);
      s.setClipGain('clip-v1', -5.0);
      s.undo();
      expect(s.undoDepth, 1);
      expect(s.redoDepth, 1);

      s.beginPanelSession(label: '音频');
      expect(s.panelLocalUndoDepth, 0);
      expect(s.canUndoActiveScope, isFalse);
      expect(s.canRedoActiveScope, isFalse);
      expect(s.undoActiveScope(), isFalse);
      expect(s.redoActiveScope(), isFalse);
      s.handleShortcut(DesktopShortcutId.undo);
      s.handleShortcut(DesktopShortcutId.redo);
      expect(_gain(s, 'clip-a1'), -2.0);
      expect(_gain(s, 'clip-v1'), 0.0);
      expect(s.undoDepth, 1, reason: 'global undo not penetrated');
      expect(s.redoDepth, 1, reason: 'global redo not penetrated');

      // Direct global calls remain fail-closed even with local steps.
      s.setClipGain('clip-a1', -9.0);
      expect(s.panelLocalUndoDepth, 1);
      s.undo();
      s.redo();
      expect(_gain(s, 'clip-a1'), -9.0);
      expect(s.panelLocalUndoDepth, 1);
      expect(s.undoDepth, 1);
      expect(s.redoDepth, 1);
      expect(s.hasActivePanelSession, isTrue);
    });

    test('T3: panel local undo/redo keep playhead (LP-10/LP-11), sync '
        'pre-render segments, notify history restore and set editMessage', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.syncPreRenderSegmentsFromTimeline(notify: false);
      expect(s.preRenderSegments, isNotEmpty);
      s.preRenderSegments = [
        for (final seg in s.preRenderSegments)
          seg.copyWith(status: TimelinePreRenderStatus.valid),
      ];

      s.beginPanelSession(label: '音频增益');
      s.setClipGain('clip-a1', -12.0);
      s.syncPreRenderSegmentsFromTimeline(notify: false);
      final staleAfterEdit = s.preRenderSegments
          .firstWhere((seg) => seg.id == 'seg-clip-a1')
          .status;
      expect(staleAfterEdit, isNot(TimelinePreRenderStatus.valid));

      var restored = 0;
      s.addHistoryRestoreListener(() => restored++);

      s.playheadUs = 4500000;
      s.panelLocalUndo();
      expect(_gain(s, 'clip-a1'), 0.0);
      expect(s.playheadUs, 4500000, reason: 'LP-10: local undo keeps playhead');
      expect(restored, 1);
      expect(s.editMessage, '已撤销面板内修改（剩余 0 步）');
      expect(
        s.preRenderSegments.firstWhere((seg) => seg.id == 'seg-clip-a1').status,
        TimelinePreRenderStatus.valid,
        reason: 'local undo re-syncs pre-render fingerprints',
      );

      s.playheadUs = 2000000;
      s.panelLocalRedo();
      expect(_gain(s, 'clip-a1'), -12.0);
      expect(s.playheadUs, 2000000, reason: 'LP-11: local redo keeps playhead');
      expect(restored, 2);
      expect(s.editMessage, '已重做面板内修改（剩余 0 步）');
      expect(
        s.preRenderSegments.firstWhere((seg) => seg.id == 'seg-clip-a1').status,
        isNot(TimelinePreRenderStatus.valid),
      );

      // Shortcut path shares the same local undo behaviour.
      s.handleShortcut(DesktopShortcutId.undo);
      expect(_gain(s, 'clip-a1'), 0.0);
      expect(restored, 3);
    });

    test('T4: historyTimelineEntries shows semantic action labels with '
        'fallback, preserved across undo/redo and multi-step jumps', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      s.setClipGain('clip-v1', -1.0); // unnamed snapshot
      s.beginPanelSession(label: '调色');
      s.setClipGain('clip-a1', -6.0);
      expect(s.applyPanelSession(), isTrue);
      expect(
        s.runEditTransaction('批量字幕对齐', () {
          s.setClipGain('clip-v2', -3.0);
        }),
        isTrue,
      );
      s.beginPanelSession(label: '   ');
      s.setClipGain('clip-v2', -4.0);
      expect(s.applyPanelSession(), isTrue);

      var labels = s.historyTimelineEntries.map((e) => e.label).toList();
      expect(labels.length, 5);
      expect(labels[0], startsWith('撤销步 #1（'));
      expect(labels[1], startsWith('调色面板应用（'));
      expect(labels[2], startsWith('批量字幕对齐（'));
      expect(labels[3], startsWith('面板编辑应用（'));
      expect(labels[1], contains('片段 / '));

      s.undo();
      s.undo();
      labels = s.historyTimelineEntries.map((e) => e.label).toList();
      var redoLabels = s.historyTimelineEntries
          .where((e) => e.isRedo)
          .map((e) => e.label)
          .toList();
      expect(redoLabels.length, 2);
      // Redo entries are listed next-redo first.
      expect(redoLabels[0], startsWith('重做：批量字幕对齐（'));
      expect(redoLabels[1], startsWith('重做：面板编辑应用（'));
      expect(labels[1], startsWith('调色面板应用（'));

      s.undo();
      s.undo();
      redoLabels = s.historyTimelineEntries
          .where((e) => e.isRedo)
          .map((e) => e.label)
          .toList();
      expect(redoLabels.length, 4);
      expect(redoLabels.first, startsWith('重做步 #1（'));
      expect(redoLabels[1], startsWith('重做：调色面板应用（'));

      expect(s.jumpToHistoryIndex(4), isTrue);
      labels = s.historyTimelineEntries.map((e) => e.label).toList();
      expect(labels[1], startsWith('调色面板应用（'));
      expect(labels[2], startsWith('批量字幕对齐（'));
      expect(labels[3], startsWith('面板编辑应用（'));
      expect(s.jumpToHistoryIndex(2), isTrue);
      expect(_gain(s, 'clip-v2'), 0.0);
      redoLabels = s.historyTimelineEntries
          .where((e) => e.isRedo)
          .map((e) => e.label)
          .toList();
      expect(redoLabels[0], startsWith('重做：批量字幕对齐（'));
    });

    testWidgets('T5: PanelEditSessionBar optional local undo/redo buttons on '
        'desktop and mobile viewports', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        for (final (size, compact) in const <(Size, bool)>[
          (Size(1280, 800), false),
          (Size(390, 844), true),
        ]) {
          _setViewport(tester, size);
          var undoTaps = 0;
          var redoTaps = 0;
          await tester.pumpWidget(
            _host(
              SizedBox(
                width: size.width,
                child: PanelEditSessionBar(
                  label: '调色',
                  opCount: 2,
                  hasChanges: true,
                  compact: compact,
                  onCancel: () {},
                  onApply: () {},
                  localUndoDepth: 2,
                  localRedoDepth: 0,
                  onLocalUndo: () => undoTaps++,
                  onLocalRedo: () => redoTaps++,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'overflow at $size');

          final undoFinder = find.byKey(PanelEditSessionBar.localUndoButtonKey);
          final redoFinder = find.byKey(PanelEditSessionBar.localRedoButtonKey);
          expect(undoFinder, findsOneWidget);
          expect(redoFinder, findsOneWidget);
          for (final f in [undoFinder, redoFinder]) {
            final sz = tester.getSize(f);
            expect(sz.width, greaterThanOrEqualTo(48));
            expect(sz.height, greaterThanOrEqualTo(48));
          }
          expect(
            find.byKey(const Key('panel-session-cancel-btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('panel-session-apply-btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(PanelEditSessionBar.statusBadgeKey),
            findsOneWidget,
          );

          await tester.tap(undoFinder);
          await tester.pump();
          expect(undoTaps, 1);
          await tester.tap(redoFinder, warnIfMissed: false);
          await tester.pump();
          expect(redoTaps, 0, reason: 'redo disabled when localRedoDepth == 0');

          final undoSem = tester.getSemantics(undoFinder);
          expect(undoSem.label, contains('撤回'));
        }
      } finally {
        semantics.dispose();
      }

      // Backward compatible: default parameters render no local buttons.
      await tester.pumpWidget(
        _host(
          PanelEditSessionBar(
            label: '调色',
            opCount: 1,
            hasChanges: true,
            compact: false,
            onCancel: () {},
            onApply: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(PanelEditSessionBar.localUndoButtonKey), findsNothing);
      expect(find.byKey(PanelEditSessionBar.localRedoButtonKey), findsNothing);
      final summary = PanelEditSessionBar(
        label: '调色',
        opCount: 1,
        hasChanges: true,
        compact: false,
        onCancel: () {},
        onApply: () {},
      ).buildDeterministicSummaryText();
      expect(summary, contains('panelEditSession.label=调色'));
      expect(summary, contains('opCount=1'));
    });

    test('T6: DesktopSessionHistoryFacade forwards scope routing and red-line '
        'static scan', () async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final facade = DesktopSessionHistoryFacade(s);
      s.beginPanelSession(label: '蒙版');
      s.setClipGain('clip-a1', -3.0);
      expect(facade.panelLocalUndoDepth, 1);
      expect(facade.panelLocalRedoDepth, 0);
      expect(facade.canPanelLocalUndo, isTrue);
      expect(facade.canUndoActiveScope, isTrue);
      expect(await facade.undoActiveScope(), isTrue);
      expect(_gain(s, 'clip-a1'), 0.0);
      expect(facade.panelLocalRedoDepth, 1);
      expect(facade.canPanelLocalRedo, isTrue);
      expect(facade.canRedoActiveScope, isTrue);
      expect(await facade.redoActiveScope(), isTrue);
      expect(_gain(s, 'clip-a1'), -3.0);
      expect(await facade.redoActiveScope(), isFalse);

      for (final path in [
        'lib/panel_edit_session_bar.dart',
        'lib/workbench_history_facade.dart',
        'lib/workbench_session.dart',
      ]) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: path);
        final src = file.readAsStringSync();
        for (final banned in [
          'package:flutter/material.dart',
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'Color(0x',
          'DateTime.now',
          'Timer.',
        ]) {
          if (path == 'lib/workbench_session.dart' &&
              banned == 'DateTime.now') {
            continue; // pre-existing pre-render timestamp, not added here
          }
          expect(src, isNot(contains(banned)), reason: '$path: $banned');
        }
      }
      final bar = File('lib/panel_edit_session_bar.dart').readAsStringSync();
      expect(bar, contains('package:material_ui/material_ui.dart'));
      expect(bar, contains('EditingBayTokens'));
      expect(bar, contains('MergeSemantics'));
    });
  });
}
