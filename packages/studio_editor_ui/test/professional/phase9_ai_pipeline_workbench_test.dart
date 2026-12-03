import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;

final class _FakeSceneCutDetector implements nle.LocalSceneCutDetector {
  @override
  String get engineId => 'studio.local_scene.fake.v1';
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => false;
  @override
  String get availabilityNote => 'fake scene cut';

  @override
  Future<nle.SceneCutDetectResult> detect(
    nle.SceneCutDetectRequest request,
  ) async =>
      nle.SceneCutDetectResult(
        available: true,
        status: nle.SceneCutDetectStatus.available,
        engineId: engineId,
        fps: 25,
        durationMs: 6000,
        sceneCount: 3,
        performsModelInference: false,
        cutTimestampsMs: const [2000, 4000],
        cuts: [
          nle.SceneCutPoint(timestampMs: 2000, confidence: 0.95, reason: 'fake'),
          nle.SceneCutPoint(timestampMs: 4000, confidence: 0.95, reason: 'fake'),
        ],
        mediaRef: request.mediaRef,
        message: 'ok',
      );
}

final class _FakeCaptionTranslator implements doc.LocalCaptionTranslator {
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get engine => 'argostranslate';
  @override
  String get capabilityNote => 'fake translate';

  @override
  Future<doc.CaptionTranslationResult> translate(
    doc.CaptionTranslationRequest request,
  ) async =>
      doc.CaptionTranslationResult(
        ok: true,
        performsModelInference: true,
        engine: engine,
        modelId: 'translate-en_zh-1.9',
        sourceLang: request.sourceLang,
        targetLang: request.targetLang,
        elapsedMs: 12,
        segments: [
          for (final s in request.segments)
            doc.CaptionTranslationSegment(
              id: s.id,
              startMs: s.startMs,
              endMs: s.endMs,
              sourceText: s.sourceText,
              translatedText: s.protected ? '' : '译文-${s.id}',
              protected: s.protected,
            ),
        ],
      );
}

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  nle.LocalSceneCutDetector? scene,
  doc.LocalCaptionTranslator? translate,
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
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
      session: s,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const UnavailableRenderExecutor(),
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const motion.UnavailableLocalVisionTracker(),
      portraitMatter: const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
      sceneCutDetector: scene ?? const nle.UnavailableLocalSceneCutDetector(),
      captionTranslator:
          translate ?? const doc.UnavailableLocalCaptionTranslator(),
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

void main() {
  testWidgets('9.05 unavailable scene/translate show honest notes', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s, kind: StudioPlatformUxKind.webDesktop);
    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p9-scene-cut-run')), findsOneWidget);
    await click(t, 'p9-scene-cut-run');
    expect(s.professional.sceneCutNote, isNotNull);

    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p9-caption-translate-run')), findsOneWidget);
    await click(t, 'p9-caption-translate-run');
    expect(s.professional.captionTranslateNote, isNotNull);
  });

  testWidgets('9.05 fake scene + translate + AI compile + handoff', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(
      t,
      s,
      scene: _FakeSceneCutDetector(),
      translate: _FakeCaptionTranslator(),
    );

    await click(t, 'pro-tab-动效');
    await click(t, 'p9-scene-cut-run');
    expect(s.professional.sceneCutResult?.available, isTrue);
    expect(s.professional.sceneCutSplitPlan?.segments.length, 3);

    await click(t, 'pro-tab-动态字幕');
    await click(t, 'p9-caption-translate-run');
    expect(s.professional.captionTranslateResult?.ok, isTrue);
    expect(s.professional.captionTranslateNote, contains('protectedSkipped='));
    expect(s.professional.captionTranslateNote, contains('performsModelInference=true'));

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p9-ai-pipeline-compile')), findsOneWidget);
    await click(t, 'p9-ai-pipeline-compile');
    expect(s.professional.aiPipelineCompileNote, contains('filter_complex='));
    // Close render-queue dialog before opening settings.
    await t.tap(find.text('关闭'));
    await t.pumpAndSettle();

    await click(t, 'workbench-settings');
    final handoffRefresh = find.byKey(const Key('p9-handoff-refresh'));
    await t.ensureVisible(handoffRefresh);
    await t.pumpAndSettle();
    expect(handoffRefresh, findsOneWidget);
    await click(t, 'p9-handoff-refresh');
    expect(find.byKey(const Key('p9-handoff-status')), findsOneWidget);
    expect(find.textContaining('NO_ELIGIBLE_PEER'), findsWidgets);
    await click(t, 'p9-handoff-simulate-peer');
    expect(find.textContaining('peer.linux.demo'), findsWidgets);
  });
}
