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

final class _FakePortraitMatter implements motion.LocalPortraitMatter {
  @override
  String get runnerId => 'studio.local_matting.fake.v1';
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get availabilityNote => 'fake portrait matter';

  @override
  Future<motion.PortraitMatteResult> matte(
    motion.PortraitMatteRequest request,
  ) async =>
      motion.PortraitMatteResult(
        available: true,
        status: motion.PortraitMatteStatus.available,
        runnerId: runnerId,
        modelId: 'opencv-zoo/human_segmentation_pphumanseg_2023mar',
        modelLicense: 'Apache-2.0',
        backend: 'onnxruntime',
        performsModelInference: true,
        frameCount: 1,
        meanForegroundRatio: 0.277,
        featherRadius: request.featherRadius,
        backgroundReplacement: request.background,
        outputRef: 'mem://fake-composite',
        mediaRef: request.mediaRef,
        honestyNote: motion.PortraitMatteResult.defaultHonesty,
        message: 'ok',
      );
}

final class _FakeVoiceEnhancer implements audio.LocalVoiceEnhancer {
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get engineId => 'ffmpeg-arnndn-xiph-rnnoise-std';
  @override
  String get capabilityNote => 'fake voice enhance';

  @override
  Future<audio.VoiceEnhanceResult> enhance(
    audio.VoiceEnhanceRequest request,
  ) async =>
      audio.VoiceEnhanceResult(
        ok: true,
        engineId: engineId,
        performsModelInference: true,
        noiseFloorReductionDb: 25.2,
        sampleRate: 48000,
        durationSec: 1.0,
        channels: 1,
        preset: request.preset,
        outputPath: request.outputPath,
        modelId: 'std',
      );
}

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  motion.LocalPortraitMatter? matting,
  audio.LocalVoiceEnhancer? voice,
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
      portraitMatter: matting ?? const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: voice ?? const audio.UnavailableLocalVoiceEnhancer(),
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
  testWidgets('8.05 unavailable matting/voice show honest notes', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s, kind: StudioPlatformUxKind.webDesktop);
    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p8-matting-run')), findsOneWidget);
    await click(t, 'p8-matting-run');
    expect(s.professional.mattingNote, isNotNull);
    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p8-voice-run')), findsOneWidget);
    await click(t, 'p8-voice-run');
    expect(s.professional.voiceEnhanceNote, isNotNull);
  });

  testWidgets('8.05 fake matting + voice drive workbench notes', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.set('visionMediaPath', '/tmp/fake-portrait.mp4');
    s.professional.set('asrMediaPath', '/tmp/fake-voice.wav');
    await pumpShell(
      t,
      s,
      matting: _FakePortraitMatter(),
      voice: _FakeVoiceEnhancer(),
    );
    await click(t, 'pro-tab-动效');
    await click(t, 'p8-matting-mode-gaussianBlur');
    await click(t, 'p8-matting-run');
    expect(s.professional.mattingResult?.available, isTrue);
    expect(s.professional.mattingNote, contains('performsModelInference=true'));

    await click(t, 'pro-tab-混音');
    await click(t, 'p8-voice-preset-strong_denoise');
    await click(t, 'p8-voice-run');
    expect(s.professional.voiceEnhanceResult?.ok, isTrue);
    expect(s.professional.voiceEnhanceNote, contains('noiseFloorReductionDb='));
  });

  testWidgets('8.05 caption AI post-process + settings download/offload', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s, kind: StudioPlatformUxKind.webDesktop);
    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p8-caption-ai-run')), findsOneWidget);
    await click(t, 'p8-caption-ai-run');
    expect(find.byKey(const Key('p8-caption-ai-note')), findsOneWidget);
    expect(s.professional.captionAiNote, contains('protectedSkipped='));

    await click(t, 'workbench-settings');
    expect(find.byKey(const Key('p8-model-download-plan')), findsOneWidget);
    expect(find.byKey(const Key('p8-model-offload-lease')), findsOneWidget);
    await click(t, 'p7-model-runtime-simulate-peer');
    expect(find.textContaining('peer.linux.demo'), findsWidgets);
  });
}
