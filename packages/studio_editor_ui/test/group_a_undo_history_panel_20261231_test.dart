import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/undo_history_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void _performUndoableEdit(
  DesktopWorkbenchSession session, {
  required String clipId,
  required String label,
  required String message,
  required int startUs,
}) {
  final trackId = session.tracks.first.id;
  final nextClips = <WorkbenchClip>[
    ...session.clips,
    WorkbenchClip(
      id: clipId,
      label: label,
      trackId: trackId,
      startUs: startUs,
      durationUs: 1000000,
    ),
  ];
  session.commitProfessional(
    Map<String, dynamic>.from(session.professional.data),
    clips: nextClips,
    message: message,
  );
}

Widget _wrapPanel(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: Align(
        alignment: Alignment.topCenter,
        child: child,
      ),
    ),
  );
}

void main() {
  group('Group A #1 / Group B #2: UndoHistoryPanel & multi-step jump', () {
    testWidgets(
      'T1: renders chronological history entries and highlights current step',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        _performUndoableEdit(
          session,
          clipId: 'hist-c1',
          label: '片段 1',
          message: '添加片段 1',
          startUs: 1000000,
        );
        _performUndoableEdit(
          session,
          clipId: 'hist-c2',
          label: '片段 2',
          message: '添加片段 2',
          startUs: 2000000,
        );
        _performUndoableEdit(
          session,
          clipId: 'hist-c3',
          label: '片段 3',
          message: '添加片段 3',
          startUs: 3000000,
        );

        final entries = session.historyTimelineEntries;
        expect(entries.length, 4);
        expect(session.currentHistoryIndex, 3);
        expect(entries[3].isCurrent, isTrue);
        expect(entries[3].isRedo, isFalse);
        expect(entries[0].isCurrent, isFalse);
        expect(entries[0].isRedo, isFalse);

        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapPanel(UndoHistoryPanel(session: session)),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(UndoHistoryPanel.panelKey), findsOneWidget);
          expect(find.byKey(UndoHistoryPanel.statusBadgeKey), findsOneWidget);
          for (var i = 0; i < 4; i++) {
            expect(
              find.byKey(UndoHistoryPanel.stepItemKeyFor(i)),
              findsOneWidget,
            );
          }

          final currentSemantics = tester.getSemantics(
            find.byKey(UndoHistoryPanel.stepItemKeyFor(3)),
          );
          expect(currentSemantics.flagsCollection.isSelected, Tristate.isTrue);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T2: multi-step jump backward and forward restores exact document state',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        _performUndoableEdit(
          session,
          clipId: 'jump-c1',
          label: '片段 A',
          message: '步 1',
          startUs: 1000000,
        );
        final clipCountAtStep1 = session.clips.length;
        _performUndoableEdit(
          session,
          clipId: 'jump-c2',
          label: '片段 B',
          message: '步 2',
          startUs: 2000000,
        );
        _performUndoableEdit(
          session,
          clipId: 'jump-c3',
          label: '片段 C',
          message: '步 3',
          startUs: 3000000,
        );
        final clipCountAtStep3 = session.clips.length;

        await tester.pumpWidget(
          _wrapPanel(UndoHistoryPanel(session: session)),
        );
        await tester.pumpAndSettle();

        final step1Finder = find.byKey(UndoHistoryPanel.stepItemKeyFor(1));
        await tester.ensureVisible(step1Finder);
        await tester.tap(step1Finder);
        await tester.pumpAndSettle();

        expect(session.undoDepth, 1);
        expect(session.redoDepth, 2);
        expect(session.currentHistoryIndex, 1);
        expect(session.clips.length, clipCountAtStep1);
        expect(session.clips.any((c) => c.id == 'jump-c1'), isTrue);
        expect(session.clips.any((c) => c.id == 'jump-c2'), isFalse);

        final step3Finder = find.byKey(UndoHistoryPanel.stepItemKeyFor(3));
        await tester.ensureVisible(step3Finder);
        await tester.tap(step3Finder);
        await tester.pumpAndSettle();

        expect(session.undoDepth, 3);
        expect(session.redoDepth, 0);
        expect(session.currentHistoryIndex, 3);
        expect(session.clips.length, clipCountAtStep3);
        expect(session.clips.any((c) => c.id == 'jump-c3'), isTrue);
      },
    );

    testWidgets(
      'T3: fails closed while panel edit session is active and displays liveRegion lock notice',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        _performUndoableEdit(
          session,
          clipId: 'lock-c1',
          label: '基础片段',
          message: '新增基础片段',
          startUs: 1000000,
        );
        final depthBefore = session.undoDepth;

        session.beginPanelSession(label: '调色');
        _performUndoableEdit(
          session,
          clipId: 'lock-preview',
          label: '预览步',
          message: '调色预览',
          startUs: 2000000,
        );

        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapPanel(UndoHistoryPanel(session: session)),
          );
          await tester.pumpAndSettle();

          final lockFinder = find.byKey(
            UndoHistoryPanel.panelSessionLockNoticeKey,
          );
          expect(lockFinder, findsOneWidget);
          final lockSemantics = tester.getSemantics(lockFinder);
          expect(lockSemantics.flagsCollection.isLiveRegion, isTrue);

          final jumped = session.jumpToHistoryIndex(0);
          expect(jumped, isFalse);
          expect(session.undoDepth, depthBefore);

          final undoBtnSemantics = tester.getSemantics(
            find.byKey(UndoHistoryPanel.undoOneButtonKey),
          );
          expect(undoBtnSemantics.flagsCollection.isEnabled, Tristate.isFalse);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T4: DesktopWorkbenchShell top bar toggles inline UndoHistoryPanel without modals',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            useBackgroundJsonEncode: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DesktopWorkbenchShell), findsOneWidget);
        expect(find.byKey(UndoHistoryPanel.panelKey), findsNothing);

        final toggleFinder = find.byKey(const Key('workbench-history-toggle'));
        expect(toggleFinder, findsOneWidget);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(find.byKey(UndoHistoryPanel.panelKey), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);

        final closeFinder = find.byKey(UndoHistoryPanel.closeButtonKey);
        expect(closeFinder, findsOneWidget);
        await tester.tap(closeFinder);
        await tester.pumpAndSettle();

        expect(find.byKey(UndoHistoryPanel.panelKey), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T5: zero RenderFlex overflow and >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          _performUndoableEdit(
            session,
            clipId: 'vp-c1',
            label: '视口片段 1',
            message: '视口编辑 1',
            startUs: 1000000,
          );
          _performUndoableEdit(
            session,
            clipId: 'vp-c2',
            label: '视口片段 2',
            message: '视口编辑 2',
            startUs: 2000000,
          );

          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          try {
            await tester.pumpWidget(
              _wrapPanel(
                UndoHistoryPanel(
                  session: session,
                  onClose: () {},
                  maxHeight: size.height <= 420 ? 180 : 220,
                ),
              ),
            );
            await tester.pumpAndSettle();

            for (final key in <Key>[
              UndoHistoryPanel.undoOneButtonKey,
              UndoHistoryPanel.redoOneButtonKey,
              UndoHistoryPanel.closeButtonKey,
              UndoHistoryPanel.stepItemKeyFor(0),
              UndoHistoryPanel.stepItemKeyFor(1),
            ]) {
              final box = tester.getSize(find.byKey(key));
              expect(
                box.width,
                greaterThanOrEqualTo(48.0),
                reason: 'width < 48 for $key at $size',
              );
              expect(
                box.height,
                greaterThanOrEqualTo(48.0),
                reason: 'height < 48 for $key at $size',
              );
            }
          } finally {
            FlutterError.onError = prevOnError;
            session.dispose();
          }
          expect(errors, isEmpty, reason: 'overflow or error at $size');
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test(
      'T6: static Web-safe redline guard, honesty locks, and deterministic summary',
      () {
        final file = File('lib/undo_history_panel.dart');
        expect(file.existsSync(), isTrue);
        final source = file.readAsStringSync();

        expect(
          source.contains("package:material_ui/material_ui.dart"),
          isTrue,
        );
        for (final forbidden in <String>[
          'package:flutter/material.dart',
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'Color(0x',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(
            source.contains(forbidden),
            isFalse,
            reason: 'forbidden token found: $forbidden',
          );
        }
        expect(source.contains('Clip.antiAlias'), isTrue);
        expect(source.contains('MergeSemantics'), isTrue);
        expect(source.contains('liveRegion: true'), isTrue);

        expect(
          UndoHistoryPanel.permanentHonestyLocks,
          equals(const <String, bool>{
            'persistedAcrossRestart': false,
            'sixPlatformVerified': false,
            'previewExportConsistent': false,
            'verifiedOnCloudLinuxOnly': true,
          }),
        );

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final panel = UndoHistoryPanel(session: session);
        final summary1 = panel.buildDeterministicSummaryText();
        final summary2 = panel.buildDeterministicSummaryText();
        expect(summary1, equals(summary2));
        expect(summary1, contains('undo=0'));
        expect(summary1, contains('redo=0'));
      },
    );
  });
}
