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
  testWidgets('15.05 sidechain auto-ducking planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p15-duck-title')), findsOneWidget);

    await click(t, 'p15-duck-compile');
    expect(s.professional.autoDuckPresetId, 'podcast_dialogue');
    expect(s.professional.autoDuckPlan, isNotNull);
    expect(s.professional.autoDuckAudit, isNotNull);
    final plan = s.professional.autoDuckPlan!;
    final audit = s.professional.autoDuckAudit!;
    expect(plan.spec.presetId, 'podcast_dialogue');
    expect(plan.spec.duckAmountDb, 12.0);
    expect(plan.sidechainFilterGraph, contains('sidechaincompress'));
    expect(plan.sidechainFilterGraph, contains('apad=pad_dur=1.0'));
    expect(plan.volumeFilterGraph, contains('volume='));
    expect(audit.status, audio.DialogueMusicBalanceStatus.pass);
    expect(audit.duckingHeadroomDb, closeTo(12.0, 1e-9));
    expect(find.byKey(const Key('p15-duck-graph')), findsOneWidget);
    expect(find.byKey(const Key('p15-duck-audit')), findsOneWidget);
    expect(s.professional.autoDuckNote, contains('preset=podcast_dialogue'));
    expect(s.professional.autoDuckNote, contains('status=pass'));

    await click(t, 'p15-duck-preset-aggressive_broadcast');
    expect(s.professional.autoDuckPresetId, 'aggressive_broadcast');
    expect(s.professional.autoDuckPlan!.spec.duckAmountDb, 18.0);
    expect(s.professional.autoDuckAudit!.duckingHeadroomDb, closeTo(18.0, 1e-9));
    expect(s.professional.autoDuckAudit!.status, audio.DialogueMusicBalanceStatus.pass);
    expect(s.professional.autoDuckNote, contains('广播强压'));

    await click(t, 'p15-duck-preset-cinematic_subtle');
    expect(s.professional.autoDuckPlan!.spec.duckAmountDb, 4.0);
    expect(s.professional.autoDuckAudit!.duckingHeadroomDb, closeTo(4.0, 1e-9));
  });

  testWidgets('15.05 film grain and optical look pipeline assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p15-look-title')), findsOneWidget);

    await click(t, 'p15-look-preview');
    expect(s.professional.filmLookPresetId, 'kodak_2383_print');
    expect(s.professional.filmLookPipeline, isNotNull);
    expect(s.professional.filmLookSample, isNotNull);
    expect(s.professional.filmLookUniformCount, greaterThan(10));
    expect(s.professional.filmLookPipeline!.presetId, 'kodak_2383_print');
    expect(find.byKey(const Key('p15-look-uniforms')), findsOneWidget);
    expect(find.byKey(const Key('p15-look-sample')), findsOneWidget);
    expect(s.professional.filmLookNote, contains('柯达 2383'));
    final colorSample = s.professional.filmLookSample!;

    await click(t, 'p15-look-preset-monochrome_noir_400');
    expect(s.professional.filmLookPresetId, 'monochrome_noir_400');
    expect(s.professional.filmLookPipeline!.monochromeMix, 1.0);
    final mono = s.professional.filmLookSample!;
    expect(mono.r, closeTo(mono.g, 1e-9));
    expect(mono.g, closeTo(mono.b, 1e-9));
    expect(
      (colorSample.r - colorSample.g).abs(),
      greaterThan(0.01),
    );
    expect(s.professional.filmLookNote, contains('黑白黑色电影'));

    await click(t, 'p15-look-preset-anamorphic_neon_bloom');
    expect(s.professional.filmLookPresetId, 'anamorphic_neon_bloom');
    expect(
      s.professional.filmLookPipeline!.halationBloom.bloomStrength,
      greaterThan(0),
    );
  });

  testWidgets('15.05 3D camera path and transition shader assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p15-cam-title')), findsOneWidget);

    await click(t, 'p15-cam-evaluate');
    expect(s.professional.cameraProgress, 0.5);
    expect(s.professional.cameraEvaluation, isNotNull);
    expect(s.professional.transitionUniforms, isNotNull);
    final mid = s.professional.cameraEvaluation!;
    expect(mid.timeMs, closeTo(1000, 1e-9));
    expect(mid.x, inInclusiveRange(0.0, 2.0));
    expect(mid.yawDeg, inInclusiveRange(0.0, 30.0));
    expect(mid.shutter.shutterAngleDeg, closeTo(180, 1e-9));
    expect(s.professional.transitionPresetId, 'whip_pan_blur');
    expect(s.professional.transitionUniforms!.presetId, 'whip_pan_blur');
    expect(s.professional.transitionUniforms!.uniforms, contains('u_mix'));
    expect(s.professional.transitionUniforms!.progress, closeTo(0.5, 1e-9));
    expect(find.byKey(const Key('p15-cam-pose')), findsOneWidget);
    expect(find.byKey(const Key('p15-cam-uniforms')), findsOneWidget);
    expect(s.professional.cameraNote, contains('甩镜模糊'));

    await click(t, 'p15-cam-progress-100');
    final end = s.professional.cameraEvaluation!;
    expect(end.timeMs, closeTo(2000, 1e-9));
    expect(end.x, closeTo(2.0, 1e-9));
    expect(end.yawDeg, closeTo(30.0, 1e-9));

    await click(t, 'p15-cam-progress-0');
    final start = s.professional.cameraEvaluation!;
    expect(start.x, closeTo(0.0, 1e-9));
    expect(start.yawDeg, closeTo(0.0, 1e-9));
    expect(start.motionBlurIntensity, closeTo(0.0, 1e-9));

    await click(t, 'p15-cam-transition-glitch_rgb_split');
    expect(s.professional.transitionPresetId, 'glitch_rgb_split');
    expect(s.professional.transitionUniforms!.presetId, 'glitch_rgb_split');
    expect(
      s.professional.transitionUniforms!.uniforms['u_rgb_offset']!,
      greaterThan(0),
    );
    expect(s.professional.cameraNote, contains('故障 RGB 分离'));

    final midMix = s.professional.transitionUniforms!.uniforms['u_mix']!;
    await click(t, 'p15-cam-tprogress-0');
    expect(s.professional.transitionProgress, 0);
    expect(
      s.professional.transitionUniforms!.uniforms['u_mix']!,
      closeTo(0.0, 1e-9),
    );
    await click(t, 'p15-cam-tprogress-100');
    expect(s.professional.transitionProgress, 1);
    expect(
      s.professional.transitionUniforms!.uniforms['u_mix']!,
      closeTo(1.0, 1e-9),
    );
    expect(midMix, inInclusiveRange(0.0, 1.0));
  });

  testWidgets('15.05 multi-locale subtitle and glossary assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p15-sub-title')), findsOneWidget);

    await click(t, 'p15-sub-seed');
    expect(s.professional.subtitleTracks, hasLength(3));
    expect(s.professional.subtitleLocaleId, 'zh-Hans');
    expect(s.professional.subtitleSelectedTrack, isNotNull);
    expect(s.professional.subtitleSelectedTrack!.locale, 'zh-Hans');
    expect(s.professional.subtitleSelectedTrack!.isRtl, isFalse);
    expect(s.professional.subtitleGlossary, isNotNull);
    expect(find.byKey(const Key('p15-sub-track')), findsOneWidget);
    expect(s.professional.subtitleNote, contains('action=seed'));

    await click(t, 'p15-sub-glossary');
    expect(s.professional.subtitleViolations, isNotEmpty);
    expect(
      s.professional.subtitleViolations.any(
        (hit) => hit.cueId == 'cue-pack' && hit.sourceTerm == 'Studio',
      ),
      isTrue,
    );
    expect(find.byKey(const Key('p15-sub-glossary-badge')), findsOneWidget);

    await click(t, 'p15-sub-audit');
    expect(s.professional.subtitleAudit, isNotNull);
    expect(s.professional.subtitleAudit!.passed, isTrue);
    expect(find.byKey(const Key('p15-sub-audit-badge')), findsOneWidget);

    await click(t, 'p15-sub-locale-ar-SA');
    expect(s.professional.subtitleLocaleId, 'ar-SA');
    expect(s.professional.subtitleSelectedTrack!.locale, 'ar-SA');
    expect(s.professional.subtitleSelectedTrack!.isRtl, isTrue);

    await click(t, 'p15-sub-locale-zh-Hans');
    await click(t, 'p15-sub-export-srt');
    expect(s.professional.subtitleExportKind, 'srt');
    expect(s.professional.subtitleExport, isNotNull);
    expect(s.professional.subtitleExport!.files.keys, contains('zh-Hans.srt'));
    expect(s.professional.subtitleExportPreview, contains('欢迎来到工作室。'));
    expect(find.byKey(const Key('p15-sub-export')), findsOneWidget);

    await click(t, 'p15-sub-export-vtt');
    expect(s.professional.subtitleExportKind, 'vtt');
    expect(s.professional.subtitleExport!.files.keys, contains('zh-Hans.vtt'));
    expect(s.professional.subtitleExportPreview, contains('WEBVTT'));

    await click(t, 'p15-sub-export-ass');
    expect(s.professional.subtitleExportKind, 'ass');
    expect(s.professional.subtitleExport!.files.keys, contains('zh-Hans.ass'));
    expect(s.professional.subtitleExportPreview, contains('[Script Info]'));
  });
}
