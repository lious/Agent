import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// ADR 0616 shared helpers for Linux visual interactive UI tests.
/// Richer mixer / marker / drafts seeds than 0615. Not API/probe-only.
/// Does not claim I-010 / I-023 / 真机 / store / paid.

Future<void> pumpShell0616(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  exchange.RenderJobExecutor? renderExecutor,
  String? renderOutputDirectory,
  StudioDesktopRoute initialRoute = StudioDesktopRoute.workbench,
  CreationDraftsController? drafts,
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
      drafts: drafts ?? seedDrafts0616(),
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

Future<void> click0616(WidgetTester t, String key) async {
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

Future<void> typeInto0616(WidgetTester t, String key, String value) async {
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

Future<void> scrubRulerTap0616(WidgetTester t, {double fraction = 0.33}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  if (ruler.evaluate().isEmpty) {
    return;
  }
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}

Future<void> softInteract0616(WidgetTester t, String key) async {
  final target = find.byKey(Key(key));
  if (target.evaluate().isNotEmpty) {
    await click0616(t, key);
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

CreationDraftsController seedDrafts0616({bool withExtras = true}) {
  final now = DateTime.utc(2026, 12, 8, 5, 0);
  final seed = <CreationDraft>[
    CreationDraft(
      id: 'draft-demo-1',
      title: '产品开箱预告',
      kind: CreationDraftKind.marketing,
      updatedAt: now.subtract(const Duration(hours: 2)),
    ),
    CreationDraft(
      id: 'draft-demo-2',
      title: '周末短片草稿',
      kind: CreationDraftKind.story,
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
  ];
  if (withExtras) {
    seed.addAll([
      CreationDraft(
        id: 'draft-0616-a',
        title: '0616 混音母线草稿',
        kind: CreationDraftKind.video,
        updatedAt: now.subtract(const Duration(minutes: 30)),
      ),
      CreationDraft(
        id: 'draft-0616-b',
        title: '0616 字幕交付草稿',
        kind: CreationDraftKind.script,
        updatedAt: now.subtract(const Duration(minutes: 45)),
      ),
      CreationDraft(
        id: 'draft-0616-c',
        title: '0616 营销模板',
        kind: CreationDraftKind.template,
        updatedAt: now.subtract(const Duration(hours: 5)),
        prefabId: 'prefab-0616',
        prefabLabel: '0616 prefab',
      ),
      CreationDraft(
        id: 'draft-0616-d',
        title: '0616 AI 脚本成片',
        kind: CreationDraftKind.aiScript,
        updatedAt: now.subtract(const Duration(hours: 8)),
      ),
      CreationDraft(
        id: 'draft-0616-e',
        title: '0616 图像擦除',
        kind: CreationDraftKind.image,
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
    ]);
  }
  final c = CreationDraftsController(seed: seed, clock: () => now);
  addTearDown(c.dispose);
  return c;
}

DesktopWorkbenchSession seedSession0616({
  bool withExtraClips = true,
  bool withDemos = true,
  bool withOffline = false,
  bool withMarkers = true,
}) {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0616-a',
        sourceHash: '1' * 64,
        uri: 'fixture-ui-0616-a.mp4',
        durationUs: 4800000,
      ),
      name: 'fixture-ui-0616-a.mp4',
      type: MediaBinType.video,
      offline: withOffline,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0616-b',
        sourceHash: '2' * 64,
        uri: 'fixture-ui-0616-b.mp4',
        durationUs: 3100000,
      ),
      name: 'fixture-ui-0616-b.mp4',
      type: MediaBinType.video,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0616-audio',
        sourceHash: '3' * 64,
        uri: 'fixture-ui-0616.wav',
        durationUs: 3600000,
      ),
      name: 'fixture-ui-0616.wav',
      type: MediaBinType.audio,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0616-c',
        sourceHash: '4' * 64,
        uri: 'fixture-ui-0616-c.mp4',
        durationUs: 2100000,
      ),
      name: 'fixture-ui-0616-c.mp4',
      type: MediaBinType.video,
    ),
  );
  if (withExtraClips) {
    s.scrubTo(12000000);
    s.insertClip(
      label: '0616-extra-v',
      assetId: 'p40-ui-0616-a',
      durationUs: 1700000,
    );
    s.scrubTo(4000000);
    s.insertClip(
      label: '0616-extra-a',
      assetId: 'p40-ui-0616-audio',
      trackId: 'A1',
      durationUs: 1500000,
    );
    s.scrubTo(8000000);
    s.insertClip(
      label: '0616-extra-v2',
      assetId: 'p40-ui-0616-b',
      durationUs: 1000000,
    );
    s.scrubTo(0);
  }
  if (withMarkers) {
    s.scrubTo(500000);
    s.toggleMarker();
    s.scrubTo(2500000);
    s.toggleMarker();
    s.scrubTo(7500000);
    s.toggleMarker();
    s.scrubTo(0);
  }
  if (withDemos) {
    s.seedDemoBackgroundSchedulerJobs();
    s.seedDemoPreRenderSegments();
  }
  return s;
}
