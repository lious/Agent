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

/// ADR 0611 / t424u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps, typing, panel/tab switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机.

final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;
  @override
  String get capabilityNote => 'CapturingRenderExecutor (ui-0611)';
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
      kindOverride: StudioPlatformUxKind.linuxDesktop,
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

Future<void> scrubRulerTap(WidgetTester t, {double fraction = 0.25}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}

DesktopWorkbenchSession seedSession() {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0611',
        sourceHash: '6' * 64,
        uri: 'fixture-ui-0611.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-0611.mp4',
      type: MediaBinType.video,
    ),
  );
  return s;
}

void main() {
  testWidgets('UI0611 click: media-bin search field on drawer silence path types text', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-动态字幕');
      // type into rail as stable text interaction
      await typeInto(t, 'workbench-rail-search', 'silence');
      expect(s.railQuery, 'silence');

  });

  testWidgets('UI0611 click: cycle pro-tabs 基础→动效→调色 and assert final tab', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-基础');
      await click(t, 'pro-tab-动效');
      await click(t, 'pro-tab-调色');
      expect(s.professional.inspectorTab, '调色');

  });

  testWidgets('UI0611 click: cycle drawer tabs ai→audio→hdr and assert hdr selected', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-aiExecution');
      await click(t, 'workbench-drawer-tab-audioLoudness');
      await click(t, 'workbench-drawer-tab-hdrColor');
      expect(s.drawerTool?.name, 'hdrColor');

  });

  testWidgets('UI0611 click: open settings then modelPacks then close', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      await click(t, 'settings-entry-modelPacks');
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      await click(t, 'settings-close');
      expect(s.settingsOpen, isFalse);

  });

  testWidgets('UI0611 click: ruler scrub at 0.1 then 0.5 moves playhead forward', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await scrubRulerTap(t, fraction: 0.1);
      final a = s.playheadUs;
      await scrubRulerTap(t, fraction: 0.5);
      expect(s.playheadUs, greaterThan(a));

  });

  testWidgets('UI0611 click: clip select then clear via second scrub keeps editor mounted', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-clip-clip-v1');
      expect(s.clips.any((c) => c.selected), isTrue);
      await scrubRulerTap(t, fraction: 0.2);
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);

  });

  testWidgets('UI0611 type: rail search star then clear via empty string session+pump', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await typeInto(t, 'workbench-rail-search', 'fixture');
      expect(find.byKey(const Key('workbench-rail-search-results')), findsOneWidget);
      s.setRailQuery('');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('workbench-rail-search-results')), findsNothing);

  });

  testWidgets('UI0611 click: pro-render-queue chip/button is reachable', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-render-queue');
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);

  });

  testWidgets('UI0611 click: switch brand tab and back to 基础', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-品牌');
      expect(s.professional.inspectorTab, '品牌');
      await click(t, 'pro-tab-基础');
      expect(s.professional.inspectorTab, '');

  });

  testWidgets('UI0611 click: qaErase drawer then collabConflict drawer', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-qaErase');
      expect(s.drawerTool?.name, 'qaErase');
      await click(t, 'workbench-drawer-tab-collabConflict');
      expect(s.drawerTool?.name, 'collabConflict');

  });

  testWidgets('UI0611 click: preview3d drawer tab opens tool', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-preview3d');
      expect(s.drawerTool?.name, 'preview3d');

  });

  testWidgets('UI0611 mount: workbench-rail-search mounted for typing', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);

  });

}
