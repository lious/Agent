import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

/// Gate-controlled runner: runs block until released or canceled.
final class _GateRunner implements BackgroundTaskRunner {
  _GateRunner({this.autoRelease = false});

  bool autoRelease;
  final Map<String, Completer<void>> _gates = {};
  final List<String> started = [];
  final List<String> completed = [];
  final List<String> canceled = [];
  final Set<String> failAlways = <String>{};
  final Set<String> active = <String>{};

  void release(String jobId) {
    final gate = _gates.putIfAbsent(jobId, Completer<void>.new);
    if (!gate.isCompleted) gate.complete();
  }

  void releaseAll() {
    autoRelease = true;
    for (final gate in _gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
  }

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final job = context.job;
    started.add(job.jobId);
    active.add(job.jobId);
    context.reportProgress(0.5, stage: 'running');
    try {
      if (!autoRelease) {
        await Future.any<void>([
          _gates.putIfAbsent(job.jobId, Completer<void>.new).future,
          context.cancellationToken.onCanceled,
        ]);
      }
    } finally {
      active.remove(job.jobId);
    }
    if (context.cancellationToken.isCanceled) {
      canceled.add(job.jobId);
      return const BackgroundTaskRunResult();
    }
    if (failAlways.contains(job.jobId)) {
      throw StateError('INJECTED_FAILURE');
    }
    completed.add(job.jobId);
    context.reportProgress(1.0, stage: 'done');
    return BackgroundTaskRunResult(outputFingerprint: 'out:${job.fingerprint}');
  }
}

/// Drain microtasks without scheduling timers, so it is safe inside
/// testWidgets (FakeAsync never fires zero-duration timers unless pumped).
Future<void> _settle() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.value();
  }
}

BackgroundMediaJobRequest _req(
  String id,
  BackgroundTaskKind kind, {
  String clip = 'clip-1',
  List<String> dependsOn = const [],
  String? fingerprint,
}) =>
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: fingerprint ?? 'fp-$id',
      priority: kind.defaultPriority,
      estimatedBytes: 1024,
      kind: kind,
      targetClipId: clip,
      dependsOn: dependsOn,
    );

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _host(ProfessionalWorkbenchController c, {bool expanded = false}) =>
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            const Expanded(child: SizedBox.shrink()),
            ProfessionalTaskBar(
              controller: c,
              onOpenExport: () {},
              initiallyExpanded: expanded,
            ),
          ],
        ),
      ),
    );

void _expectNoDialogs() {
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(Dialog), findsNothing);
}

void main() {
  final t0 = DateTime.utc(2026, 12, 24, 16, 0, 0);

  group('B4 workbench E2E: task center, playback yield, invalidation, undo', () {
    testWidgets(
      'desktop >=600dp: stacked jobs show live progress in pill and task center; cancel/retry/clear via panel',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var now = t0;
        final s = DesktopWorkbenchSession()..backgroundSchedulerClock = () => now;
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        final runner = _GateRunner();
        c.backgroundCoordinator.registerRunner(
          BackgroundTaskKind.highResProxy,
          runner,
        );
        c.backgroundCoordinator.registerRunner(
          BackgroundTaskKind.smartPreRender,
          runner,
        );
        c.backgroundCoordinator.registerRunner(
          BackgroundTaskKind.aiStemSplit,
          runner,
        );
        c.backgroundCoordinator.registerRunner(
          BackgroundTaskKind.localAsr,
          runner,
        );
        s.refreshBackgroundSchedulerStatus();

        final clip = s.clips.first.id;
        c.backgroundCoordinator.enqueue(
          _req('w-proxy', BackgroundTaskKind.highResProxy, clip: clip),
        );
        c.backgroundCoordinator.enqueue(
          _req('w-stem', BackgroundTaskKind.aiStemSplit, clip: clip),
        );
        c.backgroundCoordinator.enqueue(
          _req('w-asr', BackgroundTaskKind.localAsr,
              clip: clip, dependsOn: ['w-stem']),
        );
        c.backgroundCoordinator.enqueue(
          _req('w-pre', BackgroundTaskKind.smartPreRender,
              clip: clip, dependsOn: ['w-proxy']),
        );
        await _settle();
        s.refreshUi();

        await tester.pumpWidget(_host(c));
        await _pumpFrames(tester);

        final pill = find.byKey(const Key('pro-task-bar-toggle-center'));
        expect(pill, findsOneWidget);
        expect(find.textContaining('任务中心'), findsWidgets);
        expect(find.textContaining('运行'), findsWidgets);

        await tester.tap(pill);
        await _pumpFrames(tester);
        expect(find.byKey(const Key('background-task-center-panel')), findsOneWidget);
        expect(find.byKey(const Key('task-center-row-w-asr')), findsOneWidget);
        expect(find.textContaining('等待前置任务'), findsWidgets);
        _expectNoDialogs();

        // Live progress updates propagate to the panel.
        final runningId = runner.started.first;
        expect(s.backgroundScheduler.job(runningId)!.progress, 0.5);

        // Cancel a queued dependent via panel.
        final cancelAsr = find.byKey(const Key('task-center-cancel-w-asr'));
        await tester.ensureVisible(cancelAsr);
        await tester.tap(cancelAsr);
        await _pumpFrames(tester);
        expect(
          s.backgroundScheduler.job('w-asr')!.status,
          BackgroundMediaJobStatus.canceled,
        );

        // Fail proxy -> retry via panel.
        runner.failAlways.add('w-proxy');
        runner.release('w-proxy');
        await _settle();
        // Retry policy may backoff; advance signals beyond backoff.
        for (var i = 0; i < 4 &&
            s.backgroundScheduler.job('w-proxy')!.status !=
                BackgroundMediaJobStatus.failed; i++) {
          now = now.add(const Duration(seconds: 60));
          s.refreshBackgroundSchedulerStatus();
          await _settle();
        }
        expect(
          s.backgroundScheduler.job('w-proxy')!.status,
          BackgroundMediaJobStatus.failed,
        );
        s.refreshUi();
        await _pumpFrames(tester);
        final retry = find.byKey(const Key('task-center-retry-w-proxy'));
        await tester.ensureVisible(retry);
        expect(
          tester.getSize(retry).height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
        );
        runner.failAlways.remove('w-proxy');
        runner.releaseAll();
        await tester.tap(retry);
        await _pumpFrames(tester);
        await _settle();
        await _pumpFrames(tester);
        expect(
          s.backgroundScheduler.job('w-proxy')!.status,
          BackgroundMediaJobStatus.completed,
        );

        // Clear finished history.
        final clear = find.byKey(const Key('task-center-clear-finished'));
        await tester.ensureVisible(clear);
        await tester.tap(clear);
        await _pumpFrames(tester);
        expect(s.backgroundScheduler.job('w-asr'), isNull);
        _expectNoDialogs();
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'playback start makes coordinator-launched runners yield; idle 5s resumes them',
      () async {
        var now = t0;
        final s = DesktopWorkbenchSession()..backgroundSchedulerClock = () => now;
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        final runner = _GateRunner();
        c.backgroundCoordinator.registerRunner(
          BackgroundTaskKind.highResProxy,
          runner,
        );
        s.refreshBackgroundSchedulerStatus();
        c.backgroundCoordinator.enqueue(
          _req('p-proxy', BackgroundTaskKind.highResProxy,
              clip: s.clips.first.id),
        );
        await _settle();
        expect(
          s.backgroundScheduler.job('p-proxy')!.status,
          BackgroundMediaJobStatus.running,
        );
        expect(runner.active, contains('p-proxy'));

        // Real playback via transport shortcut.
        s.handleShortcut(DesktopShortcutId.playPause);
        await _settle();
        expect(s.isPlaying, isTrue);
        expect(
          s.backgroundScheduler.job('p-proxy')!.status,
          BackgroundMediaJobStatus.paused,
        );
        expect(runner.canceled, contains('p-proxy'));
        expect(runner.active, isEmpty);
        final summary = buildTaskCenterSummary(c);
        expect(summary.isPlaybackPaused, isTrue);
        expect(formatTaskBarPillSummary(summary), contains('播放暂停'));

        // Stop playback: idle window.
        now = now.add(const Duration(seconds: 1));
        s.handleShortcut(DesktopShortcutId.playPause);
        await _settle();
        expect(s.isPlaying, isFalse);
        expect(runner.active, isEmpty);

        // Idle >= 5s resumes and relaunches the runner.
        now = now.add(const Duration(seconds: 6));
        s.refreshBackgroundSchedulerStatus();
        await _settle();
        expect(
          s.backgroundScheduler.job('p-proxy')!.status,
          BackgroundMediaJobStatus.running,
        );
        expect(runner.active, contains('p-proxy'));
        runner.releaseAll();
        await c.backgroundCoordinator.waitForIdle();
        await _settle();
        expect(
          s.backgroundScheduler.job('p-proxy')!.status,
          BackgroundMediaJobStatus.completed,
        );
      },
    );

    testWidgets(
      'upstream edit -> stale warning + stale export; one-click rerun in task center',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession()..backgroundSchedulerClock = () => t0;
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        final runner = _GateRunner(autoRelease: true);
        for (final kind in [
          BackgroundTaskKind.highResProxy,
          BackgroundTaskKind.smartPreRender,
        ]) {
          c.backgroundCoordinator.registerRunner(kind, runner);
        }
        s.refreshBackgroundSchedulerStatus();
        final clip = s.clips.first.id;
        c.backgroundCoordinator.enqueue(
          _req('e-proxy', BackgroundTaskKind.highResProxy, clip: clip),
        );
        await c.backgroundCoordinator.waitForIdle();
        final exportId = c.enqueue(exchange.ExportPreset.h264);
        await _settle();

        // Edit clip effect (video prefab marks export stale; highResProxy only invalidates on sourceMedia per R4 §3.4.2 #2).
        s.applyPrefab(
          assetId: 'look.warm',
          label: 'warm',
          type: 'look',
          clipId: clip,
        );
        s.notifyProjectChanged(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: {clip},
          reason: 'source_relinked',
        );
        c.pauseRenderJob(exportId);
        await _settle();
        expect(s.backgroundScheduler.job('e-proxy')!.stale, isTrue);
        expect(s.staleExportJobIds, contains(exportId));

        await tester.pumpWidget(_host(c, expanded: true));
        await _pumpFrames(tester);
        expect(find.textContaining('工程已改，需重新入队'), findsWidgets);
        expect(find.textContaining('需重排'), findsWidgets);

        final rerun = find.byKey(const Key('task-center-rerun-e-proxy'));
        await tester.ensureVisible(rerun);
        expect(
          tester.getSize(rerun).height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
        );
        await tester.tap(rerun);
        await _pumpFrames(tester);
        await _settle();
        await _pumpFrames(tester);
        expect(s.backgroundScheduler.job('e-proxy')!.stale, isFalse);
        final rerunJobs = s.backgroundScheduler
            .snapshot()
            .jobs
            .where((j) => j.fingerprint.startsWith('fp-e-proxy#rerun'))
            .toList();
        expect(rerunJobs, hasLength(1));
        expect(rerunJobs.single.status, BackgroundMediaJobStatus.completed);
        // Export never silently re-rendered.
        expect(s.staleExportJobIds, contains(exportId));
        expect(c.queue.jobs, hasLength(1));
        _expectNoDialogs();
      },
    );

    test('undo/redo reuses fingerprint-matched background artifacts without rerun',
        () async {
      final s = DesktopWorkbenchSession()..backgroundSchedulerClock = () => t0;
      addTearDown(s.dispose);
      final c = ProfessionalWorkbenchController(s);
      final runner = _GateRunner(autoRelease: true);
      c.backgroundCoordinator.registerRunner(
        BackgroundTaskKind.smartPreRender,
        runner,
      );
      s.refreshBackgroundSchedulerStatus();
      final clip = s.clips.first.id;
      c.backgroundCoordinator.enqueue(
        _req('u-proxy', BackgroundTaskKind.smartPreRender, clip: clip),
      );
      await c.backgroundCoordinator.waitForIdle();
      await _settle();
      expect(runner.started.where((id) => id == 'u-proxy'), hasLength(1));
      final exportId = c.enqueue(exchange.ExportPreset.h264);

      s.applyPrefab(
        assetId: 'look.warm',
        label: 'warm',
        type: 'look',
        clipId: clip,
      );
      await _settle();
      expect(s.backgroundScheduler.job('u-proxy')!.stale, isTrue);
      expect(s.staleExportJobIds, contains(exportId));

      s.undo();
      await _settle();
      expect(s.backgroundScheduler.job('u-proxy')!.stale, isFalse);
      expect(s.staleExportJobIds, isNot(contains(exportId)));
      expect(runner.started.where((id) => id == 'u-proxy'), hasLength(1));

      s.redo();
      await _settle();
      expect(s.backgroundScheduler.job('u-proxy')!.stale, isTrue);
      expect(s.staleExportJobIds, contains(exportId));

      s.undo();
      await _settle();
      expect(s.backgroundScheduler.job('u-proxy')!.stale, isFalse);
      expect(runner.completed.where((id) => id == 'u-proxy'), hasLength(1));
    });

    for (final size in [const Size(390, 844), const Size(844, 390)]) {
      testWidgets(
        'responsive ${size.width.toInt()}x${size.height.toInt()}: expanded task center has zero overflow and >=48dp targets',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final s = DesktopWorkbenchSession()
            ..backgroundSchedulerClock = () => t0;
          addTearDown(s.dispose);
          final c = ProfessionalWorkbenchController(s);
          final runner = _GateRunner();
          for (final kind in BackgroundTaskKind.values) {
            c.backgroundCoordinator.registerRunner(kind, runner);
          }
          s.refreshBackgroundSchedulerStatus();
          final clip = s.clips.first.id;
          c.backgroundCoordinator.enqueue(
            _req('m-proxy', BackgroundTaskKind.highResProxy, clip: clip),
          );
          c.backgroundCoordinator.enqueue(
            _req('m-archive', BackgroundTaskKind.projectArchive, clip: clip),
          );
          c.backgroundCoordinator.enqueue(
            _req('m-asr', BackgroundTaskKind.localAsr,
                clip: clip, dependsOn: ['m-proxy']),
          );
          await _settle();
          s.setClipGain(clip, -3.0);
          s.handleShortcut(DesktopShortcutId.playPause);
          s.refreshUi();

          await tester.pumpWidget(_host(c, expanded: true));
          await _pumpFrames(tester);
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('background-task-center-panel')),
            findsOneWidget,
          );
          for (final key in [
            'task-center-toggle-pause',
            'task-center-clear-finished',
            'task-center-close',
            'pro-task-bar-toggle-center',
          ]) {
            final f = find.byKey(Key(key));
            expect(f, findsOneWidget, reason: key);
            final sz = tester.getSize(f);
            expect(sz.height, greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: key);
            expect(sz.width, greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: key);
          }
          _expectNoDialogs();
          runner.releaseAll();
          await _settle();
        },
      );
    }
  });
}
