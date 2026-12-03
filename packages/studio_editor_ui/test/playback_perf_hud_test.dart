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
  testWidgets('playback perf HUD mounts and switches J-K-L rates', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('playback-perf-hud-strip')), findsOneWidget);
    expect(find.byKey(const Key('playback-perf-hud-fps')), findsOneWidget);
    expect(find.textContaining('目标 30 FPS'), findsOneWidget);
    expect(find.byKey(const Key('playback-perf-hud-source')), findsOneWidget);
    expect(find.textContaining('原始母版'), findsWidgets);

    await click(t, 'smart-prerender-seed-demo');
    expect(
      find.byKey(const Key('playback-perf-hud-prerender')),
      findsOneWidget,
    );
    expect(find.textContaining('绿 1/2'), findsOneWidget);

    expect(find.byKey(const Key('playback-perf-hud-quality')), findsOneWidget);
    expect(find.byKey(const Key('playback-perf-hud-prefetch')), findsOneWidget);
    expect(s.playbackPreviewQuality, AdaptivePreviewQuality.full);

    await click(t, 'playback-perf-hud-rate-2');
    expect(s.shuttleRate, 2);
    expect(s.isPlaying, isTrue);
    expect(s.shuttleRateHudLabel, '2x');
    expect(s.playbackPreviewQuality, isNot(AdaptivePreviewQuality.full));
    expect(s.playbackPrefetchCount, greaterThan(0));

    await click(t, 'playback-perf-hud-fps-24');
    expect(s.previewTargetFps, 24);

    await click(t, 'playback-perf-hud-rate--2');
    expect(s.shuttleRate, -2);
    expect(s.shuttleRateHudLabel, '-2x');

    await click(t, 'playback-perf-hud-rate-0');
    expect(s.shuttleRate, 0);
    expect(s.isPlaying, isFalse);
    expect(s.shuttleRateHudLabel, '暂停');
    expect(s.playbackPreviewQuality, AdaptivePreviewQuality.full);
    expect(
      find.byKey(const Key('playback-perf-hud-rate-status')),
      findsOneWidget,
    );
    expect(find.textContaining('当前：暂停'), findsOneWidget);

    await click(t, 'p10-bg-scheduler-seed');
    expect(
      find.byKey(const Key('playback-perf-hud-scheduler')),
      findsOneWidget,
    );
    expect(find.textContaining('调度：'), findsWidgets);
  });
}
