import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_drafts_storage.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_sdk/studio_sdk.dart';

/// Phase 40 commercial end-to-end chains (cloud-runnable Linux).
/// Does not claim Web encode, Android AVD, I-010 device, or I-023 closeout.
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;

  @override
  String get capabilityNote => 'CapturingRenderExecutor (commercial-e2e)';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    lastRequest = request;
    request.onProgress?.call(1);
    return exchange.RenderExecutionResult(
      outputPath: request.outputPath,
      cacheHit: false,
      durationUs: 2 * 1000000,
      encoderNote: 'captured-no-encode',
      bytes: 0,
    );
  }

  @override
  Future<void> cancel(String jobId) async {}
}

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  exchange.RenderJobExecutor? renderExecutor,
  String? renderOutputDirectory,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.webDesktop,
      session: s,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: renderExecutor ?? const UnavailableRenderExecutor(),
      renderOutputDirectory: renderOutputDirectory,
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

Future<void> click(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

void seedExportMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-e2e-media',
        sourceHash: 'c' * 64,
        uri: 'fixture-p40-e2e.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-p40-e2e.mp4',
      type: MediaBinType.video,
    ),
  );
}

EditorAiActionOutcome _asrOk() => const EditorAiActionOutcome(
      capabilityId: 'asrSubtitles',
      status: EditorAiActionStatus.succeeded,
      summary: 'ASR transcript',
      artifactPath: '/tmp/studio-p40-asr.srt',
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );

void main() {
  testWidgets(
    'commercial E2E CHAIN-import-edit-export-reopen: edit→bake→execute→draft save→restore→re-export',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedExportMedia(s);

      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-e2e-renders',
      );

      // Edit via UI: select clip, ruler tap scrub (onTapDown), 分割 button.
      final clipCountBefore = s.clips.length;
      await click(t, 'workbench-clip-clip-v1');
      final ruler = find.byKey(const Key('workbench-ruler'));
      await t.ensureVisible(ruler);
      final box = t.getRect(ruler);
      await t.tapAt(Offset(box.left + box.width * 0.25, box.center.dy));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThan(clipCountBefore));
      final editedClipIds = s.clips.map((c) => c.id).toList()..sort();
      final editedSnapshot = jsonEncode([
        for (final c in s.clips)
          {
            'id': c.id,
            'startUs': c.startUs,
            'durationUs': c.durationUs,
            'sourceInUs': c.sourceInUs,
          },
      ]);

      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      final c = s.professional;
      expect(c.finisherBakeVideoFilterGraph, isNotEmpty);
      expect(c.finisherBakeAudioFilterGraph, isNotEmpty);
      final videoGraph = c.finisherBakeVideoFilterGraph;
      final audioGraph = c.finisherBakeAudioFilterGraph;

      // Execute via queue UI buttons (not session.enqueue/runQueuedJob).
      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');
      expect(capturing.lastRequest, isNotNull);
      expect(capturing.lastRequest!.videoFilterComplex, videoGraph);
      expect(capturing.lastRequest!.audioFilterComplex, audioGraph);

      // Product save path: creation-draft project payload (codec round-trip).
      final drafts = CreationDraftsController(seed: []);
      addTearDown(drafts.dispose);
      final draft = drafts.create(title: 'p40-e2e-reopen');
      drafts.saveProject(draft.id, s.toProjectJson());
      final baked = s.professionalData['finisherBake'];
      expect(baked, isA<Map>());
      expect((baked as Map)['videoFilterGraph'], videoGraph);
      expect(baked['audioFilterGraph'], audioGraph);

      final encoded = CreationDraftsCodec.encode(drafts.drafts);
      final decoded = CreationDraftsCodec.decode(encoded);
      expect(decoded.warning, isNull);
      final saved = decoded.drafts.singleWhere((d) => d.id == draft.id);
      expect(saved.project['clips'], isNotEmpty);
      expect(saved.project['professional'], isNotEmpty);

      // Reopen into a fresh session (in-process restore; not a cold OS process).
      final reopened = DesktopWorkbenchSession();
      addTearDown(reopened.dispose);
      expect(reopened.restoreProjectJson(saved.project), isTrue);
      final reopenedIds = reopened.clips.map((c) => c.id).toList()..sort();
      expect(reopenedIds, editedClipIds);
      expect(
        jsonEncode([
          for (final c in reopened.clips)
            {
              'id': c.id,
              'startUs': c.startUs,
              'durationUs': c.durationUs,
              'sourceInUs': c.sourceInUs,
            },
        ]),
        editedSnapshot,
      );
      expect(reopened.media.any((e) => e.source.assetId == 'p40-e2e-media'), isTrue);
      final restoredBake = reopened.professionalData['finisherBake'];
      expect(restoredBake, isA<Map>());
      expect((restoredBake as Map)['videoFilterGraph'], videoGraph);
      expect(restoredBake['audioFilterGraph'], audioGraph);

      // After reopen, controller bake fields are not auto-hydrated from JSON.
      // Re-plan (same op as p36-bake-plan) and execute with an explicit executor.
      final capturing2 = CapturingRenderExecutor();
      // Re-plan via UI after restore (bake fields not auto-hydrated from JSON).
      await pumpShell(
        t,
        reopened,
        renderExecutor: capturing2,
        renderOutputDirectory: '/tmp/studio-p40-e2e-renders-reopen',
      );
      await click(t, 'pro-render-queue');
      expect(find.byKey(const Key('p36-bake-plan')), findsOneWidget);
      await click(t, 'p36-bake-plan');
      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');
      expect(capturing2.lastRequest, isNotNull);
      expect(capturing2.lastRequest!.videoFilterComplex, videoGraph);
      expect(capturing2.lastRequest!.audioFilterComplex, audioGraph);
    },
  );

  testWidgets(
    'commercial E2E CHAIN-caption-full: hand-edit→ASR lock→QA overlap/autofix→ASS font warn→list',
    (t) async {
      final dir = Directory.systemTemp.createTempSync('p40-caption-e2e-');
      // GH Actions Flutter sqlite3 binaries are not the pinned approved
      // provenance (SQLITE_RUNTIME_NOT_APPROVED). Local box keeps strict check.
      final ci = Platform.environment['CI'] == 'true';
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata'},
        ),
        databasePath: '${dir.path}/db',
        tenantId: 'local',
        workspaceId: 'p40-caption-e2e',
        allowUnqualifiedSqliteForDevelopment: ci,
      );
      addTearDown(() async {
        w.close();
        dir.deleteSync(recursive: true);
        await t.binding.setSurfaceSize(null);
      });
      await t.binding.setSurfaceSize(const Size(1100, 2200));
      await t.pumpWidget(FoundationApp(workspace: w));
      await t.tap(find.byKey(const Key('caption-panel')));
      await t.pumpAndSettle();

      Future<void> enter(String key, String value) async {
        await t.ensureVisible(find.byKey(Key(key)));
        await t.enterText(find.byKey(Key(key)), value);
      }

      Future<void> tap(String key) async {
        await t.ensureVisible(find.byKey(Key(key)));
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
      }

      await enter('caption-text', 'Hand edited line');
      await enter('caption-start', '0');
      await enter('caption-duration', '1000');
      await tap('caption-add');
      expect(w.current.revision, BigInt.one);
      expect(find.textContaining('hand-edited'), findsWidgets);
      final captions = (w.current.toJson()['captions'] as List).cast<Map>();
      expect(captions, hasLength(1));
      expect(captions.single['text'], 'Hand edited line');
      expect(
        (captions.single['manualFields'] as List).toSet(),
        containsAll(['text', 'timing']),
      );

      final writeback = EditorAiWritebackController(
        port: WorkspaceProjectCommandPort(w),
      );
      expect(
        () => writeback.applySucceededOutcome(
          _asrOk(),
          captions: [
            CaptionCue('ai-overlap', TimeRange(Q.of(0), Q.of(1)), 'clobber'),
          ],
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            aiWritebackManualCaptionProtected,
          ),
        ),
      );
      expect((w.current.toJson()['captions'] as List), hasLength(1));

      await writeback.applySucceededOutcome(
        _asrOk(),
        captions: [
          CaptionCue('ai-gap', TimeRange(Q.of(1), Q.of(1)), 'ASR gap fill'),
        ],
      );
      await t.pumpAndSettle();
      t.takeException();
      final afterAsr = (w.current.toJson()['captions'] as List).cast<Map>();
      expect(afterAsr, hasLength(2));
      expect(
        afterAsr.singleWhere((c) => c['id'] == captions.single['id'])['text'],
        'Hand edited line',
      );
      expect(
        afterAsr.singleWhere((c) => c['id'] == 'ai-gap')['text'],
        'ASR gap fill',
      );
      expect(find.textContaining('hand-edited'), findsWidgets);

      final qaCues = [
        CaptionQaCue(
          id: 'c1',
          startMs: 0,
          endMs: 2000,
          text: 'Hello world from the first cue.',
        ),
        CaptionQaCue(
          id: 'c2',
          startMs: 1500,
          endMs: 3600,
          text: 'This cue overlaps the previous one on purpose.',
        ),
        CaptionQaCue(
          id: 'c4',
          startMs: 8000,
          endMs: 9500,
          text: '这是一段被用户手改过的超长超长超长超长超长超长超长超长超长超长中文字幕绝不能被自动换行。',
          userEdited: true,
        ),
      ];
      final inspect =
          CaptionQaEngine(preset: CaptionQaPreset.netflix).inspect(qaCues);
      expect(inspect.errorCount, greaterThan(0));
      expect(
        inspect.violations.any((i) => i.code == CaptionQaCodes.overlap),
        isTrue,
      );
      final fixed =
          CaptionAutoFixer(preset: CaptionQaPreset.netflix).fix(qaCues);
      expect(fixed.skippedUserEditedCount, greaterThan(0));

      // Export path: policy required, then substitute + layout warning on the
      // live hand-edited + ASR caption store (same CaptionFormats stack as UI).
      final store = CaptionStore([
        CaptionCue(
          captions.single['id'] as String,
          TimeRange(Q.of(0), Q.of(1)),
          'Hand edited line',
          manualFields: const {'text', 'timing'},
        ),
        CaptionCue('ai-gap', TimeRange(Q.of(1), Q.of(1)), 'ASR gap fill'),
      ]);
      expect(
        () => CaptionFormats.export(store, CaptionFormat.ass),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'ASS_EXPORT_FONT_POLICY_REQUIRED',
          ),
        ),
      );
      final policy = AssFontLayoutPolicy(
        requestedFontFamily: 'MissingLicensedFont',
        fallbackFontFamilies: const ['StudioTestNoto'],
        availableFontFamilies: const {'StudioTestNoto'},
      );
      final exported = CaptionFormats.export(
        store,
        CaptionFormat.ass,
        fontPolicy: policy,
      );
      expect(
        exported.warnings,
        containsAll([
          'ASS_FONT_SUBSTITUTED:MissingLicensedFont->StudioTestNoto',
          'ASS_LAYOUT_MAY_CHANGE',
        ]),
      );
      expect(exported.text, contains('StudioTestNoto'));
      expect(
        exported.text,
        isNot(contains('Style: Default,MissingLicensedFont,')),
      );
      final out = File('${dir.path}/out.ass');
      out.writeAsStringSync(exported.text);
      expect(out.existsSync(), isTrue);
      expect(find.textContaining('hand-edited'), findsWidgets);
    },
  );

  testWidgets(
    'commercial E2E CHAIN-caption-full workbench panels: AI protect→QA autofix→burnin ASS',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);

      await click(t, 'pro-tab-动态字幕');
      await click(t, 'p8-caption-ai-run');
      expect(s.professional.captionAiNote, isNotNull);
      expect(s.professional.captionAiNote!, contains('protectedSkipped='));
      expect(
        s.professional.data['clips'],
        isNotNull,
      );

      await click(t, 'p11-caption-qa-inspect');
      expect(s.professional.captionQaReport, isNotNull);
      expect(s.professional.captionQaReport!.errorCount, greaterThan(0));
      await click(t, 'p11-caption-qa-autofix');
      expect(s.professional.captionQaNote, contains('skippedUserEdited='));
      expect(
        (s.professional.data['captionAutoFix'] as Map)['skippedUserEdited'],
        greaterThan(0),
      );

      await click(t, 'p22-caption-plan');
      expect(s.professional.captionBurninPlan, isNotNull);
      expect(s.professional.captionBurninPlan!.ass, isNotEmpty);
      expect(s.professional.captionBurninPlan!.canonicalHash, isNotEmpty);
      expect(find.byKey(const Key('p22-caption-ass')), findsOneWidget);
    },
  );
}
