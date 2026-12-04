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

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1100),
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

void main() {
  testWidgets('19.05 multicam timecode and audio sync assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p19-sync-title')), findsOneWidget);

    await click(t, 'p19-sync-plan');
    expect(s.professional.syncStrategyId, 'timecode_first');
    expect(s.professional.syncPlan, isNotNull);
    final timecode = s.professional.syncPlan!;
    expect(timecode.referenceCameraId, 'cam_a');
    expect(timecode.alignments, hasLength(3));
    expect(timecode.alignmentFor('cam_a').isReference, isTrue);
    expect(timecode.alignmentFor('cam_a').relativeOffsetMs, closeTo(0.0, 1e-6));
    expect(timecode.alignmentFor('cam_b').relativeOffsetMs, closeTo(600.0, 1e-6));
    expect(timecode.alignmentFor('cam_b').offsetFrames, closeTo(18.0, 1e-6));
    expect(timecode.alignmentFor('cam_b').confidence, 1.0);
    expect(timecode.alignmentFor('cam_c').relativeOffsetMs, closeTo(-300.0, 1e-6));
    expect(timecode.alignmentFor('cam_c').offsetFrames, closeTo(-9.0, 1e-6));
    expect(timecode.commonOverlap.hasCommonOverlap, isTrue);
    expect(
      timecode.commonOverlap.commonOverlapDurationMs,
      closeTo(5100.0, 1e-3),
    );
    expect(find.byKey(const Key('p19-sync-offsets')), findsOneWidget);
    expect(find.byKey(const Key('p19-sync-overlap')), findsOneWidget);

    await click(t, 'p19-sync-strategy-audio_waveform_xcorr');
    expect(s.professional.syncStrategyId, 'audio_waveform_xcorr');
    final audioPlan = s.professional.syncPlan!;
    expect(audioPlan.alignmentFor('cam_b').relativeOffsetMs, closeTo(600.0, 20));
    expect(audioPlan.alignmentFor('cam_c').relativeOffsetMs, closeTo(-300.0, 20));
    expect(audioPlan.alignmentFor('cam_b').confidence, greaterThan(0.8));
    expect(audioPlan.alignmentFor('cam_c').confidence, greaterThan(0.8));

    await click(t, 'p19-sync-strategy-hybrid_verify');
    expect(s.professional.syncStrategyId, 'hybrid_verify');
    final hybrid = s.professional.syncPlan!;
    expect(hybrid.alignmentFor('cam_b').relativeOffsetMs, closeTo(600.0, 20));
    expect(hybrid.alignmentFor('cam_c').relativeOffsetMs, closeTo(-300.0, 20));
    expect(hybrid.commonOverlap.hasCommonOverlap, isTrue);
  });

  testWidgets('19.05 highlight reel hook planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p19-hl-title')), findsOneWidget);

    await click(t, 'p19-hl-plan');
    expect(s.professional.highlightPresetId, 'tiktok_30s_hook');
    expect(s.professional.highlightPinHook, isTrue);
    expect(s.professional.highlightPlan, isNotNull);
    final tiktok = s.professional.highlightPlan!;
    expect(tiktok.config.id, 'tiktok_30s_hook');
    expect(tiktok.hasPinnedHook, isTrue);
    expect(
      [for (final segment in tiktok.segments) segment.role],
      [
        nle.HighlightNarrativeRole.hook,
        nle.HighlightNarrativeRole.build,
        nle.HighlightNarrativeRole.climax,
        nle.HighlightNarrativeRole.cta,
      ],
    );
    expect(tiktok.totalReelDurationMs, lessThanOrEqualTo(30000));
    expect(tiktok.totalReelDurationMs, greaterThan(0));
    expect(tiktok.sourceCoverageRatio, greaterThan(0));
    expect(tiktok.ffmpegFilterGraph, contains('trim='));
    expect(tiktok.ffmpegFilterGraph, contains('atrim='));
    expect(tiktok.ffmpegFilterGraph, contains('concat='));
    expect(find.byKey(const Key('p19-hl-segments')), findsOneWidget);
    expect(find.byKey(const Key('p19-hl-summary')), findsOneWidget);
    expect(find.byKey(const Key('p19-hl-graph')), findsOneWidget);

    final pinnedDuration = tiktok.totalReelDurationMs;
    await click(t, 'p19-hl-pin');
    expect(s.professional.highlightPinHook, isFalse);
    expect(s.professional.highlightPlan!.hasPinnedHook, isFalse);
    expect(
      s.professional.highlightPlan!.totalReelDurationMs,
      greaterThanOrEqualTo(pinnedDuration),
    );

    await click(t, 'p19-hl-pin');
    expect(s.professional.highlightPinHook, isTrue);
    await click(t, 'p19-hl-preset-youtube_shorts_60s');
    expect(s.professional.highlightPresetId, 'youtube_shorts_60s');
    expect(
      s.professional.highlightPlan!.totalReelDurationMs,
      lessThanOrEqualTo(60000),
    );
    await click(t, 'p19-hl-preset-trailer_90s_arc');
    expect(s.professional.highlightPresetId, 'trailer_90s_arc');
    expect(
      [
        for (final segment in s.professional.highlightPlan!.segments)
          segment.role.id,
      ],
      ['hook', 'build', 'climax', 'cta'],
    );
  });

  testWidgets('19.05 proxy transcode and cache lifecycle assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('p19-proxy-title')), findsOneWidget);
    await click(t, 'p19-proxy-plan');
    expect(s.professional.proxyPolicyId, 'half_res_h264_fast');
    expect(s.professional.proxyPlan, isNotNull);
    expect(s.professional.cachePlan, isNotNull);
    final transcode = s.professional.proxyPlan!;
    expect(transcode.summary.skipNotNeededCount, 1);
    expect(transcode.summary.reuseValidCount, 1);
    expect(transcode.summary.generateNewCount, 1);
    expect(transcode.summary.rebuildStaleCount, 1);
    expect(
      transcode.decisions.map((item) => item.action).toSet(),
      {
        doc.ProxyPlanAction.skipNotNeeded,
        doc.ProxyPlanAction.reuseValid,
        doc.ProxyPlanAction.generateNew,
        doc.ProxyPlanAction.rebuildStale,
      },
    );
    final eviction = s.professional.cachePlan!;
    final evicted = {
      for (final decision in eviction.decisions)
        if (decision.evicted) decision.entry.entryId: decision.reason,
    };
    expect(evicted['orphan_old'], doc.CacheEvictionReason.orphan);
    expect(evicted['expired_proxy'], doc.CacheEvictionReason.ttlExpired);
    expect(evicted['lru_preview'], doc.CacheEvictionReason.lruQuota);
    final retained = [
      for (final decision in eviction.decisions)
        if (!decision.evicted) decision.entry.entryId,
    ];
    expect(retained, containsAll(['pinned_proxy', 'active_preview', 'locked_wave']));
    expect(eviction.quotaSatisfied, isTrue);
    expect(find.byKey(const Key('p19-proxy-queue')), findsOneWidget);
    expect(find.byKey(const Key('p19-proxy-eviction')), findsOneWidget);

    await click(t, 'p19-proxy-policy-quarter_res_mobile_edit');
    expect(s.professional.proxyPolicyId, 'quarter_res_mobile_edit');
    expect(s.professional.proxyPlan!.summary.rebuildStaleCount, 1);
    await click(t, 'p19-proxy-policy-prores_proxy_1080p');
    expect(s.professional.proxyPolicyId, 'prores_proxy_1080p');
    expect(s.professional.proxyPlan!.summary.generateNewCount, 1);
  });

  testWidgets('19.05 export bitrate budget planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p19-budget-title')), findsOneWidget);

    await click(t, 'p19-budget-plan');
    expect(s.professional.exportPresetId, 'discord_25mb');
    expect(s.professional.exportSceneId, 'high_motion_gaming');
    expect(s.professional.exportReport, isNotNull);
    final gaming = s.professional.exportReport!;
    expect(gaming.request.preset.presetId, 'discord_25mb');
    expect(
      gaming.request.sceneComplexity,
      ExportSceneComplexity.highMotionGaming,
    );
    expect(gaming.plans.length, greaterThanOrEqualTo(3));
    expect(
      gaming.plans.map((plan) => plan.codec).toList(),
      containsAll([
        ExportVideoCodec.h264,
        ExportVideoCodec.h265,
        ExportVideoCodec.av1,
      ]),
    );
    final recommended = gaming.recommendedPlan;
    expect(recommended.estimatedTotalSizeMb, lessThanOrEqualTo(25.0 + 1e-6));
    expect(recommended.qualityScore, inInclusiveRange(0, 100));
    expect(recommended.estimatedVmafLow, lessThanOrEqualTo(recommended.estimatedVmafHigh));
    expect(recommended.downscaledResolution || recommended.reducedFrameRate, isTrue);
    expect(recommended.recommendTwoPass, isTrue);
    expect(find.byKey(const Key('p19-budget-summary')), findsOneWidget);
    expect(find.byKey(const Key('p19-budget-compare')), findsOneWidget);

    final gamingScore = recommended.qualityScore;
    await click(t, 'p19-budget-scene-static_talking_head');
    expect(s.professional.exportSceneId, 'static_talking_head');
    expect(
      s.professional.exportReport!.recommendedPlan.qualityScore,
      greaterThan(gamingScore),
    );

    await click(t, 'p19-budget-scene-standard_vlog');
    expect(s.professional.exportSceneId, 'standard_vlog');

    await click(t, 'p19-budget-preset-youtube_4k_hdr');
    expect(s.professional.exportPresetId, 'youtube_4k_hdr');
    final youtube = s.professional.exportReport!.recommendedPlan;
    expect(youtube.outputWidth, greaterThanOrEqualTo(1920));
    expect(youtube.recommendTwoPass, isFalse);

    await click(t, 'p19-budget-preset-email_50mb');
    expect(s.professional.exportPresetId, 'email_50mb');
    await click(t, 'p19-budget-preset-tiktok_vertical_1080p');
    expect(s.professional.exportPresetId, 'tiktok_vertical_1080p');
    final tiktok = s.professional.exportReport!.recommendedPlan;
    expect(tiktok.outputWidth, lessThanOrEqualTo(1080));
    expect(tiktok.outputHeight, lessThanOrEqualTo(1920));
    expect(tiktok.outputWidth.isEven, isTrue);
    expect(tiktok.outputHeight.isEven, isTrue);
    await click(t, 'p19-budget-preset-archive_master_prores');
    expect(s.professional.exportPresetId, 'archive_master_prores');
    expect(
      s.professional.exportReport!.recommendedPlan.codec,
      ExportVideoCodec.prores,
    );
  });
}
