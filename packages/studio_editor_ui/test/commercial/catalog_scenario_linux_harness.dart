import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// ADR 0619 — Linux reference adapter harness for catalog scenarioIds.
/// Loads/implements full-chain pilots against
/// `tools/3platform/phase40-interactive-scenario-catalog.json`.
/// Does not credit softInteract / Key-tap-only. Not I-010 / I-023 / 真机.

Future<void> catalogPumpWorkbench(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  CreationDraftsController? drafts,
  StudioDesktopRoute route = StudioDesktopRoute.workbench,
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
      drafts: drafts,
      initialWidth: size.width,
      initialRoute: route,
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

Future<void> catalogClick(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> catalogTypeInto(WidgetTester t, String key, String value) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  await t.enterText(f, value);
  await t.pumpAndSettle();
}

Future<void> catalogScrubRuler(WidgetTester t, {double fraction = 0.25}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}



/// Hub-route pump matching creation_hub_and_workbench_test (no forced unavailable ports).
Future<void> catalogPumpHub(
  WidgetTester tester, {
  required CreationDraftsController drafts,
  DesktopWorkbenchSession? session,
  Size size = const Size(1400, 900),
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
  DesktopInteractionPlatform? interaction,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final s = session ?? catalogSeedSession();
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: kind,
      interactionOverride: interaction ??
          (kind == StudioPlatformUxKind.webDesktop
              ? DesktopInteractionPlatform.webMacOS
              : DesktopInteractionPlatform.linux),
      session: s,
      drafts: drafts,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.hub,
    ),
  );
  await tester.pump();
}

Future<void> catalogOpenDraftMenu(WidgetTester t, String draftId) async {
  // Hub draft cards need a search rebuild before the trailing menu IconButton
  // reliably receives taps (see creation_hub_and_workbench_test).
  final search = find.byKey(const Key('creation-hub-search'));
  if (search.evaluate().isNotEmpty) {
    await t.enterText(search, '·');
    await t.pump();
    await t.enterText(search, '');
    await t.pump();
  }
  final menu = find.byKey(Key('creation-hub-draft-menu-$draftId'));
  await t.ensureVisible(menu);
  await t.pump();
  await t.tap(menu);
  await t.pumpAndSettle();
  expect(find.text('打开'), findsOneWidget);
  expect(find.byKey(const Key('draft-menu-open')), findsOneWidget);
}

Future<void> catalogPickDraftMenuAction(WidgetTester t, String actionKey) async {
  final f = find.byKey(Key(actionKey));
  expect(f, findsOneWidget);
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

DesktopWorkbenchSession catalogSeedSession({
  String assetId = 'p40-catalog-0619',
  int durationUs = 2000000,
}) {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: assetId,
        sourceHash: '9' * 64,
        uri: '$assetId.mp4',
        durationUs: durationUs,
      ),
      name: '$assetId.mp4',
      type: MediaBinType.video,
    ),
  );
  return s;
}

CreationDraftsController catalogSeedDrafts() {
  final drafts = CreationDraftsController(
    seed: [
      CreationDraft(
        id: 'draft-demo-1',
        title: '产品开箱预告',
        kind: CreationDraftKind.marketing,
        updatedAt: DateTime(2026, 12, 1, 10),
      ),
      CreationDraft(
        id: 'draft-demo-2',
        title: '活动回顾',
        kind: CreationDraftKind.marketing,
        updatedAt: DateTime(2026, 12, 1, 11),
      ),
    ],
    clock: () => DateTime(2026, 12, 8, 15),
  );
  addTearDown(drafts.dispose);
  return drafts;
}

/// Panel Key expected after opening a drawer tool (catalog uiDisplay).
const catalogDrawerPanelKeys = <String, String>{
  'collabConflict': 'collab-edit-panel',
  'aiExecution': 'ai-workbench-action-panel',
  'audioLoudness': 'audio-loudness-limiter-panel',
  'hdrColor': 'hdr-color-capability-panel',
  'preview3d': 'preview-3d-panel',
  'qaErase': 'qa-erase-workbench-panel',
};

const catalogSettingsPanelKeys = <String, String>{
  'modelPacks': 'model-pack-manager-panel',
  'hwCodec': 'hw-codec-diagnostics-panel',
  'subscription': 'subscription-paywall-panel',
  'cloudQuota': 'cloud-jobs-quota-panel',
  'localeA11y': 'locale-accessibility-panel',
  'releaseCompliance': 'release-compliance-panel',
};

/// ADR 0621/0622 — Web desktop kindOverride pump (VM widget simulation).
/// Runs under default `flutter test` (VM) with StudioPlatformUxKind.webDesktop.
/// This is NOT browser/Web runtime execution. Do not mark platforms.web.executedFullChain
/// from these pumps unless `flutter test --platform chrome` (or equivalent) is green.
Future<void> catalogPumpWebWorkbench(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  CreationDraftsController? drafts,
  StudioDesktopRoute route = StudioDesktopRoute.workbench,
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
      drafts: drafts,
      initialWidth: size.width,
      initialRoute: route,
      interactionOverride: DesktopInteractionPlatform.webMacOS,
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
