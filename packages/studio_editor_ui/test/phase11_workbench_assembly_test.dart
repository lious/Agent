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

Future<void> pumpShell(WidgetTester tester, DesktopWorkbenchSession s) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.webDesktop,
      session: s,
      initialWidth: 1600,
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
  testWidgets('11.05 HUD reflects budget quality, prefetch, J-K-L and FPS', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('playback-perf-hud-quality')), findsOneWidget);
    expect(find.byKey(const Key('playback-perf-hud-budget')), findsOneWidget);
    expect(find.byKey(const Key('playback-perf-hud-prefetch')), findsOneWidget);
    expect(s.playbackPreviewQuality, AdaptivePreviewQuality.full);
    expect(s.playbackPrefetchCount, greaterThan(0));
    expect(find.textContaining('画质 full'), findsWidgets);

    await click(t, 'playback-perf-hud-rate-2');
    expect(s.shuttleRate, 2);
    expect(s.playbackPreviewQuality, isNot(AdaptivePreviewQuality.full));
    expect(s.playbackDroppedStreak, greaterThan(0));
    expect(s.playbackPrefetchCount, greaterThan(0));
    expect(
      find.textContaining('画质 ${s.playbackPreviewQuality.wireName}'),
      findsWidgets,
    );

    await click(t, 'playback-perf-hud-fps-60');
    expect(s.previewTargetFps, 60);
    expect(find.textContaining('目标 60 FPS'), findsOneWidget);

    await click(t, 'playback-perf-hud-rate-0');
    expect(s.shuttleRate, 0);
    expect(s.playbackPreviewQuality, AdaptivePreviewQuality.full);
    expect(find.textContaining('画质 full'), findsWidgets);
  });

  testWidgets('11.05 hardware codec + color match + caption QA assembly', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p11-hw-codec-plan')), findsOneWidget);
    await click(t, 'p11-hw-codec-plan');
    expect(s.professional.hardwareCodecPlan, isNotNull);
    expect(s.professional.hardwareCodecPlan!.encoder, 'h264_nvenc');
    expect(s.professional.hardwareCodecPlan!.isHardware, isTrue);
    expect(s.professional.hardwareCodecPlan!.usedFallback, isFalse);
    expect(s.professional.hardwareCodecNote, contains('encoder=h264_nvenc'));
    expect(s.professional.hardwareCodecNote, contains('usedFallback=false'));

    await click(t, 'p11-hw-codec-prefer-sw');
    expect(s.professional.preferHardwareEncoder, isFalse);
    expect(s.professional.hardwareCodecPlan!.encoder, 'libx264');
    expect(s.professional.hardwareCodecPlan!.usedFallback, isTrue);
    expect(s.professional.hardwareCodecNote, contains('usedFallback=true'));
    expect(s.professional.hardwareCodecNote, contains('已回退到软件编码器 libx264'));
    expect(
      s.professional.hardwareCodecNote,
      contains('fell back to software encoder libx264'),
    );

    await t.tap(find.text('关闭'));
    await t.pumpAndSettle();

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p11-color-cst-title')), findsOneWidget);
    await click(t, 'p11-color-cst-rec2020Hlg');
    expect(s.professional.colorTransformId, 'rec2020Hlg');
    expect(s.professional.colorTransformNote, contains('hdrToneMap=true'));
    expect(
      s.professional.colorTransformNote,
      contains('gamutCompression=true'),
    );

    await click(t, 'p11-color-match-strength-0');
    expect(s.professional.colorMatchStrength, 0);
    expect(s.professional.colorMatchResult, isNotNull);
    expect(s.professional.colorMatchResult!.isIdentity, isTrue);
    expect(s.professional.colorMatchNote, contains('strength=0'));
    expect(s.professional.colorMatchNote, contains('sat=1.000'));

    await click(t, 'p11-color-cst-rec709');
    await click(t, 'p11-color-match-strength-100');
    expect(s.professional.colorMatchStrength, 1);
    expect(s.professional.colorMatchResult!.isIdentity, isFalse);
    expect(s.professional.colorMatchNote, contains('strength=1'));
    expect(s.professional.colorMatchNote, contains('lift='));
    expect(s.professional.colorMatchNote, contains('gamma='));
    expect(s.professional.colorMatchNote, contains('gain='));

    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p11-caption-qa-title')), findsOneWidget);
    await click(t, 'p11-caption-qa-preset-youtube');
    await click(t, 'p11-caption-qa-inspect');
    expect(s.professional.captionQaPresetId, 'youtube');
    expect(s.professional.captionQaReport, isNotNull);
    expect(s.professional.captionQaReport!.errorCount, greaterThan(0));
    expect(s.professional.captionQaNote, contains('preset=youtube'));
    expect(s.professional.captionQaNote, contains('errors='));

    await click(t, 'p11-caption-qa-autofix');
    expect(s.professional.captionAutoFixResult, isNotNull);
    expect(s.professional.captionAutoFixResult!.changes, isNotEmpty);
    expect(
      s.professional.captionAutoFixResult!.skippedUserEditedCount,
      greaterThan(0),
    );
    expect(s.professional.captionQaNote, contains('skippedUserEdited='));
    expect(s.professional.captionQaNote, contains('fixed='));
  });
}
