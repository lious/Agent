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
  testWidgets('16.05 audio beat energy marker assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p16-beat-title')), findsOneWidget);

    await click(t, 'p16-beat-detect');
    expect(s.professional.beatMeterId, '4/4');
    expect(s.professional.beatTrack, isNotNull);
    final track = s.professional.beatTrack!;
    expect(track.estimatedBpm, inInclusiveRange(118.0, 122.0));
    expect(track.markers, hasLength(12));
    expect(track.timeSignature, audio.BeatTimeSignature.fourFour);
    final downbeats = [
      for (final marker in track.markers)
        if (marker.isDownbeat) marker.timeMs,
    ];
    expect(downbeats, hasLength(3));
    expect(downbeats[0], closeTo(0, 25));
    expect(downbeats[1], closeTo(2000, 25));
    expect(downbeats[2], closeTo(4000, 25));
    expect(find.byKey(const Key('p16-beat-summary')), findsOneWidget);
    expect(find.byKey(const Key('p16-beat-downbeats')), findsOneWidget);
    expect(s.professional.beatNote, contains('meter=4/4'));

    await click(t, 'p16-beat-snap');
    expect(s.professional.beatSnapHit, isNotNull);
    expect(s.professional.beatSnapHit!.timeMs, closeTo(2000, 25));
    expect(s.professional.beatSnapMissed, isTrue);
    expect(find.byKey(const Key('p16-beat-snap-result')), findsOneWidget);

    await click(t, 'p16-beat-meter-3-4');
    expect(s.professional.beatMeterId, '3/4');
    expect(s.professional.beatTrack!.timeSignature, audio.BeatTimeSignature.threeFour);
    final triple = [
      for (final marker in s.professional.beatTrack!.markers)
        if (marker.isDownbeat) marker.timeMs,
    ];
    expect(triple, hasLength(4));
    for (var i = 1; i < triple.length; i++) {
      expect(triple[i] - triple[i - 1], closeTo(1500, 30));
    }
  });

  testWidgets('16.05 cube LUT and video scope assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p16-lut-title')), findsOneWidget);

    await click(t, 'p16-lut-preview');
    expect(s.professional.lutPresetId, 'teal_orange_cinematic');
    expect(s.professional.lut, isNotNull);
    expect(s.professional.lut!.id, 'teal_orange_cinematic');
    expect(s.professional.lut!.title, 'Teal Orange Cinematic');
    expect(s.professional.lutCubePreview, contains('TITLE'));
    expect(s.professional.lutCubePreview, contains('LUT_3D_SIZE'));
    final shadow = s.professional.lutSample!;
    expect(shadow.b, greaterThan(shadow.r));
    expect(shadow.b, greaterThan(0.10));
    expect(shadow.r, lessThan(0.10));
    expect(s.professional.scopeFixtureId, 'legal');
    expect(s.professional.scopeReport, isNotNull);
    expect(s.professional.scopeReport!.gamutAudit.isBroadcastLegal, isTrue);
    expect(s.professional.scopeReport!.gamutAudit.superBlackRatio, closeTo(0, 1e-9));
    expect(s.professional.scopeReport!.gamutAudit.superWhiteRatio, closeTo(0, 1e-9));
    expect(s.professional.scopeReport!.vectorscope.maxChromaRadius, closeTo(0, 1e-9));
    expect(s.professional.scopeReport!.lumaWaveform.avgLuma.first, closeTo(0.5, 1e-9));
    expect(find.byKey(const Key('p16-lut-cube')), findsOneWidget);
    expect(find.byKey(const Key('p16-scope-summary')), findsOneWidget);

    await click(t, 'p16-lut-preset-identity');
    expect(s.professional.lutPresetId, 'identity');
    expect(s.professional.lutSample!.r, closeTo(0.10, 1e-9));
    expect(s.professional.lutSample!.g, closeTo(0.10, 1e-9));
    expect(s.professional.lutSample!.b, closeTo(0.10, 1e-9));

    await click(t, 'p16-lut-preset-warm_vintage_fade');
    expect(s.professional.lutPresetId, 'warm_vintage_fade');
    expect(s.professional.lut!.title, 'Warm Vintage Fade');
    final lifted = s.professional.lut!.sample(0, 0, 0);
    expect(lifted.r, greaterThan(0));
    expect(lifted.g, greaterThan(0));
    expect(lifted.b, greaterThan(0));

    await click(t, 'p16-scope-illegal');
    final audit = s.professional.scopeReport!.gamutAudit;
    expect(s.professional.scopeFixtureId, 'illegal');
    expect(audit.isBroadcastLegal, isFalse);
    expect(audit.superBlackRatio, closeTo(0.5, 1e-9));
    expect(audit.superWhiteRatio, closeTo(0.5, 1e-9));
  });

  testWidgets('16.05 platform thumbnail layout assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p16-thumb-title')), findsOneWidget);

    await click(t, 'p16-thumb-compose');
    expect(s.professional.thumbPresetId, 'youtube_16x9');
    expect(s.professional.thumbPlan, isNotNull);
    final youtube = s.professional.thumbPlan!;
    expect(youtube.presetId, 'youtube_16x9');
    expect(youtube.canvasWidthPx, 1280);
    expect(youtube.canvasHeightPx, 720);
    expect(youtube.headline.ruleOfThirdsSlot, 'left_third');
    expect(youtube.headline.normRect.centerX, lessThan(0.5));
    expect(youtube.collision.isCollisionFree, isTrue);
    expect(youtube.readability.wcagLevel, motion.ThumbnailWcagLevel.aaa);
    expect(youtube.readability.contrastRatio, closeTo(21.0, 1e-9));
    expect(find.byKey(const Key('p16-thumb-collision')), findsOneWidget);
    expect(find.byKey(const Key('p16-thumb-readability')), findsOneWidget);
    expect(s.professional.thumbNote, contains('YouTube 16:9 横版封面'));

    await click(t, 'p16-thumb-preset-shorts_tiktok_9x16');
    final shorts = s.professional.thumbPlan!;
    expect(shorts.presetId, 'shorts_tiktok_9x16');
    expect(shorts.canvasWidthPx, 1080);
    expect(shorts.canvasHeightPx, 1920);
    expect(shorts.collision.isCollisionFree, isTrue);
    expect(s.professional.thumbNote, contains('Shorts / TikTok 9:16 竖版封面'));

    await click(t, 'p16-thumb-preset-instagram_feed_4x5');
    expect(s.professional.thumbPlan!.presetId, 'instagram_feed_4x5');
    expect(s.professional.thumbPlan!.canvasWidthPx, 1080);
    expect(s.professional.thumbPlan!.canvasHeightPx, 1350);
    expect(s.professional.thumbPlan!.collision.isCollisionFree, isTrue);

    await click(t, 'p16-thumb-preset-x_card_16x9');
    expect(s.professional.thumbPlan!.presetId, 'x_card_16x9');
    expect(s.professional.thumbPlan!.canvasWidthPx, 1200);
    expect(s.professional.thumbPlan!.canvasHeightPx, 675);
    expect(s.professional.thumbPlan!.collision.isCollisionFree, isTrue);
    expect(s.professional.thumbNote, contains('X 卡片 16:9 封面'));
  });

  testWidgets('16.05 BrandKit compliance auditor assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p16-brand-title')), findsOneWidget);

    await click(t, 'p16-brand-audit');
    expect(s.professional.brandKitId, 'creator_clean_dark');
    expect(s.professional.brandProfile, isNotNull);
    expect(s.professional.brandProfile!.typography.primaryFontFamily, 'Inter');
    expect(s.professional.brandProfile!.palette.primary, '#4DA3FF');
    expect(s.professional.brandReport, isNotNull);
    expect(s.professional.brandReport!.verdict, doc.BrandComplianceVerdict.pass);
    expect(s.professional.brandReport!.stats.failCount, 0);
    expect(
      s.professional.brandReport!.findings.where((item) => item.suggestion != null),
      isEmpty,
    );
    expect(find.byKey(const Key('p16-brand-palette')), findsOneWidget);
    expect(find.byKey(const Key('p16-brand-verdict')), findsOneWidget);
    expect(s.professional.brandKitNote, contains('verdict=pass'));

    await click(t, 'p16-brand-preset-editorial_warm_light');
    expect(s.professional.brandKitId, 'editorial_warm_light');
    expect(
      s.professional.brandProfile!.typography.primaryFontFamily,
      'Source Serif 4',
    );
    expect(s.professional.brandReport!.verdict, doc.BrandComplianceVerdict.pass);

    await click(t, 'p16-brand-audit-fail');
    expect(s.professional.brandUsageKind, 'deviant');
    expect(s.professional.brandReport!.verdict, doc.BrandComplianceVerdict.fail);
    expect(s.professional.brandReport!.stats.failCount, greaterThan(0));
    expect(
      s.professional.brandReport!.findings.where((item) => item.suggestion != null),
      isNotEmpty,
    );
    expect(find.byKey(const Key('p16-brand-fixes')), findsOneWidget);
    expect(s.professional.brandKitNote, contains('verdict=fail'));

    await click(t, 'p16-brand-audit');
    expect(s.professional.brandUsageKind, 'compliant');
    expect(s.professional.brandReport!.verdict, doc.BrandComplianceVerdict.pass);
  });
}
