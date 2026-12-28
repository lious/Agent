import 'dart:convert';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

final class _FakePreRenderExecutor implements PreRenderExecutorPort {
  int callCount = 0;

  @override
  Future<PreRenderExecuteResult> renderSegment({
    required String sourcePath,
    required TimelinePreRenderSegment segment,
    required String outputPath,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) async {
    callCount++;
    return PreRenderExecuteResult(
      segmentId: segment.id,
      outputPath: outputPath,
      cacheHit: false,
      cancelled: false,
      sizeBytes: 4096,
    );
  }
}

Future<void> _pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession session, {
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
  bool pairingIsWeb = false,
  RenderQueueStoragePort? renderQueueStorage,
  InterchangeFileSaver? interchangeFileSaver,
  InterchangeFileOpener? interchangeFileOpener,
}) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: kind,
      pairingIsWeb: pairingIsWeb,
      session: session,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const exchange.UnavailableRenderExecutor(),
      renderQueueStorage: renderQueueStorage,
      interchangeFileSaver: interchangeFileSaver,
      interchangeFileOpener: interchangeFileOpener,
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const motion.UnavailableLocalVisionTracker(),
      portraitMatter: const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
      proxyTranscoder: const UnavailableProxyTranscoder(),
      preRenderExecutor: const UnavailablePreRenderExecutor(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('D7 T1: Render Queue persistence (saved / unsaved / Web / memory-only)', () {
    test(
      'saved project persists queue to <projectRoot>/render_queue.json; reopen restores unfinished as interrupted (retryable/clearable) and keeps completed without re-publishing',
      () async {
        final storage = InMemoryRenderQueueStoragePort();
        final s1 = DesktopWorkbenchSession()
          ..boundDraftId = 'draft-saved-1'
          ..projectRoot = '/tmp/studio-projects/draft-saved-1';
        addTearDown(s1.dispose);
        final c1 = s1.professional..renderQueueStorage = storage;

        // 1. Completed job with output path
        final completedId = c1.enqueue(exchange.ExportPreset.h264);
        final started = c1.queue.startNext()!;
        expect(started.id, completedId);
        c1.queue.updateProgress(completedId, 1.0);
        c1.jobResults[completedId] = const exchange.RenderExecutionResult(
          outputPath: '/tmp/studio-projects/draft-saved-1/out.mp4',
          cacheHit: false,
          durationUs: 5000000,
          encoderNote: 'libx264',
        );
        c1.queue.complete(completedId);

        // 2. Unfinished queued job
        final queuedId = c1.enqueue(exchange.ExportPreset.prores);

        // 3. Unfinished paused job
        final pausedId = c1.enqueue(exchange.ExportPreset.webm);
        c1.pauseRenderJob(pausedId);

        await c1.persistRenderQueue();
        expect(
          storage.savedByProjectPath['/tmp/studio-projects/draft-saved-1/render_queue.json'],
          isNotNull,
        );
        expect(c1.renderQueueStorageMode, RenderQueueStorageMode.savedProjectFile);

        // Reopen into a fresh session/controller
        final s2 = DesktopWorkbenchSession()
          ..boundDraftId = 'draft-saved-1'
          ..projectRoot = '/tmp/studio-projects/draft-saved-1';
        addTearDown(s2.dispose);
        final c2 = s2.professional..renderQueueStorage = storage;

        final restored = await c2.restoreRenderQueue();
        expect(restored, 3);

        // Completed job stays completed with its output path and is not picked up by peekNext
        final restoredCompleted = c2.queue.job(completedId)!;
        expect(restoredCompleted.status, exchange.RenderJobStatus.completed);
        expect(
          c2.jobResults[completedId]?.outputPath,
          '/tmp/studio-projects/draft-saved-1/out.mp4',
        );

        // Unfinished jobs restore as interrupted; queue.peekNext() is null (no auto re-run)
        expect(c2.isJobInterrupted(queuedId), isTrue);
        expect(c2.isJobInterrupted(pausedId), isTrue);
        expect(c2.queue.peekNext(), isNull);

        // User can retry one interrupted job and clear the other
        c2.retryRenderJob(queuedId);
        expect(c2.isJobInterrupted(queuedId), isFalse);
        expect(c2.queue.job(queuedId)!.status, exchange.RenderJobStatus.queued);

        await c2.clearRenderJob(pausedId);
        expect(c2.isJobInterrupted(pausedId), isFalse);
        expect(c2.visibleQueueJobs.any((j) => j.id == pausedId), isFalse);
      },
    );

    test(
      'unsaved desktop project writes to temp queue store and migrates to projectRoot on first save; unconfigured host shows memory-only notice',
      () async {
        final storage = InMemoryRenderQueueStoragePort();
        final s = DesktopWorkbenchSession()
          ..boundDraftId = 'draft-unsaved-1'
          ..projectRoot = null;
        addTearDown(s.dispose);
        final c = s.professional..renderQueueStorage = storage;

        expect(c.renderQueueStorageMode, RenderQueueStorageMode.unsavedLocalTemp);
        c.enqueue(exchange.ExportPreset.h264);
        await c.persistRenderQueue();
        expect(storage.unsavedByDraftId['draft-unsaved-1'], isNotNull);
        expect(storage.savedByProjectPath, isEmpty);

        // First save assigns projectRoot and migrates
        s.projectRoot = '/tmp/studio-projects/draft-unsaved-1';
        final migrated = await c.migrateRenderQueueToSavedProject(s.projectRoot!);
        expect(migrated, isTrue);
        expect(storage.unsavedByDraftId['draft-unsaved-1'], isNull);
        expect(
          storage.savedByProjectPath['/tmp/studio-projects/draft-unsaved-1/render_queue.json'],
          isNotNull,
        );

        // Unconfigured host (no storage port)
        final sMem = DesktopWorkbenchSession()..boundDraftId = 'draft-mem';
        addTearDown(sMem.dispose);
        expect(
          sMem.professional.renderQueueStorageMode,
          RenderQueueStorageMode.memoryOnly,
        );
        expect(
          sMem.professional.renderQueueStorageNotice,
          '工程未保存且未配置本地队列存储，重开后队列不会恢复',
        );
      },
    );

    testWidgets(
      'Web host stores queue under localStorage key studio.renderQueue.<draftId> and shows Web honesty notice in queue rail',
      (tester) async {
        final webStorage = InMemoryRenderQueueStoragePort(isWeb: true);
        final s = DesktopWorkbenchSession()..boundDraftId = 'web-draft-42';
        addTearDown(s.dispose);
        await _pumpShell(
          tester,
          s,
          kind: StudioPlatformUxKind.webDesktop,
          pairingIsWeb: true,
          renderQueueStorage: webStorage,
        );

        s.openExportRail();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pro-queue-storage-notice')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Web 端无本地文件导出路径，队列记录保存在浏览器存储中（可能被浏览器清理）；不支持本地编码时任务按能力说明失败',
          ),
          findsOneWidget,
        );

        s.professional.enqueue(exchange.ExportPreset.h264);
        await s.professional.persistRenderQueue();
        expect(
          webStorage.webLocalStorage['studio.renderQueue.web-draft-42'],
          isNotNull,
        );
      },
    );
  });

  group('D7 T2 & T3: Smart PreRender honest status, empty state & fingerprint invalidation', () {
    testWidgets(
      'T2: unavailable executor / missing source keeps dirty segments stale with zero mem:// or 2048; empty segments show empty state',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.syncPreRenderSegmentsFromTimeline();
        expect(s.preRenderSegments, isNotEmpty);

        await s.runDirtyPreRenders();
        expect(s.preRenderValidCount, 0);
        expect(s.preRenderStaleCount, s.preRenderSegments.length);
        for (final seg in s.preRenderSegments) {
          expect(seg.status, TimelinePreRenderStatus.stale);
          expect(seg.cacheUri, isNot(contains('mem://')));
          expect(seg.sizeBytes, isNot(2048));
          expect(seg.errorMessage, isNotEmpty);
        }

        // Clear all clips -> empty state, runDirtyPreRenders must NOT seed demo segments
        for (final clip in List.of(s.clips)) {
          s.selectClip(clip.id);
          s.deleteSelected();
        }
        s.syncPreRenderSegmentsFromTimeline();
        expect(s.preRenderSegments, isEmpty);
        await s.runDirtyPreRenders();
        expect(s.preRenderSegments, isEmpty);
        expect(s.preRenderValidCount, 0);
        expect(s.preRenderStaleCount, 0);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: SmartPreRenderStatusBar(session: s)),
          ),
        );
        expect(
          find.byKey(const Key('smart-prerender-empty-state')),
          findsOneWidget,
        );
        expect(find.text('当前无预渲染区段'), findsOneWidget);
      },
    );

    test(
      'T3: modifying clip color grading or sequence fileLut invalidates corresponding pre-render segment fingerprint',
      () async {
        final fakeExec = _FakePreRenderExecutor();
        final s = DesktopWorkbenchSession()
          ..preRenderExecutor = fakeExec
          ..demoPreRenderSourcePath = '/tmp/source.mp4'
          ..demoPreRenderOutputDir = '/tmp/prerender-out';
        addTearDown(s.dispose);

        s.syncPreRenderSegmentsFromTimeline();
        await s.runDirtyPreRenders();
        expect(s.preRenderValidCount, s.preRenderSegments.length);
        expect(s.preRenderStaleCount, 0);
        final firstClipId = s.clips.first.id;
        final fpBeforeColor = s.preRenderSegments
            .firstWhere((seg) => seg.id == 'seg-$firstClipId')
            .contentFingerprint;

        // Modify first clip's color grading via commitProfessional
        final nextPro = Map<String, dynamic>.from(s.professionalData);
        nextPro['clips'] = {
          firstClipId: {
            'colorGrade': {'exposure': 0.75, 'contrast': 1.2},
          },
        };
        s.commitProfessional(nextPro, message: '调色修改');
        final segAfterColor = s.preRenderSegments.firstWhere(
          (seg) => seg.id == 'seg-$firstClipId',
        );
        expect(segAfterColor.contentFingerprint, isNot(fpBeforeColor));
        expect(segAfterColor.status, TimelinePreRenderStatus.stale);
        expect(s.preRenderStaleCount, greaterThanOrEqualTo(1));

        // Re-render to valid, then apply sequence fileLut -> all segments become stale
        await s.runDirtyPreRenders();
        expect(s.preRenderStaleCount, 0);
        expect(s.preRenderValidCount, s.preRenderSegments.length);

        const cube = '''
TITLE "D7 Test LUT"
LUT_3D_SIZE 2
0.0 0.0 0.0
1.0 0.0 0.0
0.0 1.0 0.0
1.0 1.0 0.0
0.0 0.0 1.0
1.0 0.0 1.0
0.0 1.0 1.0
1.0 1.0 1.0
''';
        s.professional.applySequenceFileLut(cube);
        expect(s.preRenderStaleCount, s.preRenderSegments.length);
        expect(s.preRenderValidCount, 0);

        // Undo sequence fileLut restores valid cached segments
        s.undo();
        expect(s.preRenderStaleCount, 0);
        expect(s.preRenderValidCount, s.preRenderSegments.length);
      },
    );
  });

  group('D7 T4: Interchange file saver/opener ports & fallback honesty', () {
    testWidgets(
      'when ports are injected, save/open buttons work and show loss report before import',
      (tester) async {
        String? savedFileName;
        String? savedContent;
        final s = DesktopWorkbenchSession()..boundDraftId = 'd7-interchange';
        addTearDown(s.dispose);

        final exportedOtio = s.professional.exportProject('OTIO').document;
        await _pumpShell(
          tester,
          s,
          interchangeFileSaver: ({
            required String suggestedFileName,
            required String content,
          }) async {
            savedFileName = suggestedFileName;
            savedContent = content;
            return '/tmp/interchange/$suggestedFileName';
          },
          interchangeFileOpener: ({
            required List<String> allowedExtensions,
          }) async {
            expect(allowedExtensions, contains('otio'));
            return exportedOtio;
          },
        );

        s.openInterchangeRail();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pro-interchange-file-port-notice')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('pro-interchange-save-file')));
        await tester.pumpAndSettle();
        expect(savedFileName, 'd7-interchange.otio');
        expect(savedContent, isNotEmpty);
        expect(find.textContaining('已保存互通文件'), findsOneWidget);

        await tester.tap(find.byKey(const Key('pro-interchange-open-file')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-interchange-loss-report')),
          findsOneWidget,
        );
        expect(find.textContaining('导入前损失报告'), findsOneWidget);
      },
    );

    testWidgets(
      'when ports are NOT injected (e.g. Web), file buttons are disabled with honest notice while text roundtrip still works',
      (tester) async {
        final s = DesktopWorkbenchSession()..boundDraftId = 'd7-web-interchange';
        addTearDown(s.dispose);

        await _pumpShell(
          tester,
          s,
          kind: StudioPlatformUxKind.webDesktop,
          pairingIsWeb: true,
        );

        s.openInterchangeRail();
        await tester.pumpAndSettle();

        final saveBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('pro-interchange-save-file')),
        );
        final openBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('pro-interchange-open-file')),
        );
        expect(saveBtn.onPressed, isNull);
        expect(openBtn.onPressed, isNull);
        expect(
          find.byKey(const Key('pro-interchange-file-port-notice')),
          findsOneWidget,
        );
        expect(
          find.text('此平台未配置本地文件读写端口，请使用下方文本复制/粘贴互通'),
          findsOneWidget,
        );

        // Text roundtrip still works and displays loss report before import
        final rtBtn = find.byKey(const Key('pro-interchange-roundtrip'));
        await tester.ensureVisible(rtBtn);
        await tester.tap(rtBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-interchange-loss-report')),
          findsOneWidget,
        );
      },
    );
  });

  group('D7 T5 & T6: Real crash recovery, no demo undo pollution & honest software codec', () {
    testWidgets(
      'T5: crash recovery reads real autosave records (no snap-ok demo), and demo probes/audits/recovery do not pollute Undo/Redo',
      (tester) async {
        final s = DesktopWorkbenchSession()..boundDraftId = 'd7-recovery';
        addTearDown(s.dispose);
        final c = s.professional;

        expect(s.canUndo, isFalse);

        // Empty autosave records -> honest empty state, no snap-ok
        c.runCrashRecoveryPlan();
        expect(c.crashRecoveryPlan, isNull);
        expect(c.snapshotRecoveryNote, contains('暂无自动保存记录'));
        expect(c.snapshotRecoveryNote, isNot(contains('snap-ok')));
        expect(s.canUndo, isFalse);

        // Hardware probe, roundtrip audit, snapshot diff must NOT write to undo history
        c.planHardwareCodec();
        c.runInterchangeRoundtripAudit();
        c.runProjectSnapshotDiff();
        expect(s.canUndo, isFalse);

        // Render empty state in Phase 13 widget
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(children: phase13SnapshotRecoveryWidgets(c)),
            ),
          ),
        );
        expect(find.byKey(const Key('p13-recovery-empty')), findsOneWidget);

        // Record a real autosave snapshot, then mutate timeline, then run crash recovery
        final originalClipCount = s.clips.length;
        final rec = s.recordAutosaveSnapshot(label: '真实自动保存 #1');
        s.selectClip(s.clips.first.id);
        s.deleteSelected();
        expect(s.clips.length, originalClipCount - 1);
        final undoBeforeRecovery = s.canUndo;

        c.runCrashRecoveryPlan();
        expect(c.crashRecoveryPlan, isNotNull);
        expect(c.crashRecoveryPlan!.recoverySnapshot?.snapshotId, rec.id);
        expect(
          c.crashRecoveryPlan!.recoverySnapshot?.snapshotId,
          isNot('snap-ok'),
        );
        expect(s.canUndo, undoBeforeRecovery);

        // User-triggered restore loads the real autosave snapshot
        expect(c.restoreAutosaveRecord(rec.id), isTrue);
        expect(s.clips.length, originalClipCount);
      },
    );

    testWidgets(
      'T6: hardware encoding stays disabled and UI reports software encoder libx264',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = s.professional;

        expect(c.hardwareEncodingEnabled, isFalse);
        expect(c.activeVideoEncoderName, 'libx264');

        c.setPreferHardwareEncoder(true);
        expect(c.hardwareCodecPlan, isNotNull);
        expect(c.hardwareCodecPlan!.isHardware, isFalse);
        expect(c.hardwareCodecPlan!.encoder, 'libx264');
        expect(c.hardwareCodecNote, contains('未启用'));
        expect(c.hardwareCodecNote, contains('libx264'));
        expect(s.canUndo, isFalse);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(children: phase11HardwareCodecWidgets(c)),
            ),
          ),
        );
        expect(find.byKey(const Key('p11-hw-codec-status')), findsOneWidget);
        expect(
          find.text('硬件编码：未启用 · 当前输出编码器：软件编码 (libx264)'),
          findsOneWidget,
        );
      },
    );
  });

  group('D7 verification regressions', () {
    test('T1: enqueue after restoring a persisted queue creates a unique job', () async {
      final storage = InMemoryRenderQueueStoragePort();
      final first = DesktopWorkbenchSession()
        ..boundDraftId = 'restore-id'
        ..projectRoot = '/tmp/studio-projects/restore-id';
      addTearDown(first.dispose);
      final c1 = first.professional..renderQueueStorage = storage;
      final original = c1.enqueue(exchange.ExportPreset.h264);
      await c1.persistRenderQueue();

      final second = DesktopWorkbenchSession()
        ..boundDraftId = 'restore-id'
        ..projectRoot = '/tmp/studio-projects/restore-id';
      addTearDown(second.dispose);
      final c2 = second.professional..renderQueueStorage = storage;
      expect(await c2.restoreRenderQueue(), 1);
      final next = c2.enqueue(exchange.ExportPreset.h264);
      expect(next, isNot(original));
      expect(c2.visibleQueueJobs.map((j) => j.id), containsAll([original, next]));
      expect(c2.isJobInterrupted(original), isTrue);
      expect(c2.isJobInterrupted(next), isFalse);

      await c2.clearRenderJob(next);
      final third = c2.enqueue(exchange.ExportPreset.h264);
      expect(c2.visibleQueueJobs.map((j) => j.id), contains(third));
      expect({original, next}.contains(third), isFalse);
    });

    test('T3: document motion and mask effects invalidate only the affected clip', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final firstId = s.clips.first.id;
      final secondId = s.clips[1].id;
      s.syncPreRenderSegmentsFromTimeline();
      String fp(String id) => s.preRenderSegments
          .firstWhere((seg) => seg.id == 'seg-$id').contentFingerprint;

      for (final type in ['transform2d', 'mask', 'opacity']) {
        final beforeFirst = fp(firstId);
        final beforeSecond = fp(secondId);
        final d = jsonDecode(jsonEncode(s.professionalData)) as Map<String, dynamic>;
        final doc = d['nleDocument'] is Map
            ? d['nleDocument'] as Map<String, dynamic>
            : <String, dynamic>{};
        final effects = doc['effects'] is List ? doc['effects'] as List : <dynamic>[];
        effects.add({
          'id': 'effect-$type',
          'type': type,
          'enabled': true,
          'owner': {'kind': 'clip', 'id': firstId},
          'parameters': {'value': 0.5},
        });
        doc['effects'] = effects;
        d['nleDocument'] = doc;
        s.commitProfessional(d, message: 'visual effect');
        expect(fp(firstId), isNot(beforeFirst), reason: type);
        expect(fp(secondId), beforeSecond, reason: type);
      }
    });
  });
}
