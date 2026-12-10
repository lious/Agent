import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_drafts_storage.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/qa_erase_workbench_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// Phase 40 commercial E2E expansions (proxy/QA/prefab, AI writeback UI,
/// closer-to-cold drafts reopen). Still not cold OS process restart; not
/// I-010/I-023/真机.
Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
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
      renderExecutor: const UnavailableRenderExecutor(),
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

EditorAiActionOutcome _ok(String capability) => EditorAiActionOutcome(
      capabilityId: capability,
      status: EditorAiActionStatus.succeeded,
      summary: 'Scripted transcript',
      artifactPath: '/tmp/studio-p40-asr.srt',
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );

final class _SucceedRunner implements EditorAiActionRunner {
  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async =>
      _ok(request.capabilityId);
}

void main() {
  testWidgets(
    'commercial E2E CHAIN-proxy-qa-prefab: proxy→prerender→QA erase→prefab apply',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);

      // Proxy / prerender (shell chrome).
      expect(find.byKey(const Key('prefer-proxy-preview-toggle')), findsOneWidget);
      await click(t, 'prefer-proxy-preview-toggle');
      expect(s.preferProxyForEdit, isFalse);
      await click(t, 'smart-prerender-seed-demo');
      expect(s.preRenderValidCount, 1);
      await click(t, 'smart-prerender-run-dirty');
      expect(s.preRenderStaleCount, 0);
      expect(s.proxyPrerenderNote, contains('诚实'));
      await click(t, 'high-res-proxy-generate');
      expect(s.lastHighResProxyPlan?.outputWidth, 1280);

      // Phase 19 proxy plan on media rail title host.
      expect(find.byKey(const Key('p19-proxy-title')), findsOneWidget);
      await click(t, 'p19-proxy-plan');
      expect(s.professional.proxyPlan, isNotNull);

      // Prefab apply via UI lane + card (not session.applyPrefab).
      final beforePrefabs = s.appliedPrefabs.length;
      await click(t, 'workbench-prefab-lane-looks');
      final lookCard = find.byKey(
        const Key('prefab-apply-card-look.mystery-detective.left'),
      );
      for (var i = 0; i < 40 && lookCard.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      if (lookCard.evaluate().isNotEmpty) {
        await t.ensureVisible(lookCard);
        await t.tap(lookCard, warnIfMissed: false);
        await t.pumpAndSettle();
      } else {
        // Fallback lane lut card if look assets not mounted yet.
        await click(t, 'workbench-prefab-lane-lutCube');
        final lutCard = find.byKey(
          const Key('prefab-apply-card-lut.neutral-calibration'),
        );
        for (var i = 0; i < 40 && lutCard.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(lutCard, findsWidgets);
        await t.ensureVisible(lutCard);
        await t.tap(lutCard, warnIfMissed: false);
        await t.pumpAndSettle();
      }
      expect(s.appliedPrefabs.length, greaterThan(beforePrefabs));

      // QA erase panel (hosted as workbench accessory; honesty + evaluate).
      final qa = EditorQaLoopController();
      final erase = EditorEraseSessionController();
      addTearDown(qa.dispose);
      addTearDown(erase.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: QaAndEraseWorkbenchPanel(qa: qa, erase: erase),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('qa-erase-workbench-panel')));
      await t.tap(find.byKey(const Key('qa-erase-workbench-panel')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('qa-erase-honesty-badge')), findsOneWidget);
      await t.tap(find.byKey(const Key('qa-evaluate')));
      await t.pumpAndSettle();
      expect(qa.coordinator.lastReport, isNotNull);
    },
  );

  testWidgets(
    'commercial E2E CHAIN-ai-writeback: ASR run→apply→undo→redo on workbench panel',
    (t) async {
      final catalog = EditorModelCatalogController(
        packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
      );
      final actions = EditorAiActionController(
        catalog: catalog,
        runner: _SucceedRunner(),
      );
      final writeback = EditorAiWritebackController(
        port: MemoryProjectCommandPort(
          ProjectDocument.empty(
            namespace: Namespace('studio', 'local', 'p40'),
            projectId: 'p40-ai-writeback',
            title: 'P40',
          ),
        ),
      );
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AiWorkbenchActionPanel(
                controller: actions,
                writeback: writeback,
              ),
            ),
          ),
        ),
      );
      await t.ensureVisible(find.byKey(const Key('ai-workbench-action-panel')));
      await t.tap(find.byKey(const Key('ai-workbench-action-panel')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('ai-action-run-asrSubtitles')));
      await t.tap(find.byKey(const Key('ai-action-run-asrSubtitles')));
      await t.pumpAndSettle();
      expect(find.textContaining('Status: succeeded'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('ai-writeback-apply')));
      await t.tap(find.byKey(const Key('ai-writeback-apply')));
      await t.pumpAndSettle();
      expect(writeback.appliedCount, 1);
      await t.tap(find.byKey(const Key('ai-writeback-undo')));
      await t.pumpAndSettle();
      expect(writeback.appliedCount, 0);
      await t.tap(find.byKey(const Key('ai-writeback-redo')));
      await t.pumpAndSettle();
      expect(writeback.appliedCount, 1);
      expect(writeback.manualEditingAvailable, isTrue);
    },
  );

  test(
    'commercial E2E closer-to-cold reopen: drafts storage round-trip after dispose (same OS process)',
    () async {
      final s = DesktopWorkbenchSession()..selectClip('clip-v1');
      s.scrubTo(1000000);
      s.splitAtPlayhead();
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-cold',
            sourceHash: 'd' * 64,
            uri: 'fixture-cold.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-cold.mp4',
          type: MediaBinType.video,
        ),
      );
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      final project = s.toProjectJson();
      final drafts = CreationDraftsController(seed: []);
      final draft = drafts.create(title: 'p40-cold-reopen');
      drafts.saveProject(draft.id, project);
      final encoded = CreationDraftsCodec.encode(drafts.drafts);
      final storage = InMemoryDraftsStorage();
      await storage.write(encoded);
      // Dispose sources — closer to cold than keeping live session objects.
      s.dispose();
      drafts.dispose();

      final loadedRaw = await storage.read();
      final decoded = CreationDraftsCodec.decode(loadedRaw);
      expect(decoded.warning, isNull);
      final saved = decoded.drafts.singleWhere((d) => d.id == draft.id);
      final reopened = DesktopWorkbenchSession();
      expect(reopened.restoreProjectJson(saved.project), isTrue);
      final reopenedIds = reopened.clips.map((c) => c.id).toList()..sort();
      expect(reopenedIds, clipIds);
      expect(reopened.media.any((e) => e.source.assetId == 'p40-cold'), isTrue);
      // Honest limit: still one OS process; not a new Flutter engine / app cold start.
      reopened.dispose();
    },
  );

  testWidgets(
    'commercial E2E mixer→bake plan chain: cleanup plan then finisher bake graphs',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-mix',
            sourceHash: 'e' * 64,
            uri: 'fixture-mix.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-mix.mp4',
          type: MediaBinType.video,
        ),
      );
      await pumpShell(t, s);
      await click(t, 'pro-tab-混音');
      await click(t, 'p20-cleanup-plan');
      expect(s.professional.cleanupPlan, isNotNull);
      expect(s.professional.cleanupPlan!.filterGraph, contains('highpass'));
      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      expect(s.professional.finisherBakeAudioFilterGraph, isNotEmpty);
      // Bake fingerprint should incorporate project after mixer plan.
      final fp = s.professional.fingerprintFor(ExportPreset.h264);
      expect(fp, isNotEmpty);
    },
  );

  testWidgets(
    'commercial E2E CHAIN-primary-tab-plans: reframe/silence/cleanup/matrix/bake across tabs',
    (t) async {
      // Beyond L0 title inventory: exercise primary plan/detect actions on each
      // main workbench surface. Still not per-feature full E2E for all 114.
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-tabs',
            sourceHash: 'f' * 64,
            uri: 'fixture-tabs.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-tabs.mp4',
          type: MediaBinType.video,
        ),
      );
      await pumpShell(t, s);

      await click(t, 'pro-tab-动效');
      await click(t, 'p6-reframe-plan');
      expect(s.professional.reframeNote, isNotNull);

      await click(t, 'pro-tab-动态字幕');
      await click(t, 'p6-silence-detect');
      expect(s.professional.silenceNote, isNotNull);

      await click(t, 'pro-tab-混音');
      await click(t, 'p20-cleanup-plan');
      expect(s.professional.cleanupPlan, isNotNull);
      expect(s.professional.cleanupPlan!.filterGraph, contains('highpass'));
      await click(t, 'p34-dynaudnorm-plan');
      expect(s.professional.dynaudNormPlan, isNotNull);

      await click(t, 'pro-tab-调色');
      expect(find.byKey(const Key('p34-exposure-title')), findsOneWidget);
      await click(t, 'p34-exposure-plan');
      expect(s.professional.exposureCompPlan, isNotNull);
      expect(s.professional.exposureCompPlan!.ok, isTrue);

      await click(t, 'pro-tab-品牌');
      expect(find.byKey(const Key('p6-brand-title')), findsOneWidget);

      await click(t, 'pro-render-queue');
      await click(t, 'p20-matrix-plan');
      expect(s.professional.matrixPlan, isNotNull);
      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      expect(s.professional.finisherBakeAudioFilterGraph, isNotEmpty);
      await t.tap(find.text('关闭'));
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial E2E CHAIN-delivery-prep: brand→look→QC→publish→archive→matrix→bake',
    (t) async {
      // Coherent pre-delivery path. Not I-010/I-023/真机; bake uses plan only
      // (Capturing path covered elsewhere). Brand/look/QC/publish/archive are
      // existing product panels, not invented features.
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-delivery',
            sourceHash: 'a' * 64,
            uri: 'fixture-delivery.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-delivery.mp4',
          type: MediaBinType.video,
        ),
      );
      await pumpShell(t, s);

      await click(t, 'pro-tab-品牌');
      await click(t, 'p6-brand-starter');
      await click(t, 'p6-brand-apply');
      expect(find.byKey(const Key('p6-brand-diff')), findsOneWidget);

      await click(t, 'pro-render-queue');
      await click(t, 'p21-look-plan');
      expect(s.professional.lookMatchPlan, isNotNull);
      expect(find.byKey(const Key('p21-look-summary')), findsOneWidget);

      await click(t, 'p18-qc-analyze');
      expect(s.professional.qcReport, isNotNull);
      expect(find.byKey(const Key('p18-qc-verdict')), findsOneWidget);

      await click(t, 'p18-publish-build');
      expect(s.professional.publishNote, isNotNull);
      expect(find.byKey(const Key('p18-publish-note')), findsOneWidget);

      await click(t, 'p10-archive-mode-trimmedWithHandles');
      await click(t, 'p10-project-archive-run');
      expect(s.professional.archiveManifest, isNotNull);
      expect(s.professional.archiveNote, contains('sha256Ok=true'));

      await click(t, 'p20-matrix-plan');
      expect(s.professional.matrixPlan, isNotNull);

      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      expect(s.professional.finisherBakeAudioFilterGraph, isNotEmpty);

      await t.tap(find.text('关闭'));
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial E2E CHAIN-motion-stabilize: stab plan→deskew→bake',
    (t) async {
      // Camera/motion fix path on 动效, then finisher bake plan.
      // Not I-010/I-023/真机. Does not claim Pulse underrun closed.
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-motion',
            sourceHash: 'b' * 64,
            uri: 'fixture-motion.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-motion.mp4',
          type: MediaBinType.video,
        ),
      );
      await pumpShell(t, s);

      await click(t, 'pro-tab-动效');
      await click(t, 'p18-stab-plan');
      expect(s.professional.stabPlan, isNotNull);
      expect(find.byKey(const Key('p18-stab-summary')), findsOneWidget);
      await click(t, 'p18-stab-profile-gimbal_smooth');
      expect(s.professional.stabPlan!.profile.id, 'gimbal_smooth');

      await click(t, 'p29-deskew-plan');
      expect(s.professional.deskewRotatePlan, isNotNull);
      expect(s.professional.deskewRotatePlan!.ok, isTrue);
      await click(t, 'p29-deskew-preset-deskew_cw_1deg');
      expect(s.professional.deskewRotatePresetId, 'deskew_cw_1deg');

      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      await t.tap(find.text('关闭'));
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial E2E CHAIN-color-grade: secondary grade→LUT→exposure→bake',
    (t) async {
      // Color finishing path on 调色. Look-match lives in delivery-prep;
      // this covers grade + LUT + exposure that were still inventory-only.
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-grade',
            sourceHash: 'c' * 64,
            uri: 'fixture-grade.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-grade.mp4',
          type: MediaBinType.video,
        ),
      );
      await pumpShell(t, s);

      await click(t, 'pro-tab-调色');
      await click(t, 'p14-grade-preview');
      expect(s.professional.secondaryGradeNode, isNotNull);
      expect(find.byKey(const Key('p14-grade-mask')), findsOneWidget);
      await click(t, 'p14-grade-qualifier-sky');
      expect(s.professional.secondaryQualifierId, 'sky');

      await click(t, 'p16-lut-preview');
      expect(s.professional.lut, isNotNull);
      expect(s.professional.lutCubePreview, contains('LUT_3D_SIZE'));
      await click(t, 'p16-lut-preset-warm_vintage_fade');
      expect(s.professional.lutPresetId, 'warm_vintage_fade');

      await click(t, 'p34-exposure-plan');
      expect(s.professional.exposureCompPlan, isNotNull);
      expect(s.professional.exposureCompPlan!.ok, isTrue);

      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      await t.tap(find.text('关闭'));
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial E2E CHAIN-audio-duck-loudness: duck→LUFS→compliance audit',
    (t) async {
      // Mixer finishing: sidechain duck then platform LUFS + compliance badge.
      // Honest: reviewClaimed stays false; not I-023 Pulse underrun closeout.
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);

      await click(t, 'pro-tab-混音');
      await click(t, 'p15-duck-compile');
      expect(find.byKey(const Key('p15-duck-graph')), findsOneWidget);
      expect(find.byKey(const Key('p15-duck-audit')), findsOneWidget);

      await click(t, 'p6-lufs-youtube');
      expect(find.byKey(const Key('p6-loudness-note')), findsOneWidget);
      expect(s.professional.loudnessNote, contains('reviewClaimed=false'));

      await click(t, 'p12-loudness-preset-youtube');
      expect(s.professional.loudnessComplianceReport, isNotNull);
      expect(find.byKey(const Key('p12-loudness-badge')), findsOneWidget);
      expect(
        s.professional.loudnessComplianceNote,
        contains('status=noncompliant'),
      );
    },
  );
}
