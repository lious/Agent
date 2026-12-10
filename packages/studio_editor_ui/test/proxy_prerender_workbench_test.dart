import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;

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

void main() {
  testWidgets('prefer-proxy switch + prerender status bar', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('prefer-proxy-preview-toggle')), findsOneWidget);
    expect(find.byKey(const Key('prefer-proxy-playback-source')), findsOneWidget);
    expect(find.textContaining('导出始终高分母版'), findsWidgets);
    expect(find.byKey(const Key('smart-prerender-status-bar')), findsOneWidget);

    await t.tap(find.byKey(const Key('prefer-proxy-preview-toggle')));
    await t.pumpAndSettle();
    expect(s.preferProxyForEdit, isFalse);

    await t.tap(find.byKey(const Key('smart-prerender-seed-demo')));
    await t.pumpAndSettle();
    expect(s.preRenderValidCount, 1);
    expect(s.preRenderStaleCount, 1);
    expect(find.byKey(const Key('smart-prerender-valid-count')), findsOneWidget);
    expect(find.byKey(const Key('smart-prerender-stale-count')), findsOneWidget);

    await t.tap(find.byKey(const Key('smart-prerender-run-dirty')));
    await t.pumpAndSettle();
    expect(s.preRenderStaleCount, 0);
    expect(s.preRenderValidCount, 2);
    expect(s.proxyPrerenderNote, contains('诚实'));

    await t.tap(find.byKey(const Key('high-res-proxy-generate')));
    await t.pumpAndSettle();
    expect(s.lastHighResProxyPlan?.tier.name, 'proxy720p');
    expect(s.lastHighResProxyPlan?.outputWidth, 1280);
    expect(s.lastHighResProxyPlan?.outputHeight, 720);
    expect(s.exportMasterPath(), 'master://demo-4k');
  });

  test('generateDemoHighResProxy uses probed media-bin size and skips short side <= 720', () async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(
      MediaBinEntry(
        source: MediaCacheSource(
          assetId: 'clip-small',
          sourceHash: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          uri: '/tmp/small-480.mp4',
          durationUs: 1000000,
        ),
        name: 'small',
        type: MediaBinType.video,
      ),
    );
    s.demoProxyDimensionProbe = (path) async {
      expect(path, '/tmp/small-480.mp4');
      return (width: 854, height: 480);
    };
    await s.generateDemoHighResProxy();
    expect(s.lastHighResProxyPlan, isNull);
    expect(s.proxyPrerenderNote, contains('源短边不大于 720'));
  });

  test('generateDemoHighResProxy skips proxy720p when source short side <= 720', () async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.demoProxySourceWidth = 1280;
    s.demoProxySourceHeight = 720;
    await s.generateDemoHighResProxy();
    expect(s.lastHighResProxyPlan, isNull);
    expect(s.proxyPrerenderNote, contains('源短边不大于 720'));
  });
}
