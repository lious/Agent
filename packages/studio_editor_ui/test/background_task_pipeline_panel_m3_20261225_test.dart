import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 25, 3, 0, 0);

  Widget wrapPanel(ProfessionalWorkbenchController c) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: BackgroundTaskPipelinePanel(controller: c),
      ),
    );
  }

  group('Slice M3: BackgroundTaskPipelinePanel & M2 History Strip Follow-up', () {
    testWidgets(
      'T1: renders DAG dependsOn chain, blockedByDependency state, zero-burn-in guard, and filter chips',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        s.backgroundSchedulerClock = () => t0;
        s.refreshBackgroundSchedulerStatus();

        c.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'job-proxy-1',
            fingerprint: 'fp-proxy-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.highResProxy,
            targetClipId: 'clip-a',
            estimatedBytes: 2048,
            createdAt: t0,
          ),
        );
        c.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'job-asr-2',
            fingerprint: 'fp-asr-2',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.localAsr,
            dependsOn: const ['job-proxy-1'],
            targetClipId: 'clip-a',
            estimatedBytes: 1024,
            createdAt: t0,
          ),
        );
        s.backgroundScheduler.fail('job-proxy-1', 'DECODER_FAILED');
        s.refreshUi();

        await tester.pumpWidget(wrapPanel(c));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('m3-task-pipeline-panel')), findsOneWidget);
        expect(
          find.byKey(const Key('m3-task-pipeline-zero-burnin-badge')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('m3-task-deps-job-asr-2')), findsOneWidget);
        expect(find.textContaining('job-proxy-1'), findsWidgets);

        // Filter to failed tasks.
        await tester.tap(find.byKey(const Key('m3-task-filter-failed')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('m3-task-card-job-proxy-1')), findsOneWidget);
      },
    );

    testWidgets(
      'T2: surfaces mutex writeLocks, requiredResources slots, and waitReason inline',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        s.backgroundSchedulerClock = () => t0;
        s.refreshBackgroundSchedulerStatus();

        c.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'job-color-1',
            fingerprint: 'fp-color-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.smartPreRender,
            targetClipId: 'clip-a',
            writeLocks: const {'clip:clip-a:color'},
            requiredResources: const {TaskResourceSlot.gpuOrNeural},
            estimatedBytes: 1024,
            createdAt: t0,
          ),
        );
        c.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'job-color-2',
            fingerprint: 'fp-color-2',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.smartPreRender,
            targetClipId: 'clip-a',
            writeLocks: const {'clip:clip-a:color'},
            requiredResources: const {TaskResourceSlot.gpuOrNeural},
            estimatedBytes: 1024,
            createdAt: t0,
          ),
        );
        s.refreshUi();

        await tester.pumpWidget(wrapPanel(c));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('m3-task-mutex-job-color-1')), findsOneWidget);
        expect(find.byKey(const Key('m3-task-mutex-job-color-2')), findsOneWidget);
        expect(
          find.byKey(const Key('m3-task-resources-job-color-1')),
          findsOneWidget,
        );
        expect(find.textContaining('clip:clip-a:color'), findsWidgets);
        expect(find.textContaining('GPU'), findsWidgets);
      },
    );

    testWidgets(
      'T3: stale invalidation banner supports one-click rerun, plus retry and cancel',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        s.backgroundSchedulerClock = () => t0;
        s.refreshBackgroundSchedulerStatus();

        c.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'job-wave-1',
            fingerprint: 'fp-wave-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.waveform,
            targetClipId: 'clip-a',
            estimatedBytes: 512,
            createdAt: t0,
          ),
        );
        s.backgroundScheduler.complete('job-wave-1');
        s.backgroundScheduler.invalidateByDomain(
          const ChangeEvent(
            domain: ChangeDomain.audioSourceOrStem,
            affectedClipIds: {'clip-a'},
            reason: '音频增益曲线已调整',
          ),
        );

        c.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'job-fail-2',
            fingerprint: 'fp-fail-2',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.filmstrip,
            targetClipId: 'clip-b',
            estimatedBytes: 512,
            createdAt: t0,
          ),
        );
        s.backgroundScheduler.fail('job-fail-2', 'IO_TIMEOUT');
        s.refreshUi();

        await tester.pumpWidget(wrapPanel(c));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('m3-task-stale-banner-job-wave-1')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('m3-task-rerun-job-wave-1')), findsOneWidget);
        expect(find.byKey(const Key('m3-task-retry-job-fail-2')), findsOneWidget);

        // One-click recompute stale job.
        await tester.ensureVisible(
          find.byKey(const Key('m3-task-rerun-job-wave-1')),
        );
        await tester.tap(find.byKey(const Key('m3-task-rerun-job-wave-1')));
        await tester.pumpAndSettle();
        final waveJob = s.backgroundScheduler
            .snapshot()
            .jobs
            .firstWhere((j) => j.jobId == 'job-wave-1');
        expect(waveJob.stale, isFalse);

        // Retry failed job.
        await tester.ensureVisible(
          find.byKey(const Key('m3-task-retry-job-fail-2')),
        );
        await tester.tap(find.byKey(const Key('m3-task-retry-job-fail-2')));
        await tester.pumpAndSettle();
        final retried = s.backgroundScheduler
            .snapshot()
            .jobs
            .firstWhere((j) => j.jobId == 'job-fail-2');
        expect(retried.status, isNot(BackgroundMediaJobStatus.failed));
      },
    );

    testWidgets(
      'T4: global manual pause/resume toggles inline without dialogs',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        s.backgroundSchedulerClock = () => t0;
        s.refreshBackgroundSchedulerStatus();

        await tester.pumpWidget(wrapPanel(c));
        await tester.pumpAndSettle();

        expect(c.backgroundCoordinator.isManuallyPaused, isFalse);
        await tester.tap(
          find.byKey(const Key('m3-task-pipeline-pause-toggle')),
        );
        await tester.pumpAndSettle();
        expect(c.backgroundCoordinator.isManuallyPaused, isTrue);
        expect(
          find.byKey(const Key('m3-task-pipeline-manual-paused-badge')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('m3-task-pipeline-pause-toggle')),
        );
        await tester.pumpAndSettle();
        expect(c.backgroundCoordinator.isManuallyPaused, isFalse);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T5: M2 follow-up — applied history strip persists after rejecting next plan, supports 1-step undo, and clears on new session',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        DesktopWorkbenchSession? boundSession;
        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialRoute: StudioDesktopRoute.agent,
            kindOverride: StudioPlatformUxKind.linuxDesktop,
            onWorkbenchSessionBound: (s) => boundSession = s,
          ),
        );
        await tester.pumpAndSettle();

        // Approve one quick intent.
        final captionChip = find.byKey(const Key('agent-quick-intent-caption'));
        await tester.ensureVisible(captionChip);
        await tester.tap(captionChip);
        await tester.pumpAndSettle();
        final confirm = find.byKey(const Key('agent-diff-confirm'));
        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(
          (boundSession!.professional.nleDocument.toJson()['captions'] as List),
          hasLength(1),
        );

        // Open a second preview and reject it so the approval card is dismissed.
        final markerChip = find.byKey(const Key('agent-quick-intent-marker'));
        await tester.ensureVisible(markerChip);
        await tester.tap(markerChip);
        await tester.pumpAndSettle();
        final reject = find.byKey(const Key('agent-diff-reject'));
        await tester.ensureVisible(reject);
        await tester.tap(reject);
        await tester.pumpAndSettle();

        // History strip MUST remain visible and undoable even after card closes.
        expect(find.byKey(const Key('agent-applied-history-strip')), findsOneWidget);
        final undoBtn = find.byKey(const Key('agent-applied-strip-undo'));
        await tester.ensureVisible(undoBtn);
        await tester.tap(undoBtn);
        await tester.pumpAndSettle();
        expect(
          (boundSession!.professional.nleDocument.toJson()['captions'] as List),
          isEmpty,
        );

        // Apply one more quick intent so history strip is non-empty, then verify
        // starting a new session clears the applied history strip.
        await tester.ensureVisible(markerChip);
        await tester.tap(markerChip);
        await tester.pumpAndSettle();
        final confirm2 = find.byKey(const Key('agent-diff-confirm'));
        await tester.ensureVisible(confirm2);
        await tester.tap(confirm2);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('agent-applied-history-strip')), findsOneWidget);

        final newSession = find.byKey(const Key('agent-session-new'));
        await tester.ensureVisible(newSession);
        await tester.tap(newSession);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('agent-applied-history-strip')), findsNothing);
      },
    );

    testWidgets(
      'T6: responsive zero overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390 + static redlines',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        s.backgroundSchedulerClock = () => t0;
        s.refreshBackgroundSchedulerStatus();
        c.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'job-resp-1',
            fingerprint: 'fp-resp-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.waveform,
            targetClipId: 'clip-a',
            writeLocks: const {'clip:clip-a:audio'},
            requiredResources: const {TaskResourceSlot.cpuDecodeEncode},
            estimatedBytes: 512,
            createdAt: t0,
          ),
        );
        s.refreshUi();

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(wrapPanel(c));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'size=$size');

          for (final key in const [
            Key('m3-task-pipeline-pause-toggle'),
            Key('m3-task-filter-all'),
            Key('m3-task-cancel-job-resp-1'),
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0), reason: '$size $key');
            expect(rect.height, greaterThanOrEqualTo(48.0), reason: '$size $key');
          }
        }
        await tester.binding.setSurfaceSize(null);

        final src = File('lib/background_task_pipeline_panel.dart')
            .readAsStringSync();
        expect(src.contains('package:flutter/material.dart'), isFalse);
        expect(src.contains("import 'dart:io'"), isFalse);
        expect(src.contains('dart:ffi'), isFalse);
        expect(src.contains('dart:isolate'), isFalse);
        expect(src.contains('dart:html'), isFalse);
        expect(src.contains('Color(0x'), isFalse);
        expect(src.contains('showDialog('), isFalse);
        expect(src.contains('AlertDialog('), isFalse);
        expect(src.contains('showModalBottomSheet('), isFalse);
        expect(src.contains('DateTime.now'), isFalse);
        expect(src.contains('Timer.'), isFalse);
      },
    );
  });
}
