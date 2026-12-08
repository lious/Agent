import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'catalog_scenario_linux_harness.dart';

/// ADR 0621 — Linux full-chain implementations for kept catalog scenarioIds.
/// Each test name embeds `catalog:<scenarioId>`.
void main() {
  testWidgets('catalog:hub.openDraft.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
    await catalogOpenDraftMenu(t, 'draft-demo-1');
    await catalogPickDraftMenuAction(t, 'draft-menu-open');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(drafts.openDraft?.id, 'draft-demo-1');
  });

  testWidgets('catalog:hub.duplicateDraft.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    final before = drafts.drafts.length;
    await catalogOpenDraftMenu(t, 'draft-demo-1');
    await catalogPickDraftMenuAction(t, 'draft-menu-duplicate');
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
    expect(drafts.drafts.length, before + 1);
    expect(
      drafts.drafts.any((d) => d.id != 'draft-demo-1' && d.id != 'draft-demo-2'),
      isTrue,
    );
  });

  testWidgets('catalog:hub.searchDraft.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    // Title of draft-demo-1 is 产品开箱预告 — search a needle that keeps it, filters 2.
    await catalogTypeInto(t, 'creation-hub-search', '开箱');
    expect(find.byKey(const Key('creation-hub-draft-draft-demo-1')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-draft-draft-demo-2')), findsNothing);
  });

  testWidgets('catalog:hub.chrome.scenes-toggle', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    expect(find.byKey(const Key('creation-hub-scene-marketing')), findsNothing);
    await catalogClick(t, 'creation-hub-scenes-toggle');
    expect(find.byKey(const Key('creation-hub-scene-marketing')), findsOneWidget);
  });

  testWidgets('catalog:hub.chrome.startBlank', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    await catalogClick(t, 'creation-hub-start');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(find.byKey(const Key('workbench-back-to-hub')), findsOneWidget);
  });

  testWidgets('catalog:hub.tool.open.audio', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    await catalogClick(t, 'creation-hub-tool-audio');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(
      s.drawerTool == StudioFeatureEntry.audioLoudness ||
          find.byKey(const Key('audio-loudness-limiter-panel')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('catalog:hub.tool.open.erase', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    await catalogClick(t, 'creation-hub-tool-erase');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(
      s.drawerTool == StudioFeatureEntry.qaErase ||
          find.byKey(const Key('qa-erase-workbench-panel')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('catalog:hub.tool.open.hdr', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    await catalogClick(t, 'creation-hub-tool-hdr');
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(
      s.drawerTool == StudioFeatureEntry.hdrColor ||
          find.byKey(const Key('hdr-color-capability-panel')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('catalog:hub.tool.open.templates', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    await catalogClick(t, 'creation-hub-tool-templates');
    // templates stays on hub and switches section (no drawer target).
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
    expect(drafts.section, CreationHubSection.templates);
  });

  testWidgets('catalog:timeline.play.toggle', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    expect(s.isPlaying, isFalse);
    expect(find.byKey(const Key('workbench-preview')), findsWidgets);
    await catalogClick(t, 'workbench-play');
    expect(s.isPlaying, isTrue);
    expect(s.shuttleRate, 1);
    expect(find.byKey(const Key('workbench-play')), findsOneWidget);
  });

  testWidgets('catalog:timeline.frameStep.forward', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    s.playheadUs = 100000;
    await t.pump();
    final before = s.playheadUs;
    await catalogClick(t, 'workbench-frame-forward');
    expect(s.playheadUs, before + frameDurationUs);
    expect(find.byKey(const Key('workbench-timecode')), findsWidgets);
  });

  testWidgets('catalog:timeline.frameStep.back', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    s.playheadUs = 100000;
    await t.pump();
    final before = s.playheadUs;
    await catalogClick(t, 'workbench-frame-back');
    expect(s.playheadUs, before - frameDurationUs);
    expect(find.byKey(const Key('workbench-timecode')), findsWidgets);
  });

  testWidgets('catalog:timeline.markIn.atPlayhead', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogScrubRuler(t, fraction: 0.3);
    final at = s.playheadUs;
    expect(at, greaterThan(0));
    await catalogClick(t, 'workbench-mark-in');
    expect(s.inPointUs, at);
    expect(find.byKey(const Key('workbench-timecode')), findsWidgets);
    expect(find.byKey(const Key('workbench-mark-in')), findsOneWidget);
  });

  testWidgets('catalog:timeline.markOut.atPlayhead', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogScrubRuler(t, fraction: 0.55);
    final at = s.playheadUs;
    expect(at, greaterThan(0));
    await catalogClick(t, 'workbench-mark-out');
    expect(s.outPointUs, at);
    expect(find.byKey(const Key('workbench-timecode')), findsWidgets);
  });
}
