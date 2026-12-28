import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

void main() {
  group('B2 DesktopWorkbenchSession real playback, idle timer & timeline pre-render', () {
    test('real playback state pauses background scheduler and real 5s idle timer resumes it', () {
      var fakeNow = DateTime.utc(2026, 12, 24, 12, 0, 0);
      final s = DesktopWorkbenchSession()
        ..backgroundSchedulerClock = () => fakeNow;
      addTearDown(s.dispose);

      s.seedDemoBackgroundSchedulerJobs();
      expect(s.backgroundSchedulerRunningCount, greaterThan(0));

      // Real playback via transport shortcut pauses background scheduler
      s.handleShortcut(DesktopShortcutId.playPause);
      expect(s.isPlaying, isTrue);
      expect(s.backgroundSchedulerRunningCount, 0);
      expect(s.backgroundSchedulerNote, contains('PLAYBACK_ACTIVE'));

      // Stop playback -> immediately enters WAITING_IDLE_WINDOW
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      s.handleShortcut(DesktopShortcutId.playPause);
      expect(s.isPlaying, isFalse);
      expect(s.backgroundSchedulerRunningCount, 0);
      expect(s.backgroundSchedulerNote, contains('WAITING_IDLE_WINDOW'));

      // After 5s of real idle time -> background scheduler resumes
      fakeNow = fakeNow.add(const Duration(seconds: 6));
      s.refreshBackgroundSchedulerStatus();
      expect(s.backgroundSchedulerRunningCount, greaterThan(0));
      expect(s.backgroundSchedulerNote, contains('空闲'));
    });

    test('syncPreRenderSegmentsFromTimeline builds real clip segments, preserves unchanged segments, and reuses on undo', () async {
      final s = DesktopWorkbenchSession()
        ..preRenderExecutor = _B2StubPreRenderExecutor()
        ..demoPreRenderSourcePath = '/tmp/b2-source.mp4'
        ..demoPreRenderOutputDir = '/tmp/b2-prerender';
      addTearDown(s.dispose);

      s.syncPreRenderSegmentsFromTimeline();
      expect(s.preRenderSegments, isNotEmpty);
      expect(
        s.preRenderSegments.every((seg) => !seg.id.startsWith('demo-seg-')),
        isTrue,
      );

      // Mark all segments valid (as after a pre-render pass)
      await s.runDirtyPreRenders();
      expect(s.preRenderValidCount, s.preRenderSegments.length);
      expect(s.preRenderStaleCount, 0);

      // Edit one clip's gain -> only that clip's segment becomes stale; other clip segments stay valid
      final targetClip = s.clips.first;
      s.setClipGain(targetClip.id, -6.0);
      expect(s.preRenderStaleCount, greaterThanOrEqualTo(1));
      if (s.preRenderSegments.length > 1) {
        expect(s.preRenderValidCount, greaterThanOrEqualTo(1));
      }

      // Undo back to prior gain -> fingerprint matches previously valid artifact, reused without re-render!
      s.undo();
      expect(s.preRenderStaleCount, 0);
      expect(s.preRenderValidCount, s.preRenderSegments.length);
    });
  });

  group('B2 ProfessionalWorkbenchController invalidation bridge & staleExportJobIds loop', () {
    test('clip edit invalidates overlapping SmartRenderCache range, preserves tail, and writes staleExportJobIds without auto-rerunning export', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = ProfessionalWorkbenchController(s);

      // Populate SmartRenderCache over 0..15s
      const fp = 'test-smart-cache-fp';
      c.cache.put(
        id: 'seg-0-15',
        fingerprint: fp,
        range: exchange.InterchangeRange(
          start: exchange.InterchangeTime(numerator: 0, denominator: 1000000),
          end: exchange.InterchangeTime(numerator: 15000000, denominator: 1000000),
        ),
      );

      // Enqueue an export job
      final exportId = c.enqueue(exchange.ExportPreset.h264);
      expect(s.staleExportJobIds, isEmpty);
      expect(c.queue.jobs, hasLength(1));

      // Caption sidecar edit -> zero burn-in: MUST NOT invalidate SmartRenderCache or mark export stale
      s.putCaptionSidecar(
        const WorkbenchCaptionSidecar(
          id: 'cap-1',
          uri: 'captions/en.srt',
          format: 'srt',
          hash: 'abc123',
        ),
      );
      expect(c.cache.stats.dirtyRanges, isEmpty);
      expect(s.staleExportJobIds, isEmpty);

      // Edit first clip's gain -> invalidates clip's range in SmartRenderCache and marks export stale
      final clip = s.clips.first;
      s.setClipGain(clip.id, -4.5);

      expect(c.cache.stats.dirtyRanges, isNotEmpty);
      // Unchanged tail beyond clip.endUs stays valid in SmartRenderCache
      final tailLookup = c.cache.query(
        fingerprint: fp,
        range: exchange.InterchangeRange(
          start: exchange.InterchangeTime(
            numerator: clip.endUs + 1000000,
            denominator: 1000000,
          ),
          end: exchange.InterchangeTime(numerator: 15000000, denominator: 1000000),
        ),
      );
      expect(tailLookup.isFullHit, isTrue);

      // Export job is marked stale and NEVER silently re-enqueued or auto-started
      expect(s.staleExportJobIds, contains(exportId));
      expect(c.queue.jobs, hasLength(1));
      expect(c.queue.job(exportId)!.status, exchange.RenderJobStatus.queued);

      // One-click re-enqueue clears staleExportJobIds
      final newId = c.reEnqueueStaleExport(exportId);
      expect(newId, isNot(equals(exportId)));
      expect(s.staleExportJobIds, isNot(contains(exportId)));
      expect(s.staleExportJobIds, isNot(contains(newId)));
      expect(c.queue.jobs, hasLength(2));
    });
  });

  group('B2 Export status strip & queue UI stale prompt + >=48dp one-click re-enqueue', () {
    testWidgets('ProfessionalTaskBar shows 「工程已改，需重新入队」 and >=48x48dp one-click re-enqueue clears stale state without dialogs', (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = ProfessionalWorkbenchController(s);
      final exportId = c.enqueue(exchange.ExportPreset.h264);

      // Trigger real edit so staleExportJobIds gets populated
      s.setClipGain(s.clips.first.id, -3.0);
      expect(s.staleExportJobIds, contains(exportId));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ProfessionalTaskBar(
                  controller: c,
                  onOpenExport: () {},
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: ProfessionalRenderQueueCore(
                      controller: c,
                      onChanged: s.refreshUi,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Task bar displays 「工程已改，需重新入队」
      expect(find.textContaining('工程已改，需重新入队'), findsWidgets);

      // One-click re-enqueue button in task bar has >= 48x48dp touch target
      final taskBarReenqueue = find.byKey(Key('pro-task-bar-reenqueue-$exportId'));
      expect(taskBarReenqueue, findsOneWidget);
      final taskBarSize = tester.getSize(taskBarReenqueue);
      expect(taskBarSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(taskBarSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      // Queue core also has >= 48x48dp re-enqueue button
      final queueReenqueue = find.byKey(Key('pro-queue-job-reenqueue-$exportId'));
      expect(queueReenqueue, findsOneWidget);
      final queueBtnSize = tester.getSize(queueReenqueue);
      expect(queueBtnSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(queueBtnSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      // Tap one-click re-enqueue in task bar -> zero dialogs, clears stale, enqueues replacement
      await tester.tap(taskBarReenqueue);
      await tester.pumpAndSettle();

      expect(s.staleExportJobIds, isEmpty);
      expect(c.queue.jobs, hasLength(2));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);
    });
  });
}

final class _B2StubPreRenderExecutor implements PreRenderExecutorPort {
  @override
  Future<PreRenderExecuteResult> renderSegment({
    required String sourcePath,
    required TimelinePreRenderSegment segment,
    required String outputPath,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) async => PreRenderExecuteResult(
    segmentId: segment.id,
    outputPath: outputPath,
    cacheHit: false,
    cancelled: false,
    sizeBytes: 4096,
  );
}
