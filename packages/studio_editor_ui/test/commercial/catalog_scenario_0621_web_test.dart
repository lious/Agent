import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'catalog_scenario_linux_harness.dart';

/// ADR 0621 — Web-chrome *widget simulation* (NOT Web runtime execution).
///
/// These tests pump `StudioPlatformUxKind.webDesktop` inside the default VM
/// widget tester. They are useful for asserting web-specific chrome
/// (`creation-hub-web-banner` / IndexedDB label) but do **not** run on
/// `--platform chrome` / browser. ADR 0622: do not credit
/// `platforms.web.executedFullChain` from this file.
void main() {
  testWidgets('catalog:hub.openDraft.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s, kind: StudioPlatformUxKind.webDesktop);
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsOneWidget);
    expect(find.text('浏览器草稿（IndexedDB）'), findsOneWidget);
    await catalogOpenDraftMenu(t, 'draft-demo-1');
    await catalogPickDraftMenuAction(t, 'draft-menu-open');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(drafts.openDraft?.id, 'draft-demo-1');
  });

  testWidgets('catalog:hub.duplicateDraft.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s, kind: StudioPlatformUxKind.webDesktop);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsOneWidget);
    final before = drafts.drafts.length;
    await catalogOpenDraftMenu(t, 'draft-demo-1');
    await catalogPickDraftMenuAction(t, 'draft-menu-duplicate');
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
    expect(drafts.drafts.length, before + 1);
  });

  testWidgets('catalog:hub.searchDraft.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s, kind: StudioPlatformUxKind.webDesktop);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsOneWidget);
    await catalogTypeInto(t, 'creation-hub-search', '开箱');
    expect(find.byKey(const Key('creation-hub-draft-draft-demo-1')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-draft-draft-demo-2')), findsNothing);
  });

  testWidgets('catalog:hub.chrome.scenes-toggle', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s, kind: StudioPlatformUxKind.webDesktop);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-scene-marketing')), findsNothing);
    await catalogClick(t, 'creation-hub-scenes-toggle');
    expect(find.byKey(const Key('creation-hub-scene-marketing')), findsOneWidget);
  });

  testWidgets('catalog:hub.chrome.startBlank', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s, kind: StudioPlatformUxKind.webDesktop);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsOneWidget);
    await catalogClick(t, 'creation-hub-start');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  });

  testWidgets('catalog:hub.tool.open.audio', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s, kind: StudioPlatformUxKind.webDesktop);
    expect(find.byKey(const Key('creation-hub-web-banner')), findsOneWidget);
    await catalogClick(t, 'creation-hub-tool-audio');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(s.drawerTool, StudioFeatureEntry.audioLoudness);
    expect(find.byKey(const Key('audio-loudness-limiter-panel')), findsWidgets);
  });

  testWidgets('catalog:timeline.play.toggle', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWebWorkbench(t, s);
    expect(s.isPlaying, isFalse);
    await catalogClick(t, 'workbench-play');
    expect(s.isPlaying, isTrue);
    expect(s.shuttleRate, 1);
  });

  testWidgets('catalog:timeline.frameStep.forward', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWebWorkbench(t, s);
    s.playheadUs = 100000;
    await t.pump();
    final before = s.playheadUs;
    await catalogClick(t, 'workbench-frame-forward');
    expect(s.playheadUs, before + frameDurationUs);
  });

  testWidgets('catalog:timeline.frameStep.back', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWebWorkbench(t, s);
    s.playheadUs = 100000;
    await t.pump();
    final before = s.playheadUs;
    await catalogClick(t, 'workbench-frame-back');
    expect(s.playheadUs, before - frameDurationUs);
  });

  testWidgets('catalog:timeline.markIn.atPlayhead', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWebWorkbench(t, s);
    await catalogScrubRuler(t, fraction: 0.3);
    final at = s.playheadUs;
    await catalogClick(t, 'workbench-mark-in');
    expect(s.inPointUs, at);
  });

  testWidgets('catalog:timeline.markOut.atPlayhead', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWebWorkbench(t, s);
    await catalogScrubRuler(t, fraction: 0.55);
    final at = s.playheadUs;
    await catalogClick(t, 'workbench-mark-out');
    expect(s.outPointUs, at);
  });
}
