import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'catalog_scenario_linux_harness.dart';

/// ADR 0619 Linux pilot — executed full-chain catalog scenarioIds only.
/// Each test name embeds the catalog scenarioId for inventory mapping.
void main() {
  // --- drawer.open.* (6) ---
  for (final entry in catalogDrawerPanelKeys.keys) {
    final panelKey = catalogDrawerPanelKeys[entry]!;
    testWidgets('catalog:drawer.open.$entry', (t) async {
      final s = catalogSeedSession();
      await catalogPumpWorkbench(t, s);
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
      await catalogClick(t, 'workbench-drawer-tab-$entry');
      expect(s.drawerTool?.name, entry);
      expect(find.byKey(Key(panelKey)), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsWidgets);
    });
  }

  // --- settings.open.* (6) ---
  for (final entry in catalogSettingsPanelKeys.keys) {
    final panelKey = catalogSettingsPanelKeys[entry]!;
    testWidgets('catalog:settings.open.$entry', (t) async {
      final s = catalogSeedSession();
      await catalogPumpWorkbench(t, s);
      await catalogClick(t, 'workbench-settings');
      expect(s.settingsOpen, isTrue);
      expect(find.byKey(const Key('settings-capability-center')), findsOneWidget);
      await catalogClick(t, 'settings-entry-$entry');
      expect(s.settingsEntry?.name, entry);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      expect(find.byKey(Key(panelKey)), findsWidgets);
    });
  }

  // --- timeline.scrubRuler.* (5) ---
  for (final row in <(String, double)>[
    ('timeline.scrubRuler.nearStart', 0.08),
    ('timeline.scrubRuler.firstQuarter', 0.25),
    ('timeline.scrubRuler.mid', 0.50),
    ('timeline.scrubRuler.thirdQuarter', 0.75),
    ('timeline.scrubRuler.nearEnd', 0.92),
  ]) {
    testWidgets('catalog:${row.$1}', (t) async {
      final s = catalogSeedSession();
      await catalogPumpWorkbench(t, s);
      final before = s.playheadUs;
      await catalogScrubRuler(t, fraction: row.$2);
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
      expect(find.byKey(const Key('workbench-timecode')), findsWidgets);
      expect(s.playheadUs, isNot(before));
      expect(s.playheadUs, greaterThan(0));
    });
  }

  testWidgets('catalog:media.insert.incrementsClips', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    final before = s.clips.length;
    await catalogClick(t, 'media-insert');
    expect(find.byKey(const Key('media-insert')), findsWidgets);
    expect(s.clips.length, greaterThan(before));
  });

  testWidgets('catalog:shell.editingBay.open.modelPackManager', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-modelPacks');
    expect(s.settingsEntry, StudioFeatureEntry.modelPacks);
    expect(find.byKey(const Key('model-pack-manager-panel')), findsWidgets);
  });

  testWidgets('catalog:settings.a11y.selectLocale.en', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-localeA11y');
    // ExpansionTile children mount after expand.
    await catalogClick(t, 'locale-accessibility-panel');
    final locale = find.byKey(const Key('i055-locale-en'));
    await t.ensureVisible(locale);
    await t.tap(locale);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('i055-locale-en')), findsWidgets);
  });

  testWidgets('catalog:settings.a11y.selectLocale.ar', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-localeA11y');
    await catalogClick(t, 'locale-accessibility-panel');
    final locale = find.byKey(const Key('i055-locale-ar'));
    await t.ensureVisible(locale);
    await t.tap(locale);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('i055-locale-ar')), findsWidgets);
    expect(find.byType(Directionality), findsWidgets);
  });

  testWidgets('catalog:settings.compliance.selectRegion.us', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-releaseCompliance');
    await catalogClick(t, 'release-compliance-panel');
    final region = find.byKey(const Key('compliance-region-us'));
    await t.ensureVisible(region);
    await t.tap(region);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('compliance-region-us')), findsWidgets);
    expect(find.byKey(const Key('compliance-region-policy')), findsWidgets);
  });

  testWidgets('catalog:hub.tool.open.captions', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpWorkbench(
      t,
      s,
      drafts: drafts,
      route: StudioDesktopRoute.hub,
      size: const Size(1400, 900),
    );
    expect(find.byKey(const Key('creation-hub-tool-captions')), findsOneWidget);
    await catalogClick(t, 'creation-hub-tool-captions');
    // Hub shortcut routes captions → qaErase drawer capability on workbench.
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(
      s.drawerTool == StudioFeatureEntry.qaErase ||
          find.byKey(const Key('qa-erase-workbench-panel')).evaluate().isNotEmpty,
      isTrue,
    );
  });
}
