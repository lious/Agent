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

/// Phase 40 commercial **UI depth-2** suite (ADR 0576 / t415u).
/// Promote plan-tap titles only via multi-step UI (preset→plan→visible
/// result, often bake enqueue/run). Not cold OS; not I-010/I-023/真机.
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;

  @override
  String get capabilityNote => 'CapturingRenderExecutor (ui-depth2)';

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

void seedMedia(DesktopWorkbenchSession s, {String id = 'p40-ui-depth2'}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: '5' * 64,
        uri: 'fixture-ui-depth2.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-depth2.mp4',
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

/// Preset chip → plan/run → at least one visible result key.
Future<void> presetPlanAssert(
  WidgetTester t, {
  required String titleKey,
  String? presetKey,
  required String actionKey,
  required List<String> resultKeys,
}) async {
  expect(find.byKey(Key(titleKey)), findsOneWidget, reason: titleKey);
  if (presetKey != null) {
    await click(t, presetKey);
  }
  await click(t, actionKey);
  final hit = resultKeys.any((k) => find.byKey(Key(k)).evaluate().isNotEmpty);
  expect(hit, isTrue, reason: 'after $actionKey need one of $resultKeys');
}

void main() {
  testWidgets(
    'commercial UI depth2: mixer repair preset+plan×6 then bake enqueue/run',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d2-mix');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d2-mix',
      );

      await click(t, 'pro-tab-混音');
      await presetPlanAssert(
        t,
        titleKey: 'p31-hum-title',
        presetKey: 'p31-hum-preset-hum_notch_50',
        actionKey: 'p31-hum-plan',
        resultKeys: ['p31-hum-filter', 'p31-hum-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p25-declick-title',
        presetKey: 'p25-declick-preset-dialogue_pops',
        actionKey: 'p25-declick-plan',
        resultKeys: ['p25-declick-filter', 'p25-declick-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p26-adeclip-title',
        presetKey: 'p26-adeclip-preset-dialogue_soft',
        actionKey: 'p26-adeclip-plan',
        resultKeys: ['p26-adeclip-filter', 'p26-adeclip-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p22-room-title',
        presetKey: 'p22-room-preset-dialogue_edit',
        actionKey: 'p22-room-plan',
        resultKeys: ['p22-room-graph', 'p22-room-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p24-join-title',
        presetKey: 'p24-join-preset-jump_cut_soft',
        actionKey: 'p24-join-plan',
        resultKeys: ['p24-join-filter', 'p24-join-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p20-cleanup-title',
        presetKey: 'p20-cleanup-preset-podcast_close_mic',
        actionKey: 'p20-cleanup-plan',
        resultKeys: ['p20-cleanup-graph', 'p20-cleanup-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p18-jump-title',
        presetKey: 'p18-jump-preset-podcast_tight',
        actionKey: 'p18-jump-plan',
        resultKeys: ['p18-jump-summary', 'p18-jump-note', 'p18-jump-graph'],
      );

      await bakeEnqueueRun(t, cap);
    },
  );

  testWidgets(
    'commercial UI depth2: motion finish preset+plan×8 then split→bake',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d2-motion');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d2-motion',
      );

      await click(t, 'pro-tab-动效');
      await presetPlanAssert(
        t,
        titleKey: 'p27-fade-title',
        presetKey: 'p27-fade-preset-soft_black_inout',
        actionKey: 'p27-fade-plan',
        resultKeys: ['p27-fade-note', 'p27-fade-core', 'p27-fade-metrics'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p28-hold-title',
        presetKey: 'p28-hold-preset-tail_hold_1s',
        actionKey: 'p28-hold-plan',
        resultKeys: ['p28-hold-note', 'p28-hold-core'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p26-deint-title',
        presetKey: 'p26-deint-preset-broadcast_tff',
        actionKey: 'p26-deint-plan',
        resultKeys: ['p26-deint-note', 'p26-deint-core'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p25-fit-title',
        presetKey: 'p25-fit-preset-youtube_letterbox',
        actionKey: 'p25-fit-plan',
        resultKeys: ['p25-fit-note', 'p25-fit-export', 'p25-fit-size'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p30-expand-title',
        presetKey: 'p30-expand-preset-expand_cw_30deg',
        actionKey: 'p30-expand-plan',
        resultKeys: ['p30-expand-note', 'p30-expand-core'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p35-smartblur-title',
        presetKey: 'p35-smartblur-preset-smartblur_mild',
        actionKey: 'p35-smartblur-plan',
        resultKeys: ['p35-smartblur-note', 'p35-smartblur-core'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p34-dblur-title',
        presetKey: 'p34-dblur-preset-dblur_horizontal',
        actionKey: 'p34-dblur-plan',
        resultKeys: ['p34-dblur-note', 'p34-dblur-core'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p23-switch-title',
        presetKey: 'p23-switch-preset-talk_show',
        actionKey: 'p23-switch-plan',
        resultKeys: ['p23-switch-note', 'p23-switch-cuts', 'p23-switch-shots'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p24-handle-title',
        presetKey: 'p24-handle-preset-interview_natural',
        actionKey: 'p24-handle-plan',
        resultKeys: [
          'p24-handle-note',
          'p24-handle-filter',
          'p24-handle-missing',
          'p24-handle-cuts',
        ],
      );

      await click(t, 'workbench-clip-clip-v1');
      final ruler = find.byKey(const Key('workbench-ruler'));
      await t.ensureVisible(ruler);
      final box = t.getRect(ruler);
      await t.tapAt(Offset(box.left + box.width * 0.25, box.center.dy));
      await t.pumpAndSettle();
      final before = s.clips.length;
      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThan(before));

      await bakeEnqueueRun(t, cap);
    },
  );

  testWidgets(
    'commercial UI depth2: color finish preset+plan×7 then bake enqueue/run',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d2-color');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d2-color',
      );

      await click(t, 'pro-tab-调色');
      await presetPlanAssert(
        t,
        titleKey: 'p25-deflicker-title',
        presetKey: 'p25-deflicker-preset-interview_lights',
        actionKey: 'p25-deflicker-plan',
        resultKeys: ['p25-deflicker-filter', 'p25-deflicker-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p29-deband-title',
        presetKey: 'p29-deband-preset-subtle_deband',
        actionKey: 'p29-deband-plan',
        resultKeys: ['p29-deband-filter', 'p29-deband-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p30-deblock-title',
        presetKey: 'p30-deblock-preset-subtle_deblock',
        actionKey: 'p30-deblock-plan',
        resultKeys: ['p30-deblock-filter', 'p30-deblock-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p32-chromanr-title',
        presetKey: 'p32-chromanr-preset-chromanr_mild',
        actionKey: 'p32-chromanr-plan',
        resultKeys: [
          'p32-chromanr-filter',
          'p32-chromanr-note',
          'p32-chromanr-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p33-chromashift-title',
        presetKey: 'p33-chromashift-preset-chroma_shift_mild',
        actionKey: 'p33-chromashift-plan',
        resultKeys: [
          'p33-chromashift-filter',
          'p33-chromashift-note',
          'p33-chromashift-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p34-exposure-title',
        presetKey: 'p34-exposure-preset-exposure_plus_half',
        actionKey: 'p34-exposure-plan',
        resultKeys: [
          'p34-exposure-filter',
          'p34-exposure-note',
          'p34-exposure-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p35-colorhold-title',
        presetKey: 'p35-colorhold-preset-colorhold_red',
        actionKey: 'p35-colorhold-plan',
        resultKeys: [
          'p35-colorhold-filter',
          'p35-colorhold-note',
          'p35-colorhold-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p31-colorspace-title',
        presetKey: 'p31-colorspace-preset-matrix_601_525_to_709',
        actionKey: 'p31-colorspace-plan',
        resultKeys: [
          'p31-colorspace-filter',
          'p31-colorspace-note',
          'p31-colorspace-missing',
        ],
      );

      await bakeEnqueueRun(t, cap);
    },
  );

  testWidgets(
    'commercial UI depth2: delivery orient/flip/wm/scale/tpad/fillborders→bake',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d2-deliv');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d2-deliv',
      );

      await click(t, 'pro-render-queue');
      await presetPlanAssert(
        t,
        titleKey: 'p28-orient-title',
        presetKey: 'p28-orient-preset-rotate_clock_90',
        actionKey: 'p28-orient-plan',
        resultKeys: [
          'p28-orient-filter',
          'p28-orient-note',
          'p28-orient-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p29-flip-title',
        presetKey: 'p29-flip-preset-mirror_horizontal',
        actionKey: 'p29-flip-plan',
        resultKeys: ['p29-flip-filter', 'p29-flip-note', 'p29-flip-missing'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p27-wm-title',
        presetKey: 'p27-wm-preset-corner_bug_text',
        actionKey: 'p27-wm-plan',
        resultKeys: ['p27-wm-filter', 'p27-wm-note', 'p27-wm-missing'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p33-scale-title',
        presetKey: 'p33-scale-preset-scale_1920x1080',
        actionKey: 'p33-scale-plan',
        resultKeys: [
          'p33-scale-filter',
          'p33-scale-note',
          'p33-scale-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p35-tpad-title',
        presetKey: 'p35-tpad-preset-pad_black_1s',
        actionKey: 'p35-tpad-plan',
        resultKeys: ['p35-tpad-filter', 'p35-tpad-note', 'p35-tpad-missing'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p32-fillborders-title',
        presetKey: 'p32-fillborders-preset-fill_mirror',
        actionKey: 'p32-fillborders-plan',
        resultKeys: [
          'p32-fillborders-filter',
          'p32-fillborders-note',
          'p32-fillborders-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p30-photosens-title',
        presetKey: 'p30-photosens-preset-photosens_standard',
        actionKey: 'p30-photosens-plan',
        resultKeys: [
          'p30-photosens-filter',
          'p30-photosens-note',
          'p30-photosens-missing',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p34-crop-title',
        presetKey: 'p34-crop-preset-crop_160x90',
        actionKey: 'p34-crop-plan',
        resultKeys: ['p34-crop-filter', 'p34-crop-note', 'p34-crop-missing'],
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
    'commercial UI depth2: caption QA/bumper/brand/sub multi-step',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d2-cap');
      await pumpShell(t, s);

      await click(t, 'pro-tab-动态字幕');
      // inspect → autofix (two UI actions).
      await presetPlanAssert(
        t,
        titleKey: 'p11-caption-qa-title',
        actionKey: 'p11-caption-qa-inspect',
        resultKeys: ['p11-caption-qa-note'],
      );
      await click(t, 'p11-caption-qa-autofix');
      expect(find.byKey(const Key('p11-caption-qa-note')), findsOneWidget);

      await presetPlanAssert(
        t,
        titleKey: 'p23-bumper-title',
        presetKey: 'p23-bumper-preset-youtube_standard',
        actionKey: 'p23-bumper-plan',
        resultKeys: ['p23-bumper-note', 'p23-bumper-timing', 'p23-bumper-ass'],
      );
      await click(t, 'p16-brand-preset-creator_clean_dark');
      await presetPlanAssert(
        t,
        titleKey: 'p16-brand-title',
        actionKey: 'p16-brand-audit',
        resultKeys: [
          'p16-brand-note',
          'p16-brand-verdict',
          'p16-brand-audit-fail',
          'p16-brand-fixes',
        ],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p15-sub-title',
        actionKey: 'p15-sub-seed',
        resultKeys: ['p15-sub-note', 'p15-sub-track'],
      );
      if (find.byKey(const Key('p15-sub-export')).evaluate().isNotEmpty) {
        await click(t, 'p15-sub-export');
      } else if (find.byKey(const Key('p15-sub-audit')).evaluate().isNotEmpty) {
        await click(t, 'p15-sub-audit');
      }
    },
  );

  testWidgets(
    'commercial UI depth2: inspector multicam/retime + queue hw-codec/qc/budget',
    (t) async {
      final cap = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-d2-insp');
      await pumpShell(
        t,
        s,
        renderExecutor: cap,
        renderOutputDirectory: '/tmp/studio-p40-d2-insp',
      );

      await click(t, 'pro-tab-品牌');
      await click(t, 'p12-multicam-audio-follow');
      await presetPlanAssert(
        t,
        titleKey: 'p12-multicam-title',
        actionKey: 'p12-multicam-sync',
        resultKeys: ['p12-multicam-note'],
      );
      await presetPlanAssert(
        t,
        titleKey: 'p14-retime-title',
        presetKey: 'p14-retime-preset-fast-nearest',
        actionKey: 'p14-retime-compile',
        resultKeys: ['p14-retime-note', 'p14-retime-vf', 'p14-retime-af'],
      );

      await click(t, 'pro-render-queue');
      await click(t, 'p11-hw-codec-prefer-sw');
      await presetPlanAssert(
        t,
        titleKey: 'p11-hw-codec-title',
        actionKey: 'p11-hw-codec-plan',
        resultKeys: ['p11-hw-codec-note'],
      );
      await click(t, 'p18-qc-profile-broadcast_ebu_r128');
      await presetPlanAssert(
        t,
        titleKey: 'p18-qc-title',
        actionKey: 'p18-qc-analyze',
        resultKeys: ['p18-qc-summary', 'p18-qc-note', 'p18-qc-verdict'],
      );
      await click(t, 'p19-budget-preset-email_50mb');
      await presetPlanAssert(
        t,
        titleKey: 'p19-budget-title',
        actionKey: 'p19-budget-plan',
        resultKeys: ['p19-budget-summary', 'p19-budget-note'],
      );

      await click(t, 'p36-bake-plan');
      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');
      expect(cap.lastRequest, isNotNull);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );
}
