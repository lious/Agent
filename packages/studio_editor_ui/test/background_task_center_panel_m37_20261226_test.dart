import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

void _enqueueJob(
  DesktopWorkbenchSession s,
  ProfessionalWorkbenchController c,
  DateTime t0, {
  required String id,
  BackgroundTaskKind kind = BackgroundTaskKind.waveform,
}) {
  s.backgroundSchedulerClock = () => t0;
  s.refreshBackgroundSchedulerStatus();
  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: 'fp-$id',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: kind,
      targetClipId: 'clip-a',
      estimatedBytes: 1024,
      createdAt: t0,
    ),
  );
  s.refreshUi();
}

Widget _wrapPanel(
  ProfessionalWorkbenchController c, {
  ValueChanged<String>? onSummaryCopied,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: BackgroundTaskCenterPanel(
          controller: c,
          onClose: () {},
          onSummaryCopied: onSummaryCopied,
        ),
      ),
    ),
  );
}

void main() {
  final t0 = DateTime.utc(2026, 12, 26, 14, 0, 0);

  group('Slice M37: BackgroundTaskCenterPanel CapCut dark polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 5-state liveRegion statusBadgeKey & Fail-Closed hides copySummaryKey when idle',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        s.backgroundSchedulerClock = () => t0;
        s.refreshBackgroundSchedulerStatus();

        final semantics = tester.ensureSemantics();

        // State 5: idle (totalCount == 0) -> Fail-Closed hides copySummaryKey
        await tester.pumpWidget(_wrapPanel(c));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('background-task-center-panel')), findsOneWidget);
        expect(find.byKey(const Key('task-center-overall-progress')), findsOneWidget);
        expect(find.byKey(const Key('task-center-empty-filter')), findsOneWidget);
        expect(find.byKey(BackgroundTaskCenterPanel.statusBadgeKey), findsOneWidget);
        expect(find.textContaining('空闲'), findsWidgets);
        expect(find.byKey(BackgroundTaskCenterPanel.copySummaryKey), findsNothing);
        expect(
          tester.getSemantics(find.byKey(BackgroundTaskCenterPanel.statusBadgeKey)).flagsCollection.isLiveRegion,
          isTrue,
        );

        // State 3: running/queued -> copySummaryKey appears
        _enqueueJob(s, c, t0, id: 'job-run-1', kind: BackgroundTaskKind.filmstrip);
        s.backgroundScheduler.updateProgress('job-run-1', 0.4);
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(find.textContaining('运行中'), findsWidgets);
        expect(find.byKey(BackgroundTaskCenterPanel.copySummaryKey), findsOneWidget);

        // State 4: all completed -> 就绪
        s.backgroundScheduler.complete('job-run-1');
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(find.textContaining('已就绪'), findsWidgets);

        // State 2: paused / stale export warning -> 告警
        final exportId = c.enqueue(exchange.ExportPreset.h264);
        s.staleExportJobIds.add(exportId);
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(find.textContaining('告警'), findsWidgets);

        // Pause queued export so new derived task can start under R4 §3.3
        c.pauseRenderJob(exportId);
        // State 1: failed -> 异常 (highest priority)
        _enqueueJob(s, c, t0, id: 'job-fail-1', kind: BackgroundTaskKind.highResProxy);
        s.backgroundScheduler.fail('job-fail-1', 'CODEC_INIT_FAILED');
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(find.textContaining('异常'), findsWidgets);
        expect(
          tester.getSemantics(find.byKey(BackgroundTaskCenterPanel.statusBadgeKey)).flagsCollection.isLiveRegion,
          isTrue,
        );
        semantics.dispose();
      },
    );

    testWidgets(
      'T2: filter chips & action buttons expose MergeSemantics + Semantics(button, selected, enabled) and liveRegion banners',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _enqueueJob(s, c, t0, id: 'job-1', kind: BackgroundTaskKind.filmstrip);
        s.handleShortcut(DesktopShortcutId.playPause);
        s.refreshUi();

        final semantics = tester.ensureSemantics();

        await tester.pumpWidget(_wrapPanel(c));
        await tester.pumpAndSettle();

        final allFilterFinder = find.byKey(const Key('task-center-filter-all'));
        final failedFilterFinder = find.byKey(const Key('task-center-filter-failed'));
        final pauseBtnFinder = find.byKey(const Key('task-center-toggle-pause'));
        final clearBtnFinder = find.byKey(const Key('task-center-clear-finished'));

        expect(tester.getSemantics(allFilterFinder).flagsCollection.isButton, isTrue);
        expect(tester.getSemantics(allFilterFinder).flagsCollection.isSelected, Tristate.isTrue);
        expect(tester.getSemantics(failedFilterFinder).flagsCollection.isButton, isTrue);
        expect(tester.getSemantics(failedFilterFinder).flagsCollection.isSelected, Tristate.isFalse);

        expect(tester.getSemantics(pauseBtnFinder).flagsCollection.isButton, isTrue);
        expect(tester.getSemantics(pauseBtnFinder).flagsCollection.isEnabled, Tristate.isTrue);
        expect(tester.getSemantics(clearBtnFinder).flagsCollection.isButton, isTrue);
        expect(tester.getSemantics(clearBtnFinder).flagsCollection.isEnabled, Tristate.isFalse);

        expect(
          tester.getSemantics(find.byKey(const Key('task-center-playback-pause-badge'))).flagsCollection.isLiveRegion,
          isTrue,
        );

        await tester.tap(failedFilterFinder);
        await tester.pumpAndSettle();

        expect(tester.getSemantics(allFilterFinder).flagsCollection.isSelected, Tristate.isFalse);
        expect(tester.getSemantics(failedFilterFinder).flagsCollection.isSelected, Tristate.isTrue);
        expect(
          tester.getSemantics(find.byKey(const Key('task-center-empty-filter'))).flagsCollection.isLiveRegion,
          isTrue,
        );
        semantics.dispose();
      },
    );

    testWidgets(
      'T3: zero-clock buildDeterministicTaskCenterSummary, clipboard copy & timer-free 3-route auto-reset',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? clipboardWritten;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>?;
              clipboardWritten = args?['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final s1 = DesktopWorkbenchSession();
        addTearDown(s1.dispose);
        final c1 = ProfessionalWorkbenchController(s1);
        _enqueueJob(s1, c1, t0, id: 'job-a');

        final summary = buildTaskCenterSummary(c1);
        final textA = BackgroundTaskCenterPanel.buildDeterministicTaskCenterSummary(summary);
        final textB = BackgroundTaskCenterPanel.buildDeterministicTaskCenterSummary(summary);
        expect(textA, equals(textB));
        for (final lock in BackgroundTaskCenterPanel.permanentHonestyLocks) {
          expect(textA, contains(lock));
        }

        final semantics = tester.ensureSemantics();

        String? callbackCopied;
        await tester.pumpWidget(
          _wrapPanel(c1, onSummaryCopied: (v) => callbackCopied = v),
        );
        await tester.pumpAndSettle();

        // Tap copy -> writes clipboard, fires callback, shows liveRegion copiedNoticeKey
        await tester.tap(find.byKey(BackgroundTaskCenterPanel.copySummaryKey));
        await tester.pumpAndSettle();

        expect(clipboardWritten, equals(textA));
        expect(callbackCopied, equals(textA));
        expect(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey), findsOneWidget);
        expect(
          tester.getSemantics(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey)).flagsCollection.isLiveRegion,
          isTrue,
        );

        // Route 1: filter change auto-resets copiedNoticeKey
        await tester.tap(find.byKey(const Key('task-center-filter-failed')));
        await tester.pumpAndSettle();
        expect(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey), findsNothing);

        // Re-copy, then Route 2: session update auto-resets copiedNoticeKey
        await tester.tap(find.byKey(BackgroundTaskCenterPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey), findsOneWidget);

        s1.backgroundScheduler.complete('job-a');
        s1.refreshUi();
        await tester.pumpAndSettle();
        expect(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey), findsNothing);

        // Re-copy, then Route 3: didUpdateWidget controller swap auto-resets copiedNoticeKey
        await tester.tap(find.byKey(BackgroundTaskCenterPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey), findsOneWidget);

        final s2 = DesktopWorkbenchSession();
        addTearDown(s2.dispose);
        final c2 = ProfessionalWorkbenchController(s2);
        _enqueueJob(s2, c2, t0, id: 'job-b');
        await tester.pumpWidget(_wrapPanel(c2));
        await tester.pumpAndSettle();
        expect(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey), findsNothing);
        semantics.dispose();
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero dialogs & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _enqueueJob(s, c, t0, id: 'job-run-1', kind: BackgroundTaskKind.filmstrip);
        final exportId = c.enqueue(exchange.ExportPreset.h264);
        s.staleExportJobIds.add(exportId);
        s.refreshUi();

        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(_wrapPanel(c));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'overflow at $size');
          expect(find.byType(AlertDialog), findsNothing);

          for (final key in <Key>[
            BackgroundTaskCenterPanel.copySummaryKey,
            const Key('task-center-toggle-pause'),
            const Key('task-center-clear-finished'),
            const Key('task-center-close'),
            const Key('task-center-filter-all'),
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height at $size',
            );
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('T5: static Web-safe, redline & 5 permanentHonestyLocks guard', () {
      expect(BackgroundTaskCenterPanel.permanentHonestyLocks.length, 5);
      expect(
        BackgroundTaskCenterPanel.permanentHonestyLocks,
        containsAll(<String>[
          'nonBlockingBackgroundQueue=true',
          'playbackPriorityPausesBackground=true',
          'staleExportExplicitNotice=true',
          'previewExportConsistent=false',
          'verifiedOnCloudLinuxOnly=true',
        ]),
      );

      final src = File('lib/background_task_center_panel.dart').readAsStringSync();
      final codeOnly = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      for (final banned in <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(codeOnly, isNot(contains(banned)), reason: 'banned token $banned');
      }
    });
  });
}
