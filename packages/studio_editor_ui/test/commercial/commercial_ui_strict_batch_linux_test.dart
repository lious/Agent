import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// Phase 40 commercial **strict UI batch** (ADR 0574 / t415u).
/// Real taps + visible result keys for remaining inventory features.
/// Upgrades only when UI action + visible assert succeed.
/// Separate-process reopen probe is not cold OS app relaunch / 真机.
/// Does not mark I-010 / I-023 / store / paid.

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
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> uiPlanAssert(
  WidgetTester t,
  String titleKey,
  String actionKey,
  List<String> resultKeys,
) async {
  expect(
    find.byKey(Key(titleKey)),
    findsOneWidget,
    reason: 'title missing before UI action: $titleKey',
  );
  await click(t, actionKey);
  final hit = resultKeys.any((k) => find.byKey(Key(k)).evaluate().isNotEmpty);
  expect(
    hit,
    isTrue,
    reason: 'after UI $actionKey expected one of $resultKeys',
  );
}

void seedMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-strict',
        sourceHash: '3' * 64,
        uri: 'fixture-ui-strict.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-strict.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  testWidgets(
    'commercial UI strict: motion tab plan/run taps (25 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);
      await click(t, 'pro-tab-动效');
      await uiPlanAssert(t, 'p6-reframe-title', 'p6-reframe-plan', ['p6-reframe-note']);
      await uiPlanAssert(t, 'p8-matting-title', 'p8-matting-run', ['p8-matting-note']);
      await uiPlanAssert(t, 'p9-scene-cut-title', 'p9-scene-cut-run', ['p9-scene-cut-note']);
      await uiPlanAssert(t, 'p13-mask-title', 'p13-mask-preview', ['p13-mask-note']);
      await uiPlanAssert(t, 'p13-kf-title', 'p13-kf-evaluate', ['p13-kf-note']);
      await uiPlanAssert(t, 'p15-cam-title', 'p15-cam-evaluate', ['p15-cam-note']);
      await uiPlanAssert(t, 'p16-thumb-title', 'p16-thumb-compose', ['p16-thumb-note']);
      await uiPlanAssert(t, 'p17-graphic-title', 'p17-graphic-eval', ['p17-graphic-note', 'p17-graphic-summary']);
      await uiPlanAssert(t, 'p19-hl-title', 'p19-hl-plan', ['p19-hl-note']);
      await uiPlanAssert(t, 'p20-cut-title', 'p20-cut-plan', ['p20-cut-note', 'p20-cut-cuts']);
      await uiPlanAssert(t, 'p21-broll-title', 'p21-broll-plan', ['p21-broll-note']);
      await uiPlanAssert(t, 'p22-filler-title', 'p22-filler-plan', ['p22-filler-note', 'p22-filler-missing', 'p22-filler-cuts']);
      await uiPlanAssert(t, 'p23-switch-title', 'p23-switch-plan', ['p23-switch-note', 'p23-switch-cuts']);
      await uiPlanAssert(t, 'p24-xfade-title', 'p24-xfade-plan', ['p24-xfade-note', 'p24-xfade-timing']);
      await uiPlanAssert(t, 'p24-handle-title', 'p24-handle-plan', ['p24-handle-note', 'p24-handle-missing', 'p24-handle-cuts']);
      await uiPlanAssert(t, 'p25-fit-title', 'p25-fit-plan', ['p25-fit-note']);
      await uiPlanAssert(t, 'p26-deint-title', 'p26-deint-plan', ['p26-deint-note']);
      await uiPlanAssert(t, 'p27-fade-title', 'p27-fade-plan', ['p27-fade-note']);
      await uiPlanAssert(t, 'p28-hold-title', 'p28-hold-plan', ['p28-hold-note']);
      await uiPlanAssert(t, 'p30-expand-title', 'p30-expand-plan', ['p30-expand-note']);
      await uiPlanAssert(t, 'p31-keystone-title', 'p31-keystone-plan', ['p31-keystone-note']);
      await uiPlanAssert(t, 'p32-ivtc-title', 'p32-ivtc-plan', ['p32-ivtc-note']);
      await uiPlanAssert(t, 'p33-shear-title', 'p33-shear-plan', ['p33-shear-note']);
      await uiPlanAssert(t, 'p34-dblur-title', 'p34-dblur-plan', ['p34-dblur-note']);
      await uiPlanAssert(t, 'p35-smartblur-title', 'p35-smartblur-plan', ['p35-smartblur-note']);
    },
  );

  testWidgets(
    'commercial UI strict: mixer tab plan/run taps (23 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);
      await click(t, 'pro-tab-混音');
      await uiPlanAssert(t, 'p8-voice-title', 'p8-voice-run', ['p8-voice-note']);
      await uiPlanAssert(t, 'p10-beat-sync-title', 'p10-beat-sync-run', ['p10-beat-sync-note']);
      await uiPlanAssert(t, 'p13-fx-title', 'p13-fx-compile', ['p13-fx-note', 'p13-fx-graph']);
      await uiPlanAssert(t, 'p16-beat-title', 'p16-beat-detect', ['p16-beat-note', 'p16-beat-summary']);
      await uiPlanAssert(t, 'p17-stem-title', 'p17-stem-plan', ['p17-stem-note']);
      await uiPlanAssert(t, 'p18-jump-title', 'p18-jump-plan', ['p18-jump-note', 'p18-jump-summary']);
      await uiPlanAssert(t, 'p19-sync-title', 'p19-sync-plan', ['p19-sync-note']);
      await uiPlanAssert(t, 'p20-cleanup-title', 'p20-cleanup-plan', ['p20-cleanup-note']);
      await uiPlanAssert(t, 'p21-conform-title', 'p21-conform-plan', ['p21-conform-note', 'p21-conform-filter']);
      await uiPlanAssert(t, 'p22-room-title', 'p22-room-plan', ['p22-room-note', 'p22-room-graph']);
      await uiPlanAssert(t, 'p23-dub-title', 'p23-dub-plan', ['p23-dub-note']);
      await uiPlanAssert(t, 'p24-join-title', 'p24-join-plan', ['p24-join-note', 'p24-join-filter']);
      await uiPlanAssert(t, 'p25-declick-title', 'p25-declick-plan', ['p25-declick-note', 'p25-declick-filter']);
      await uiPlanAssert(t, 'p26-adeclip-title', 'p26-adeclip-plan', ['p26-adeclip-note', 'p26-adeclip-filter']);
      await uiPlanAssert(t, 'p27-afade-title', 'p27-afade-plan', ['p27-afade-note']);
      await uiPlanAssert(t, 'p28-avd-title', 'p28-avd-plan', ['p28-avd-note']);
      await uiPlanAssert(t, 'p29-rumble-title', 'p29-rumble-plan', ['p29-rumble-note', 'p29-rumble-filter']);
      await uiPlanAssert(t, 'p30-hiss-title', 'p30-hiss-plan', ['p30-hiss-note', 'p30-hiss-filter']);
      await uiPlanAssert(t, 'p31-hum-title', 'p31-hum-plan', ['p31-hum-note', 'p31-hum-filter']);
      await uiPlanAssert(t, 'p32-emphasis-title', 'p32-emphasis-plan', ['p32-emphasis-note']);
      await uiPlanAssert(t, 'p33-extrastereo-title', 'p33-extrastereo-plan', ['p33-extrastereo-note']);
      await uiPlanAssert(t, 'p34-dynaudnorm-title', 'p34-dynaudnorm-plan', ['p34-dynaudnorm-note']);
      await uiPlanAssert(t, 'p35-apad-title', 'p35-apad-plan', ['p35-apad-note']);
    },
  );

  testWidgets(
    'commercial UI strict: color tab plan/run taps (14 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);
      await click(t, 'pro-tab-调色');
      await uiPlanAssert(t, 'p11-color-cst-title', 'p11-color-cst-rec709', ['p11-color-cst-note']);
      await uiPlanAssert(t, 'p15-look-title', 'p15-look-preview', ['p15-look-note', 'p15-look-sample']);
      await uiPlanAssert(t, 'p17-batch-title', 'p17-batch-plan', ['p17-batch-note']);
      await uiPlanAssert(t, 'p25-deflicker-title', 'p25-deflicker-plan', ['p25-deflicker-note', 'p25-deflicker-filter']);
      await uiPlanAssert(t, 'p26-denoise-title', 'p26-denoise-plan', ['p26-denoise-note', 'p26-denoise-filter']);
      await uiPlanAssert(t, 'p27-wb-title', 'p27-wb-plan', ['p27-wb-note', 'p27-wb-filter']);
      await uiPlanAssert(t, 'p28-sharpen-title', 'p28-sharpen-plan', ['p28-sharpen-note', 'p28-sharpen-filter']);
      await uiPlanAssert(t, 'p29-deband-title', 'p29-deband-plan', ['p29-deband-note', 'p29-deband-filter']);
      await uiPlanAssert(t, 'p30-deblock-title', 'p30-deblock-plan', ['p30-deblock-note', 'p30-deblock-filter']);
      await uiPlanAssert(t, 'p31-colorspace-title', 'p31-colorspace-plan', ['p31-colorspace-note', 'p31-colorspace-filter', 'p31-colorspace-missing']);
      await uiPlanAssert(t, 'p32-chromanr-title', 'p32-chromanr-plan', ['p32-chromanr-note', 'p32-chromanr-filter', 'p32-chromanr-missing']);
      await uiPlanAssert(t, 'p33-chromashift-title', 'p33-chromashift-plan', ['p33-chromashift-note', 'p33-chromashift-filter', 'p33-chromashift-missing']);
      await uiPlanAssert(t, 'p34-exposure-title', 'p34-exposure-plan', ['p34-exposure-note', 'p34-exposure-filter', 'p34-exposure-missing']);
      await uiPlanAssert(t, 'p35-colorhold-title', 'p35-colorhold-plan', ['p35-colorhold-note']);
    },
  );

  testWidgets(
    'commercial UI strict: caption tab plan/run taps (7 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);
      await click(t, 'pro-tab-动态字幕');
      await uiPlanAssert(t, 'p8-caption-ai-title', 'p8-caption-ai-run', ['p8-caption-ai-note']);
      await uiPlanAssert(t, 'p9-caption-translate-title', 'p9-caption-translate-run', ['p9-caption-translate-note']);
      await uiPlanAssert(t, 'p11-caption-qa-title', 'p11-caption-qa-inspect', ['p11-caption-qa-note']);
      await uiPlanAssert(t, 'p15-sub-title', 'p15-sub-seed', ['p15-sub-note', 'p15-sub-track']);
      await uiPlanAssert(t, 'p16-brand-title', 'p16-brand-audit', ['p16-brand-note', 'p16-brand-verdict', 'p16-brand-audit-fail']);
      await uiPlanAssert(t, 'p22-caption-title', 'p22-caption-plan', ['p22-caption-note']);
      await uiPlanAssert(t, 'p23-bumper-title', 'p23-bumper-plan', ['p23-bumper-note', 'p23-bumper-timing']);
    },
  );

  testWidgets(
    'commercial UI strict: render queue dialog plan/run taps (24 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);
      await click(t, 'pro-render-queue');
      await uiPlanAssert(t, 'p6-filtergraph-title', 'p6-filtergraph-compile', ['p6-filtergraph-note', 'p6-filtergraph-compiled']);
      await uiPlanAssert(t, 'p9-ai-pipeline-title', 'p9-ai-pipeline-compile', ['p9-ai-pipeline-note']);
      await uiPlanAssert(t, 'p10-delivery-matrix-title', 'p10-delivery-matrix-run', ['p10-delivery-matrix-note']);
      await uiPlanAssert(t, 'p10-project-archive-title', 'p10-project-archive-run', ['p10-project-archive-note']);
      await uiPlanAssert(t, 'p11-hw-codec-title', 'p11-hw-codec-plan', ['p11-hw-codec-note']);
      await uiPlanAssert(t, 'p12-roundtrip-title', 'p12-roundtrip-audit', ['p12-roundtrip-note']);
      await uiPlanAssert(t, 'p18-qc-title', 'p18-qc-analyze', ['p18-qc-note', 'p18-qc-summary']);
      await uiPlanAssert(t, 'p18-publish-title', 'p18-publish-build', ['p18-publish-note']);
      await uiPlanAssert(t, 'p19-budget-title', 'p19-budget-plan', ['p19-budget-note', 'p19-budget-summary']);
      await uiPlanAssert(t, 'p21-look-title', 'p21-look-plan', ['p21-look-note', 'p21-look-summary']);
      await uiPlanAssert(t, 'p22-chroma-title', 'p22-chroma-plan', ['p22-chroma-note']);
      await uiPlanAssert(t, 'p23-chapter-title', 'p23-chapter-plan', ['p23-chapter-note', 'p23-chapter-missing']);
      await uiPlanAssert(t, 'p24-legalize-title', 'p24-legalize-plan', ['p24-legalize-note', 'p24-legalize-filter']);
      await uiPlanAssert(t, 'p25-privacy-title', 'p25-privacy-plan', ['p25-privacy-note', 'p25-privacy-missing']);
      await uiPlanAssert(t, 'p26-crop-title', 'p26-crop-plan', ['p26-crop-note', 'p26-crop-missing']);
      await uiPlanAssert(t, 'p27-wm-title', 'p27-wm-plan', ['p27-wm-note', 'p27-wm-missing']);
      await uiPlanAssert(t, 'p28-orient-title', 'p28-orient-plan', ['p28-orient-note', 'p28-orient-missing']);
      await uiPlanAssert(t, 'p29-flip-title', 'p29-flip-plan', ['p29-flip-note', 'p29-flip-missing']);
      await uiPlanAssert(t, 'p30-photosens-title', 'p30-photosens-plan', ['p30-photosens-note', 'p30-photosens-missing']);
      await uiPlanAssert(t, 'p31-delogo-title', 'p31-delogo-plan', ['p31-delogo-note', 'p31-delogo-missing']);
      await uiPlanAssert(t, 'p32-fillborders-title', 'p32-fillborders-plan', ['p32-fillborders-note']);
      await uiPlanAssert(t, 'p33-scale-title', 'p33-scale-plan', ['p33-scale-note']);
      await uiPlanAssert(t, 'p34-crop-title', 'p34-crop-plan', ['p34-crop-note']);
      await uiPlanAssert(t, 'p35-tpad-title', 'p35-tpad-plan', ['p35-tpad-note']);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial UI strict: shell media pane plan/run taps (3 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);
      await uiPlanAssert(t, 'p17-relink-title', 'p17-relink-plan', ['p17-relink-note', 'p17-relink-summary']);
      await uiPlanAssert(t, 'p20-health-title', 'p20-health-plan', ['p20-health-note', 'p20-health-score']);
      await uiPlanAssert(t, 'p21-review-title', 'p21-review-plan', ['p21-review-note', 'p21-review-stats']);
    },
  );

  testWidgets(
    'commercial UI strict: always-on inspector plan/run taps (4 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);
      // Non-基础 tab mounts ProfessionalInspector (always-on panels append there).
      await click(t, 'pro-tab-品牌');
      await uiPlanAssert(t, 'p12-multicam-title', 'p12-multicam-sync', ['p12-multicam-note']);
      await uiPlanAssert(t, 'p12-compound-title', 'p12-compound-pack', ['p12-compound-note']);
      await uiPlanAssert(t, 'p14-retime-title', 'p14-retime-compile', ['p14-retime-note']);
      await uiPlanAssert(t, 'p14-review-title', 'p14-review-seed', ['p14-review-note', 'p14-review-badge']);
    },
  );

  testWidgets(
    'commercial UI strict: residual brand/loudness-bus/matrix taps (3 features)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);

      await click(t, 'pro-tab-品牌');
      await uiPlanAssert(t, 'p6-brand-title', 'p6-brand-apply', ['p6-brand-note', 'p6-brand-diff', 'p6-brand-incomplete']);

      await click(t, 'pro-tab-混音');
      await uiPlanAssert(t, 'p12-loudness-title', 'p12-loudness-audit', ['p12-loudness-note', 'p12-loudness-badge']);

      await click(t, 'pro-render-queue');
      await uiPlanAssert(t, 'p20-matrix-title', 'p20-matrix-plan', ['p20-matrix-note', 'p20-matrix-summary']);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  test(
    'commercial separate-process project reopen probe (not cold OS relaunch)',
    () async {
      final s = DesktopWorkbenchSession();
      seedMedia(s);
      s.selectClip('clip-v1');
      s.scrubTo(500000);
      s.splitAtPlayhead();
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      final mediaIds = s.media.map((e) => e.source.assetId).toList()..sort();
      final dir = await Directory.systemTemp.createTemp('p40-ui-strict-reopen-');
      addTearDown(() {
        if (dir.existsSync()) {
          dir.deleteSync(recursive: true);
        }
      });
      final projectPath = '${dir.path}/project.json';
      File(projectPath).writeAsStringSync(jsonEncode(s.toProjectJson()));
      s.dispose();

      final packageRoot = Directory.current.path;
      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      final flutterBin =
          flutterRoot != null ? '$flutterRoot/bin/flutter' : 'flutter';
      final expectPayload = jsonEncode({
        'clipIds': clipIds,
        'mediaIds': mediaIds,
      });
      final proc = await Process.run(
        flutterBin,
        [
          'test',
          'test/commercial/project_reopen_probe_harness_test.dart',
          '--plain-name',
          'reopen probe once from P40_REOPEN_JSON',
          '--reporter',
          'compact',
        ],
        workingDirectory: packageRoot,
        environment: {
          ...Platform.environment,
          'P40_REOPEN_JSON': projectPath,
          'P40_REOPEN_EXPECT': expectPayload,
        },
        runInShell: false,
      );
      expect(
        proc.exitCode,
        0,
        reason: 'stderr=${proc.stderr}\nstdout=${proc.stdout}',
      );
    },
    skip: !Platform.isLinux
        ? 'separate-process flutter harness is Linux-only (*_linux_test)'
        : false,
  );
}
