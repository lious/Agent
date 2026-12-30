import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final _t0 = DateTime.utc(2026, 12, 30, 12, 0, 0);

Widget _wrapCenter(ProfessionalWorkbenchController c) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: BackgroundTaskCenterPanel(controller: c, onClose: () {}),
      ),
    ),
  );
}

Widget _wrapPipeline(ProfessionalWorkbenchController c) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: BackgroundTaskPipelinePanel(controller: c, onClose: () {}),
      ),
    ),
  );
}

Future<void> _failClosure(
  DesktopWorkbenchSession s,
  ProfessionalWorkbenchController c,
  String id,
) async {
  s.backgroundSchedulerClock = () => _t0;
  s.refreshBackgroundSchedulerStatus();
  final future = c.backgroundCoordinator.runScheduled<void>(
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: 'fp-$id',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.localAsr,
      estimatedBytes: 512,
      createdAt: _t0,
    ),
    (context) async {
      throw StateError('CLOSURE_FAILED');
    },
  );
  try {
    await future;
  } catch (_) {}
  s.refreshUi();
}

Future<void> _staleClosure(
  DesktopWorkbenchSession s,
  ProfessionalWorkbenchController c,
  String id,
) async {
  s.backgroundSchedulerClock = () => _t0;
  s.refreshBackgroundSchedulerStatus();
  await c.backgroundCoordinator.runScheduled<String>(
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: 'fp-$id',
      priority: MediaJobPriority.playheadDirtyPrerender,
      kind: BackgroundTaskKind.filmstrip,
      targetClipId: 'clip-a',
      estimatedBytes: 512,
      createdAt: _t0,
    ),
    (context) async => 'done',
  );
  s.backgroundScheduler.markStale(id);
  s.refreshUi();
}

void _enqueueRegular(
  DesktopWorkbenchSession s,
  ProfessionalWorkbenchController c,
  String id,
) {
  s.backgroundSchedulerClock = () => _t0;
  s.refreshBackgroundSchedulerStatus();
  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: 'fp-$id',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.waveform,
      targetClipId: 'clip-b',
      estimatedBytes: 512,
      createdAt: _t0,
    ),
  );
  s.refreshUi();
}

void main() {
  testWidgets(
    'BackgroundTaskCenterPanel hides retry/rerun for closure jobs and keeps them for regular jobs',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = ProfessionalWorkbenchController(s);

      await _failClosure(s, c, 'closure-fail-center');
      await _staleClosure(s, c, 'closure-stale-center');
      _enqueueRegular(s, c, 'regular-fail-center');
      s.backgroundScheduler.fail('regular-fail-center', 'CODEC_INIT_FAILED');
      _enqueueRegular(s, c, 'regular-stale-center');
      s.backgroundScheduler.complete('regular-stale-center');
      s.backgroundScheduler.markStale('regular-stale-center', reason: '上游已改');
      s.refreshUi();

      await tester.pumpWidget(_wrapCenter(c));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('task-center-retry-closure-fail-center')), findsNothing);
      expect(find.byKey(const Key('task-center-rerun-closure-stale-center')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('task-center-reason-closure-fail-center'))).data,
        contains('请返回原功能重新触发'),
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('task-center-reason-closure-stale-center'))).data,
        contains('请返回原功能重新触发'),
      );

      expect(find.byKey(const Key('task-center-retry-regular-fail-center')), findsOneWidget);
      expect(find.byKey(const Key('task-center-rerun-regular-stale-center')), findsOneWidget);
    },
  );

  testWidgets(
    'BackgroundTaskPipelinePanel hides retry/rerun for closure jobs and keeps them for regular jobs',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = ProfessionalWorkbenchController(s);

      await _failClosure(s, c, 'closure-fail-pipe');
      await _staleClosure(s, c, 'closure-stale-pipe');
      _enqueueRegular(s, c, 'regular-fail-pipe');
      s.backgroundScheduler.fail('regular-fail-pipe', 'CODEC_INIT_FAILED');
      _enqueueRegular(s, c, 'regular-stale-pipe');
      s.backgroundScheduler.complete('regular-stale-pipe');
      s.backgroundScheduler.markStale('regular-stale-pipe', reason: '上游已改');
      s.refreshUi();

      await tester.pumpWidget(_wrapPipeline(c));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('m3-task-retry-closure-fail-pipe')), findsNothing);
      expect(find.byKey(const Key('m3-task-rerun-closure-stale-pipe')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('m3-task-card-closure-fail-pipe')),
          matching: find.textContaining('请返回原功能重新触发'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('m3-task-card-closure-stale-pipe')),
          matching: find.textContaining('请返回原功能重新触发'),
        ),
        findsOneWidget,
      );

      expect(find.byKey(const Key('m3-task-retry-regular-fail-pipe')), findsOneWidget);
      expect(find.byKey(const Key('m3-task-rerun-regular-stale-pipe')), findsOneWidget);
    },
  );
}
