import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// Phase 40 commercial **UI depth-3** (ADR 0577 / t415u).
/// Promote remaining plan-tap titles via ≥2 UI actions + visible results.
/// Not cold OS; not I-010/I-023/真机. No Windows Process.run(flutter).
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;

  @override
  String get capabilityNote => 'CapturingRenderExecutor (ui-depth3)';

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
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> typeInto(WidgetTester t, String key, String value) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  await t.enterText(f, value);
  await t.pumpAndSettle();
}

void seedMedia(DesktopWorkbenchSession s, {String id = 'p40-ui-depth3'}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: '6' * 64,
        uri: 'fixture-ui-depth3.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-depth3.mp4',
      type: MediaBinType.video,
    ),
  );
}

Future<void> bakeEnqueueRun(WidgetTester t, CapturingRenderExecutor cap) async {
  await click(t, 'pro-render-queue');
  await click(t, 'p36-bake-plan');
  await click(t, 'pro-queue-enqueue-h264');
  await click(t, 'pro-queue-run');
  expect(cap.lastRequest, isNotNull);
  await t.tap(find.text('关闭'), warnIfMissed: false);
  await t.pumpAndSettle();
}

Future<void> presetPlanAssert(
  WidgetTester t, {
  required String titleKey,
  String? presetKey,
  required String actionKey,
  required List<String> resultKeys,
}) async {
  expect(find.byKey(Key(titleKey)), findsOneWidget, reason: titleKey);
  if (presetKey != null) await click(t, presetKey);
  await click(t, actionKey);
  final hit = resultKeys.any((k) => find.byKey(Key(k)).evaluate().isNotEmpty);
  expect(hit, isTrue, reason: 'after $actionKey need one of $resultKeys');
}

void main() {
  testWidgets(
    'commercial UI depth3: motion tools multi-step (mask/kf/cam/thumb/graphic/hl/broll/keystone/ivtc/shear/matting)',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d3-motion');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d3-motion',
      );

      await click(t, 'pro-tab-动效');
      await click(t, 'p8-matting-mode-gaussianBlur');
      await presetPlanAssert(
        t,
        titleKey: 'p8-matting-title',
        actionKey: 'p8-matting-run',
        resultKeys: ['p8-matting-note'],
      );
      await click(t, 'p13-mask-kind-ellipse');
      await presetPlanAssert(
        t,
        titleKey: 'p13-mask-title',
        actionKey: 'p13-mask-preview',
        resultKeys: ['p13-mask-note'],
      );
      await click(t, 'p13-kf-easing-linear');
      await presetPlanAssert(
        t,
        titleKey: 'p13-kf-title',
        actionKey: 'p13-kf-evaluate',
        resultKeys: ['p13-kf-note'],
      );
      await click(t, 'p15-cam-transition-glitch_rgb_split');
      await presetPlanAssert(
        t,
        titleKey: 'p15-cam-title',
        actionKey: 'p15-cam-evaluate',
        resultKeys: ['p15-cam-note'],
      );
      await click(t, 'p16-thumb-preset-shorts_tiktok_9x16');
      await presetPlanAssert(
        t,
        titleKey: 'p16-thumb-title',
        actionKey: 'p16-thumb-compose',
        resultKeys: ['p16-thumb-note'],
      );
      await click(t, 'p17-graphic-preset-countdown_timer');
      await presetPlanAssert(
        t,
        titleKey: 'p17-graphic-title',
        actionKey: 'p17-graphic-eval',
        resultKeys: ['p17-graphic-note', 'p17-graphic-summary'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p19-hl-title',
        presetKey: 'p19-hl-preset-youtube_shorts_60s',
        actionKey: 'p19-hl-plan',
        resultKeys: ['p19-hl-note', 'p19-hl-summary'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p21-broll-title',
        presetKey: 'p21-broll-preset-talking_head_sparse',
        actionKey: 'p21-broll-plan',
        resultKeys: ['p21-broll-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p31-keystone-title',
        presetKey: 'p31-keystone-preset-keystone_mild',
        actionKey: 'p31-keystone-plan',
        resultKeys: ['p31-keystone-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p32-ivtc-title',
        presetKey: 'p32-ivtc-preset-ivtc_23_tff',
        actionKey: 'p32-ivtc-plan',
        resultKeys: ['p32-ivtc-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p33-shear-title',
        presetKey: 'p33-shear-preset-shear_horizontal',
        actionKey: 'p33-shear-plan',
        resultKeys: ['p33-shear-note'],
      );

      await bakeEnqueueRun(t, cap);
    },
  );

  testWidgets(
    'commercial UI depth3: mixer remaining preset/mode→plan then bake',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d3-mix');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d3-mix',
      );

      await click(t, 'pro-tab-混音');
      await click(t, 'p8-voice-preset-strong_denoise');
      await presetPlanAssert(
        t,
        titleKey: 'p8-voice-title',
        actionKey: 'p8-voice-run',
        resultKeys: ['p8-voice-note'],
      );
      await click(t, 'p10-beat-sync-mode-measure');
      await presetPlanAssert(
        t,
        titleKey: 'p10-beat-sync-title',
        actionKey: 'p10-beat-sync-run',
        resultKeys: ['p10-beat-sync-note'],
      );
      await click(t, 'p13-fx-preset-cinematic-dialogue');
      await presetPlanAssert(
        t,
        titleKey: 'p13-fx-title',
        actionKey: 'p13-fx-compile',
        resultKeys: ['p13-fx-graph', 'p13-fx-note'],
      );
      await click(t, 'p16-beat-meter-3-4');
      await click(t, 'p16-beat-detect');
      expect(
        find.byKey(const Key('p16-beat-summary')).evaluate().isNotEmpty ||
            find.byKey(const Key('p16-beat-note')).evaluate().isNotEmpty,
        isTrue,
      );
      await click(t, 'p16-beat-snap');
      expect(
        find.byKey(const Key('p16-beat-snap-result')).evaluate().isNotEmpty ||
            find.byKey(const Key('p16-beat-note')).evaluate().isNotEmpty,
        isTrue,
      );
      await click(t, 'p17-stem-template-podcast_dialogue_first');
      await presetPlanAssert(
        t,
        titleKey: 'p17-stem-title',
        actionKey: 'p17-stem-plan',
        resultKeys: ['p17-stem-note'],
      );
      if (find.byKey(const Key('p17-stem-mute-on')).evaluate().isNotEmpty) {
        await click(t, 'p17-stem-mute-on');
      }
      await click(t, 'p19-sync-strategy-audio_waveform_xcorr');
      await presetPlanAssert(
        t,
        titleKey: 'p19-sync-title',
        actionKey: 'p19-sync-plan',
        resultKeys: ['p19-sync-note', 'p19-sync-offsets'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p23-dub-title',
        presetKey: 'p23-dub-preset-interview_vo',
        actionKey: 'p23-dub-plan',
        resultKeys: ['p23-dub-filter', 'p23-dub-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p27-afade-title',
        presetKey: 'p27-afade-preset-soft_hsin_inout',
        actionKey: 'p27-afade-plan',
        resultKeys: ['p27-afade-filter', 'p27-afade-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p28-avd-title',
        presetKey: 'p28-avd-preset-audio_lag_40ms',
        actionKey: 'p28-avd-plan',
        resultKeys: ['p28-avd-filter', 'p28-avd-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p32-emphasis-title',
        presetKey: 'p32-emphasis-preset-deemph_50fm',
        actionKey: 'p32-emphasis-plan',
        resultKeys: ['p32-emphasis-filter', 'p32-emphasis-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p33-extrastereo-title',
        presetKey: 'p33-extrastereo-preset-stereo_widen_mild',
        actionKey: 'p33-extrastereo-plan',
        resultKeys: ['p33-extrastereo-filter', 'p33-extrastereo-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p34-dynaudnorm-title',
        presetKey: 'p34-dynaudnorm-preset-dynaudnorm_mild',
        actionKey: 'p34-dynaudnorm-plan',
        resultKeys: ['p34-dynaudnorm-filter', 'p34-dynaudnorm-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p35-apad-title',
        presetKey: 'p35-apad-preset-apad_1s',
        actionKey: 'p35-apad-plan',
        resultKeys: ['p35-apad-filter', 'p35-apad-note'],
      );

      await bakeEnqueueRun(t, cap);
    },
  );

  testWidgets(
    'commercial UI depth3: delivery queue remaining + archive/compound/review',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d3-deliv');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d3-deliv',
      );

      await click(t, 'pro-tab-品牌');
      await click(t, 'p12-compound-pack');
      expect(find.byKey(const Key('p12-compound-note')), findsOneWidget);
      if (find.byKey(const Key('p12-compound-stepin')).evaluate().isNotEmpty) {
        await click(t, 'p12-compound-stepin');
      }
      await click(t, 'p14-review-seed');
      expect(
        find.byKey(const Key('p14-review-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p14-review-badge')).evaluate().isNotEmpty,
        isTrue,
      );
      if (find.byKey(const Key('p14-review-export-markdown')).evaluate().isNotEmpty) {
        await click(t, 'p14-review-export-markdown');
      }

      await click(t, 'pro-render-queue');
      await click(t, 'p12-roundtrip-format-edl');
      await presetPlanAssert(
        t,
        titleKey: 'p12-roundtrip-title',
        actionKey: 'p12-roundtrip-audit',
        resultKeys: ['p12-roundtrip-note'],
      );
      await click(t, 'p18-publish-platform-tiktok_short');
      await presetPlanAssert(
        t,
        titleKey: 'p18-publish-title',
        actionKey: 'p18-publish-build',
        resultKeys: [
          'p18-publish-note',
          'p18-publish-chapters',
          'p18-publish-credits',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p20-matrix-title',
        presetKey: 'p20-matrix-preset-client_review_plus_clean',
        actionKey: 'p20-matrix-plan',
        resultKeys: ['p20-matrix-summary', 'p20-matrix-note'],
      );
      await click(t, 'p21-look-strength-50');
      await presetPlanAssert(
        t,
        titleKey: 'p21-look-title',
        actionKey: 'p21-look-plan',
        resultKeys: ['p21-look-summary', 'p21-look-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p22-chroma-title',
        presetKey: 'p22-chroma-preset-studio_green',
        actionKey: 'p22-chroma-plan',
        resultKeys: ['p22-chroma-note', 'p22-chroma-preview', 'p22-chroma-export'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p23-chapter-title',
        presetKey: 'p23-chapter-preset-youtube_generic',
        actionKey: 'p23-chapter-plan',
        resultKeys: [
          'p23-chapter-note',
          'p23-chapter-markers',
          'p23-chapter-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p31-delogo-title',
        presetKey: 'p31-delogo-preset-delogo_exact',
        actionKey: 'p31-delogo-plan',
        resultKeys: [
          'p31-delogo-filter',
          'p31-delogo-note',
          'p31-delogo-missing',
        ],
      );
      await click(t, 'p10-archive-mode-trimmedWithHandles');
      await presetPlanAssert(
        t,
        titleKey: 'p10-project-archive-title',
        actionKey: 'p10-project-archive-run',
        resultKeys: ['p10-project-archive-note'],
      );

      await click(t, 'p36-bake-plan');
      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');
      expect(cap.lastRequest, isNotNull);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial UI depth3: color cst/look/batch + caption burnin/ai + relink',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d3-color-cap');
      await pumpShell(t, s);

      await click(t, 'pro-tab-调色');
      await click(t, 'p11-color-cst-rec709');
      expect(find.byKey(const Key('p11-color-cst-note')), findsOneWidget);
      await click(t, 'p11-color-cst-rec2020Hlg');
      expect(find.byKey(const Key('p11-color-cst-note')), findsOneWidget);
      await click(t, 'p15-look-preset-monochrome_noir_400');
      await presetPlanAssert(
        t,
        titleKey: 'p15-look-title',
        actionKey: 'p15-look-preview',
        resultKeys: ['p15-look-note', 'p15-look-sample'],
      );
      await click(t, 'p17-batch-hero-hero_warm');
      await presetPlanAssert(
        t,
        titleKey: 'p17-batch-title',
        actionKey: 'p17-batch-plan',
        resultKeys: ['p17-batch-summary', 'p17-batch-note'],
      );
      if (find.byKey(const Key('p17-batch-apply')).evaluate().isNotEmpty) {
        await click(t, 'p17-batch-apply');
      }

      await click(t, 'pro-tab-动态字幕');
      await presetPlanAssert(
        t,
        titleKey: 'p22-caption-title',
        presetKey: 'p22-caption-preset-youtube_open_caption',
        actionKey: 'p22-caption-plan',
        resultKeys: ['p22-caption-note'],
      );
      if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
        await typeInto(t, 'ai-action-input', 'depth3-caption-ai');
      }
      await presetPlanAssert(
        t,
        titleKey: 'p8-caption-ai-title',
        actionKey: 'p8-caption-ai-run',
        resultKeys: ['p8-caption-ai-note'],
      );
      // translate: second action after AI run on same tab
      await presetPlanAssert(
        t,
        titleKey: 'p9-caption-translate-title',
        actionKey: 'p9-caption-translate-run',
        resultKeys: ['p9-caption-translate-note'],
      );

      await click(t, 'p17-relink-filter-interview');
      await presetPlanAssert(
        t,
        titleKey: 'p17-relink-title',
        actionKey: 'p17-relink-plan',
        resultKeys: ['p17-relink-summary', 'p17-relink-note'],
      );
    },
  );

  testWidgets(
    'commercial UI depth3: filtergraph compile + health/review secondary asserts',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d3-shell');
      await pumpShell(t, s);

      await click(t, 'pro-render-queue');
      // compile then assert compiled/note (executor chip is secondary surface).
      await click(t, 'p6-filtergraph-compile');
      expect(
        find.byKey(const Key('p6-filtergraph-compiled')).evaluate().isNotEmpty ||
            find.byKey(const Key('p6-filtergraph-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p6-filtergraph-complex')).evaluate().isNotEmpty,
        isTrue,
      );
      if (find.byKey(const Key('p6-filtergraph-executor')).evaluate().isNotEmpty) {
        await t.ensureVisible(find.byKey(const Key('p6-filtergraph-executor')));
      }
      await click(t, 'p9-ai-pipeline-compile');
      expect(find.byKey(const Key('p9-ai-pipeline-note')), findsOneWidget);
      await click(t, 'p10-delivery-matrix-run');
      expect(find.byKey(const Key('p10-delivery-matrix-note')), findsOneWidget);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();

      // health/review: plan then secondary visible widgets (issues/fixes/markdown).
      await click(t, 'p20-health-plan');
      expect(find.byKey(const Key('p20-health-score')), findsOneWidget);
      expect(
        find.byKey(const Key('p20-health-issues')).evaluate().isNotEmpty ||
            find.byKey(const Key('p20-health-fixes')).evaluate().isNotEmpty ||
            find.byKey(const Key('p20-health-note')).evaluate().isNotEmpty,
        isTrue,
      );
      await click(t, 'p21-review-plan');
      expect(find.byKey(const Key('p21-review-stats')), findsOneWidget);
      if (find.byKey(const Key('p21-review-markdown')).evaluate().isNotEmpty) {
        await t.ensureVisible(find.byKey(const Key('p21-review-markdown')));
      }
    },
  );
}
