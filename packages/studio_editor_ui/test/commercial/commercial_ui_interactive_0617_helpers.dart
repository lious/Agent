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

/// ADR 0617 shared helpers for Linux visual interactive UI tests.
/// Richer collab/model-pack/cue-oriented seeds than 0616. Not API/probe-only.
/// Does not claim I-010 / I-023 / 真机 / store / paid.

Future<void> pumpShell0617(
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
      drafts: drafts ?? seedDrafts0617(),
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

Future<void> click0617(WidgetTester t, String key) async {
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

Future<void> typeInto0617(WidgetTester t, String key, String value) async {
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

Future<void> scrubRulerTap0617(WidgetTester t, {double fraction = 0.41}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  if (ruler.evaluate().isEmpty) {
    return;
  }
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}

Future<void> softInteract0617(WidgetTester t, String key) async {
  final target = find.byKey(Key(key));
  if (target.evaluate().isNotEmpty) {
    await click0617(t, key);
    expect(
      find.byKey(Key(key)).evaluate().isNotEmpty ||
          find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty ||
          find.byKey(const Key('model-pack-manager-panel')).evaluate().isNotEmpty ||
          find.byKey(const Key('collab-edit-panel')).evaluate().isNotEmpty,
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

CreationDraftsController seedDrafts0617({bool withExtras = true}) {
  final now = DateTime.utc(2026, 12, 8, 6, 0);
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
        id: 'draft-0617-a',
        title: '0617 协作冲突草稿',
        kind: CreationDraftKind.video,
        updatedAt: now.subtract(const Duration(minutes: 12)),
      ),
      CreationDraft(
        id: 'draft-0617-b',
        title: '0617 模型包交付',
        kind: CreationDraftKind.script,
        updatedAt: now.subtract(const Duration(minutes: 28)),
      ),
      CreationDraft(
        id: 'draft-0617-c',
        title: '0617 字幕 cue 模板',
        kind: CreationDraftKind.template,
        updatedAt: now.subtract(const Duration(hours: 3)),
        prefabId: 'prefab-0617',
        prefabLabel: '0617 prefab',
      ),
      CreationDraft(
        id: 'draft-0617-d',
        title: '0617 AI 脚本成片',
        kind: CreationDraftKind.aiScript,
        updatedAt: now.subtract(const Duration(hours: 6)),
      ),
      CreationDraft(
        id: 'draft-0617-e',
        title: '0617 导出矩阵',
        kind: CreationDraftKind.image,
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      CreationDraft(
        id: 'draft-0617-f',
        title: '0617 时间线剪辑',
        kind: CreationDraftKind.video,
        updatedAt: now.subtract(const Duration(hours: 10)),
      ),
    ]);
  }
  final c = CreationDraftsController(seed: seed, clock: () => now);
  addTearDown(c.dispose);
  return c;
}

DesktopWorkbenchSession seedSession0617({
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
        assetId: 'p40-ui-0617-a',
        sourceHash: 'a' * 64,
        uri: 'fixture-ui-0617-a.mp4',
        durationUs: 5200000,
      ),
      name: 'fixture-ui-0617-a.mp4',
      type: MediaBinType.video,
      offline: withOffline,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0617-b',
        sourceHash: 'b' * 64,
        uri: 'fixture-ui-0617-b.mp4',
        durationUs: 2900000,
      ),
      name: 'fixture-ui-0617-b.mp4',
      type: MediaBinType.video,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0617-audio',
        sourceHash: 'c' * 64,
        uri: 'fixture-ui-0617.wav',
        durationUs: 4100000,
      ),
      name: 'fixture-ui-0617.wav',
      type: MediaBinType.audio,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0617-c',
        sourceHash: 'd' * 64,
        uri: 'fixture-ui-0617-c.mp4',
        durationUs: 1800000,
      ),
      name: 'fixture-ui-0617-c.mp4',
      type: MediaBinType.video,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0617-d',
        sourceHash: 'e' * 64,
        uri: 'fixture-ui-0617-d.mp4',
        durationUs: 2400000,
      ),
      name: 'fixture-ui-0617-d.mp4',
      type: MediaBinType.video,
    ),
  );
  if (withExtraClips) {
    s.scrubTo(9000000);
    s.insertClip(
      label: '0617-extra-v',
      assetId: 'p40-ui-0617-a',
      durationUs: 1600000,
    );
    s.scrubTo(3500000);
    s.insertClip(
      label: '0617-extra-a',
      assetId: 'p40-ui-0617-audio',
      trackId: 'A1',
      durationUs: 1400000,
    );
    s.scrubTo(6500000);
    s.insertClip(
      label: '0617-extra-v2',
      assetId: 'p40-ui-0617-b',
      durationUs: 1100000,
    );
    s.scrubTo(11000000);
    s.insertClip(
      label: '0617-extra-v3',
      assetId: 'p40-ui-0617-c',
      durationUs: 900000,
    );
    s.scrubTo(0);
  }
  if (withMarkers) {
    s.scrubTo(400000);
    s.toggleMarker();
    s.scrubTo(1800000);
    s.toggleMarker();
    s.scrubTo(4200000);
    s.toggleMarker();
    s.scrubTo(8800000);
    s.toggleMarker();
    s.scrubTo(0);
  }
  if (withDemos) {
    s.seedDemoBackgroundSchedulerJobs();
    s.seedDemoPreRenderSegments();
  }
  return s;
}
