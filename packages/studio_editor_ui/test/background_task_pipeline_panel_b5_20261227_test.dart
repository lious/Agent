import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final _t0 = DateTime.utc(2026, 12, 27, 0, 0, 0);

Widget _wrapPanel(ProfessionalWorkbenchController c, {VoidCallback? onClose}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: BackgroundTaskPipelinePanel(controller: c, onClose: onClose),
      ),
    ),
  );
}

void _enqueue(
  DesktopWorkbenchSession s,
  ProfessionalWorkbenchController c, {
  required String id,
  String clipId = 'clip-a',
  BackgroundTaskKind kind = BackgroundTaskKind.waveform,
}) {
  s.backgroundSchedulerClock = () => _t0;
  s.refreshBackgroundSchedulerStatus();
  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: 'fp-$id',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: kind,
      targetClipId: clipId,
      estimatedBytes: 512,
      createdAt: _t0,
    ),
  );
  s.refreshUi();
}

void _makeStale(DesktopWorkbenchSession s, String id, String clipId) {
  s.backgroundScheduler.complete(id);
  s.backgroundScheduler.invalidateByDomain(
    ChangeEvent(
      domain: ChangeDomain.audioSourceOrStem,
      affectedClipIds: {clipId},
      reason: '音频增益曲线已调整',
    ),
  );
  s.refreshUi();
}

Finder _mergeAncestor(Key key) =>
    find.ancestor(of: find.byKey(key), matching: find.byType(MergeSemantics));

void main() {
  group('Slice B5: BackgroundTaskPipelinePanel CapCut polish', () {
    testWidgets(
      'T1: keeps legacy keys and labels; summary, empty state and stale banner are liveRegion',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _enqueue(s, c, id: 'job-wave-b5');
        _makeStale(s, 'job-wave-b5', 'clip-a');

        await tester.pumpWidget(_wrapPanel(c, onClose: () {}));
        await tester.pumpAndSettle();

        for (final key in const [
          Key('m3-task-pipeline-panel'),
          Key('m3-task-pipeline-pill-summary'),
          Key('m3-task-pipeline-pause-toggle'),
          Key('m3-task-pipeline-clear-finished'),
          Key('m3-task-pipeline-close'),
          Key('m3-task-pipeline-filters'),
          Key('m3-task-filter-all'),
          Key('m3-task-card-job-wave-b5'),
          Key('m3-task-rerun-job-wave-b5'),
          Key('m3-task-stale-banner-job-wave-b5'),
        ]) {
          expect(find.byKey(key), findsOneWidget, reason: 'missing $key');
        }
        expect(find.text('暂停队列'), findsOneWidget);
        expect(find.text('清理已完成'), findsOneWidget);
        expect(find.text('收起'), findsOneWidget);
        expect(find.text('一键重算'), findsOneWidget);

        // statusBadgeKey wraps the existing summary without replacing it.
        expect(
          find.byKey(BackgroundTaskPipelinePanel.statusBadgeKey),
          findsOneWidget,
        );
        expect(
          BackgroundTaskPipelinePanel.statusBadgeKey,
          const Key('task-pipeline-b5-status-badge'),
        );
        expect(
          find.descendant(
            of: find.byKey(BackgroundTaskPipelinePanel.statusBadgeKey),
            matching: find.byKey(const Key('m3-task-pipeline-pill-summary')),
          ),
          findsOneWidget,
        );
        final summary = buildTaskCenterSummary(c);
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('m3-task-pipeline-pill-summary')),
              )
              .data,
          formatTaskBarPillSummary(summary),
        );
        expect(
          tester
              .getSemantics(
                find.byKey(const Key('m3-task-pipeline-pill-summary')),
              )
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );
        expect(
          tester
              .getSemantics(
                find.byKey(const Key('m3-task-stale-banner-job-wave-b5')),
              )
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );
        expect(find.textContaining('前序参数已变动，结果已失效：'), findsOneWidget);

        // Pause label toggles to 恢复队列.
        await tester.tap(
          find.byKey(const Key('m3-task-pipeline-pause-toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.text('恢复队列'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('m3-task-pipeline-pause-toggle')),
        );
        await tester.pumpAndSettle();

        // Empty state under a filter with no rows.
        await tester.tap(find.byKey(const Key('m3-task-filter-failed')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('m3-task-pipeline-empty')), findsOneWidget);
        expect(find.text('当前筛选下暂无后台任务。所有重任务均在后台排队执行，不阻塞当前剪辑。'), findsOneWidget);
        expect(
          tester
              .getSemantics(find.byKey(const Key('m3-task-pipeline-empty')))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );
        semantics.dispose();
      },
    );

    testWidgets(
      'T2: action buttons and filter chips expose MergeSemantics + Semantics(button, enabled, selected); keys stay tappable',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _enqueue(s, c, id: 'job-run-b5');

        await tester.pumpWidget(_wrapPanel(c, onClose: () {}));
        await tester.pumpAndSettle();

        const pause = Key('m3-task-pipeline-pause-toggle');
        const clear = Key('m3-task-pipeline-clear-finished');
        const close = Key('m3-task-pipeline-close');
        const all = Key('m3-task-filter-all');
        const failed = Key('m3-task-filter-failed');
        const cancel = Key('m3-task-cancel-job-run-b5');

        for (final key in const [pause, clear, close, all, failed, cancel]) {
          expect(find.byKey(key), findsOneWidget, reason: 'missing $key');
          expect(
            tester.widget(find.byKey(key)),
            isA<TextButton>(),
            reason: 'key must stay on TextButton: $key',
          );
          expect(
            _mergeAncestor(key),
            findsWidgets,
            reason: 'no MergeSemantics for $key',
          );
          expect(
            tester.getSemantics(find.byKey(key)).flagsCollection.isButton,
            isTrue,
            reason: 'not a button: $key',
          );
        }

        // No finished/canceled task -> clear disabled.
        expect(
          tester.getSemantics(find.byKey(clear)).flagsCollection.isEnabled,
          Tristate.isFalse,
        );
        expect(tester.widget<TextButton>(find.byKey(clear)).onPressed, isNull);
        expect(
          tester.getSemantics(find.byKey(pause)).flagsCollection.isEnabled,
          Tristate.isTrue,
        );

        // Selected filter chip.
        expect(
          tester.getSemantics(find.byKey(all)).flagsCollection.isSelected,
          Tristate.isTrue,
        );
        expect(
          tester.getSemantics(find.byKey(failed)).flagsCollection.isSelected,
          Tristate.isFalse,
        );
        await tester.tap(find.byKey(failed));
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.byKey(all)).flagsCollection.isSelected,
          Tristate.isFalse,
        );
        expect(
          tester.getSemantics(find.byKey(failed)).flagsCollection.isSelected,
          Tristate.isTrue,
        );
        await tester.tap(find.byKey(all));
        await tester.pumpAndSettle();

        // Pause still works through the key on TextButton.
        await tester.tap(find.byKey(pause));
        await tester.pumpAndSettle();
        expect(c.backgroundCoordinator.isManuallyPaused, isTrue);
        await tester.tap(find.byKey(pause));
        await tester.pumpAndSettle();
        expect(c.backgroundCoordinator.isManuallyPaused, isFalse);

        // Completed task enables clear-finished.
        s.backgroundScheduler.complete('job-run-b5');
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.byKey(clear)).flagsCollection.isEnabled,
          Tristate.isTrue,
        );
        semantics.dispose();
      },
    );

    test('T3: buildDeterministicSummaryText is zero-clock, stable, and carries the 5 honesty locks', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = ProfessionalWorkbenchController(s);
      _enqueue(s, c, id: 'job-sum-b5');
      final summary = buildTaskCenterSummary(c);

      final a = BackgroundTaskPipelinePanel.buildDeterministicSummaryText(
        summary,
      );
      final b = BackgroundTaskPipelinePanel.buildDeterministicSummaryText(
        summary,
      );
      expect(a, b);
      expect(a, contains('totalCount=${summary.totalCount}'));
      expect(a, contains('runningCount=${summary.runningCount}'));
      expect(a, contains('queuedCount=${summary.queuedCount}'));
      expect(a, contains('failedCount=${summary.failedCount}'));
      expect(a, contains('staleCount=${summary.staleCount}'));
      expect(a, contains('isPlaybackPaused=${summary.isPlaybackPaused}'));
      expect(a, contains('isManuallyPaused=${summary.isManuallyPaused}'));
      expect(
        a,
        contains('overallProgressPercent=${summary.overallProgressPercent}'),
      );

      expect(BackgroundTaskPipelinePanel.permanentHonestyLocks, const <String>[
        'nonBlockingBackgroundQueue=true',
        'playbackPriorityPausesBackground=true',
        'staleExportExplicitNotice=true',
        'previewExportConsistent=false',
        'verifiedOnCloudLinuxOnly=true',
      ]);
      for (final lock in BackgroundTaskPipelinePanel.permanentHonestyLocks) {
        expect(a, contains(lock));
      }

      final src = File('lib/background_task_pipeline_panel.dart')
          .readAsStringSync();
      expect(src.contains('Timer.'), isFalse);
      expect(src.contains('DateTime.now'), isFalse);
    });

    testWidgets(
      'T4: three viewports have no overflow, no dialogs, and >=48x48dp main buttons',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        _enqueue(s, c, id: 'job-vp-b5');
        _enqueue(s, c, id: 'job-vp-stale-b5', clipId: 'clip-b');
        _makeStale(s, 'job-vp-stale-b5', 'clip-b');

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(_wrapPanel(c, onClose: () {}));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'size=$size');
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);
          expect(find.byType(Dialog), findsNothing);

          for (final key in const [
            Key('m3-task-pipeline-pause-toggle'),
            Key('m3-task-pipeline-clear-finished'),
            Key('m3-task-pipeline-close'),
            Key('m3-task-filter-all'),
            Key('m3-task-filter-stale'),
            Key('m3-task-cancel-job-vp-b5'),
            Key('m3-task-rerun-job-vp-stale-b5'),
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget, reason: '$size missing $key');
            final rect = tester.getRect(finder);
            expect(
              rect.width,
              greaterThanOrEqualTo(48.0),
              reason: '$size $key',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(48.0),
              reason: '$size $key',
            );
          }
        }
      },
    );

    testWidgets(
      'T5: Web-safe redlines, zero new imports, outer Material(clipBehavior: Clip.antiAlias)',
      (tester) async {
        final src = File('lib/background_task_pipeline_panel.dart')
            .readAsStringSync();
        // The file header comment names these libraries as excluded, so guard
        // the import form rather than the bare mention.
        for (final forbidden in const [
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(src.contains(forbidden), isFalse, reason: forbidden);
        }
        expect(
          src.contains("import 'package:material_ui/material_ui.dart';"),
          isTrue,
        );
        final imports = src
            .split('\n')
            .where((l) => l.trimLeft().startsWith('import '))
            .map((l) => l.trim())
            .toList();
        expect(imports, const [
          "import 'package:material_ui/material_ui.dart';",
          "import 'package:studio_media_cache/studio_media_cache.dart';",
          "import 'background_task_center_panel.dart';",
          "import 'professional_workbench_controller.dart';",
          "import 'workbench_editing_bay_theme.dart';",
        ]);

        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        await tester.pumpWidget(_wrapPanel(c));
        await tester.pumpAndSettle();

        final panelFinder = find.byKey(const Key('m3-task-pipeline-panel'));
        expect(panelFinder, findsOneWidget);
        final panel = tester.widget(panelFinder);
        expect(panel, isA<Material>());
        expect((panel as Material).clipBehavior, Clip.antiAlias);
      },
    );
  });
}
