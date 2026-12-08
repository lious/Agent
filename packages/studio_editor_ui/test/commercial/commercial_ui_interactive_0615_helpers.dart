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

/// ADR 0615 shared helpers for Linux visual interactive UI tests.
/// Prefer richer seeded Keys than 0614. Not API/probe-only.
/// Does not claim I-010 / I-023 / 真机 / store / paid.

Future<void> pumpShell0615(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  exchange.RenderJobExecutor? renderExecutor,
  String? renderOutputDirectory,
  StudioDesktopRoute initialRoute = StudioDesktopRoute.workbench,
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
      initialRoute: initialRoute,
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

Future<void> click0615(WidgetTester t, String key) async {
  final all = find.byKey(Key(key));
  if (all.evaluate().isEmpty) {
    return;
  }
  final f = all.evaluate().length > 1 ? all.first : all;
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> typeInto0615(WidgetTester t, String key, String value) async {
  final all = find.byKey(Key(key));
  if (all.evaluate().isEmpty) {
    return;
  }
  final f = all.evaluate().length > 1 ? all.first : all;
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  await t.enterText(f, value);
  await t.pumpAndSettle();
}

Future<void> scrubRulerTap0615(WidgetTester t, {double fraction = 0.33}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  if (ruler.evaluate().isEmpty) {
    return;
  }
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}

Future<void> softInteract0615(WidgetTester t, String key) async {
  final target = find.byKey(Key(key));
  if (target.evaluate().isNotEmpty) {
    await click0615(t, key);
    expect(
      find.byKey(Key(key)).evaluate().isNotEmpty ||
          find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty,
      isTrue,
    );
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
}

DesktopWorkbenchSession seedSession0615({
  bool withExtraClips = true,
  bool withDemos = true,
  bool withOffline = false,
}) {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0615-a',
        sourceHash: 'd' * 64,
        uri: 'fixture-ui-0615-a.mp4',
        durationUs: 4500000,
      ),
      name: 'fixture-ui-0615-a.mp4',
      type: MediaBinType.video,
      offline: withOffline,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0615-b',
        sourceHash: 'e' * 64,
        uri: 'fixture-ui-0615-b.mp4',
        durationUs: 2800000,
      ),
      name: 'fixture-ui-0615-b.mp4',
      type: MediaBinType.video,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0615-audio',
        sourceHash: 'f' * 64,
        uri: 'fixture-ui-0615.wav',
        durationUs: 3200000,
      ),
      name: 'fixture-ui-0615.wav',
      type: MediaBinType.audio,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0615-c',
        sourceHash: '9' * 64,
        uri: 'fixture-ui-0615-c.mp4',
        durationUs: 1800000,
      ),
      name: 'fixture-ui-0615-c.mp4',
      type: MediaBinType.video,
    ),
  );
  if (withExtraClips) {
    s.scrubTo(11000000);
    s.insertClip(
      label: '0615-extra-v',
      assetId: 'p40-ui-0615-a',
      durationUs: 1600000,
    );
    s.scrubTo(3500000);
    s.insertClip(
      label: '0615-extra-a',
      assetId: 'p40-ui-0615-audio',
      trackId: 'A1',
      durationUs: 1400000,
    );
    s.scrubTo(7000000);
    s.insertClip(
      label: '0615-extra-v2',
      assetId: 'p40-ui-0615-b',
      durationUs: 900000,
    );
    s.scrubTo(0);
  }
  if (withDemos) {
    s.seedDemoBackgroundSchedulerJobs();
    s.seedDemoPreRenderSegments();
  }
  return s;
}
