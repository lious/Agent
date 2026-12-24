import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

void _seedTestJobs(
  DesktopWorkbenchSession s,
  ProfessionalWorkbenchController c,
  DateTime t0,
) {
  s.backgroundSchedulerClock = () => t0;
  s.refreshBackgroundSchedulerStatus();

  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: 'job-thumb-1',
      fingerprint: 'fp-thumb-1',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.filmstrip,
      targetClipId: 'clip-a',
      estimatedBytes: 1024,
      createdAt: t0,
    ),
  );
  s.backgroundScheduler.updateProgress('job-thumb-1', 0.45);

  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: 'job-asr-1',
      fingerprint: 'fp-asr-1',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.localAsr,
      dependsOn: const ['job-thumb-1'],
      targetClipId: 'clip-a',
      estimatedBytes: 1024,
      createdAt: t0,
    ),
  );

  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: 'job-fail-1',
      fingerprint: 'fp-fail-1',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.highResProxy,
      targetClipId: 'clip-b',
      estimatedBytes: 1024,
      createdAt: t0,
    ),
  );
  s.backgroundScheduler.fail('job-fail-1', 'CODEC_INIT_FAILED');

  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: 'job-done-1',
      fingerprint: 'fp-done-1',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.waveform,
      targetClipId: 'clip-a',
      estimatedBytes: 1024,
      createdAt: t0,
    ),
  );
  s.backgroundScheduler.complete('job-done-1');

  final exportId = c.enqueue(exchange.ExportPreset.h264);
  s.staleExportJobIds.add(exportId);
  s.refreshUi();
}

void main() {
  final t0 = DateTime.utc(2026, 12, 24, 15, 0, 0);

  group('Background Tasks Slice B3 Unified Task Center UI', () {
    testWidgets(
      'desktop (>=600dp): expand/collapse, filters, cancel, retry, pause/resume, stale export re-enqueue, clear finished, >=48x48dp, zero dialogs',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _seedTestJobs(s, c, t0);
        final exportId = c.queue.jobs.first.id;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const Expanded(child: SizedBox.shrink()),
                  ProfessionalTaskBar(
                    controller: c,
                    onOpenExport: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Compact status pill visible with counts and >=48x48dp toggle button
        final toggleBtn = find.byKey(const Key('pro-task-bar-toggle-center'));
        expect(toggleBtn, findsOneWidget);
        final toggleSize = tester.getSize(toggleBtn);
        expect(toggleSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(toggleSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(find.byKey(const Key('background-task-center-panel')), findsNothing);

        // Expand in-page Task Center (zero modal dialogs)
        await tester.tap(toggleBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('background-task-center-panel')), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);

        // Verify Chinese kind labels and dependency wait reason
        expect(find.textContaining('缩略图条'), findsWidgets);
        expect(find.textContaining('本地字幕识别'), findsWidgets);
        expect(find.textContaining('等待前置任务'), findsWidgets);
        expect(find.textContaining('工程已改，需重新入队'), findsWidgets);

        // Pause / Resume scheduler button >=48x48dp
        final pauseBtn = find.byKey(const Key('task-center-toggle-pause'));
        expect(pauseBtn, findsOneWidget);
        expect(tester.getSize(pauseBtn).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        await tester.tap(pauseBtn);
        await tester.pumpAndSettle();
        expect(c.backgroundCoordinator.isManuallyPaused, isTrue);

        await tester.tap(pauseBtn);
        await tester.pumpAndSettle();
        expect(c.backgroundCoordinator.isManuallyPaused, isFalse);

        // Retry failed task
        final retryBtn = find.byKey(const Key('task-center-retry-job-fail-1'));
        await tester.ensureVisible(retryBtn);
        expect(retryBtn, findsOneWidget);
        expect(tester.getSize(retryBtn).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        await tester.tap(retryBtn);
        await tester.pumpAndSettle();
        expect(
          s.backgroundScheduler.job('job-fail-1')!.status,
          isNot(BackgroundMediaJobStatus.failed),
        );

        // Cancel queued task
        final cancelBtn = find.byKey(const Key('task-center-cancel-job-asr-1'));
        await tester.ensureVisible(cancelBtn);
        expect(cancelBtn, findsOneWidget);
        expect(tester.getSize(cancelBtn).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();
        expect(
          s.backgroundScheduler.job('job-asr-1')!.status,
          BackgroundMediaJobStatus.canceled,
        );

        // One-click re-enqueue stale export job
        final reenqueueBtn = find.byKey(Key('task-center-reenqueue-$exportId'));
        await tester.ensureVisible(reenqueueBtn);
        expect(reenqueueBtn, findsOneWidget);
        expect(tester.getSize(reenqueueBtn).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        await tester.tap(reenqueueBtn);
        await tester.pumpAndSettle();
        expect(s.staleExportJobIds, isEmpty);
        expect(c.queue.jobs.length, 2);

        // Clear completed / canceled history
        final clearBtn = find.byKey(const Key('task-center-clear-finished'));
        expect(clearBtn, findsOneWidget);
        expect(tester.getSize(clearBtn).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        await tester.tap(clearBtn);
        await tester.pumpAndSettle();
        expect(s.backgroundScheduler.job('job-done-1'), isNull);
        expect(s.backgroundScheduler.job('job-asr-1'), isNull);

        // Collapse panel
        final closeBtn = find.byKey(const Key('task-center-close'));
        expect(closeBtn, findsOneWidget);
        await tester.tap(closeBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('background-task-center-panel')), findsNothing);
      },
    );

    testWidgets(
      'mobile narrow (<600dp: 390x844) renders compact bottom panel with zero overflow and playback-pause badge',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _seedTestJobs(s, c, t0);
        // Real playback pauses background scheduler
        s.handleShortcut(DesktopShortcutId.playPause);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const Expanded(child: SizedBox.shrink()),
                  ProfessionalTaskBar(
                    controller: c,
                    onOpenExport: () {},
                    initiallyExpanded: true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('background-task-center-panel')), findsOneWidget);
        expect(find.byKey(const Key('task-center-playback-pause-badge')), findsOneWidget);
        expect(find.textContaining('播放暂停'), findsWidgets);

        // Filter chip works on narrow layout
        final failedFilter = find.byKey(const Key('task-center-filter-failed'));
        await tester.ensureVisible(failedFilter);
        expect(failedFilter, findsOneWidget);
        expect(tester.getSize(failedFilter).height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        await tester.tap(failedFilter);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('task-center-row-job-fail-1')), findsOneWidget);
        expect(find.byKey(const Key('task-center-row-job-thumb-1')), findsNothing);
      },
    );

    testWidgets(
      'short landscape (844x390) renders expanded task center with zero overflow',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(844, 390));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _seedTestJobs(s, c, t0);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const Expanded(child: SizedBox.shrink()),
                  ProfessionalTaskBar(
                    controller: c,
                    onOpenExport: () {},
                    initiallyExpanded: true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('background-task-center-panel')), findsOneWidget);
      },
    );

    test('static redline guard: B3 UI files obey EditingBayTokens and Web-safe rules', () {
      const files = [
        'lib/background_task_center_panel.dart',
        'lib/export_rail_taskbar.dart',
      ];
      final forbidden = <String, RegExp>{
        'flutter/material.dart': RegExp(r'package:flutter/material\.dart'),
        'hardcoded Color(0x': RegExp(r'Color\(0x'),
        'dart:io': RegExp(r'dart:io'),
        'dart:ffi': RegExp(r'dart:ffi'),
        'showDialog/AlertDialog': RegExp(r'showDialog|AlertDialog'),
        'studio_sdk.dart': RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        'Timer.': RegExp(r'Timer\.'),
      };
      for (final path in files) {
        final content = File(path)
            .readAsLinesSync()
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');
        for (final entry in forbidden.entries) {
          expect(
            entry.value.hasMatch(content),
            isFalse,
            reason: 'Forbidden ${entry.key} found in $path',
          );
        }
      }
    });
  });
}
