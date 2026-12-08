import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'catalog_scenario_linux_harness.dart';

/// ADR 0619 Linux pilot — executed full-chain catalog scenarioIds only.
/// ADR 0622: scrub fraction clones demoted; locale/region asserts prove selection;
/// hub tool asserts require both drawerTool state and panel UI (no OR escape).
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

  // --- timeline.scrubRuler.mid only (ADR 0622: other fractions = param clones) ---
  testWidgets('catalog:timeline.scrubRuler.mid', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    final before = s.playheadUs;
    await catalogScrubRuler(t, fraction: 0.50);
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    expect(find.byKey(const Key('workbench-timecode')), findsWidgets);
    expect(s.playheadUs, isNot(before));
    expect(s.playheadUs, greaterThan(0));
  });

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
    await catalogClick(t, 'locale-accessibility-panel');
    // Leave default en so selecting en is a real round-trip response.
    final ar = find.byKey(const Key('i055-locale-ar'));
    await t.ensureVisible(ar);
    await t.tap(ar);
    await t.pumpAndSettle();
    expect(find.text('تخطيط من اليمين إلى اليسار مفعّل'), findsOneWidget);
    final en = find.byKey(const Key('i055-locale-en'));
    await t.ensureVisible(en);
    await t.tap(en);
    await t.pumpAndSettle();
    expect(find.text('Left-to-right layout is on'), findsOneWidget);
    expect(find.text('Language and accessibility'), findsWidgets);
    expect(
      find.descendant(
        of: find.byKey(const Key('i055-rtl-indicator')),
        matching: find.text('LTR'),
      ),
      findsOneWidget,
    );
    final directionality = t.widget<Directionality>(
      find
          .descendant(
            of: find.byType(LocaleAccessibilityPanel),
            matching: find.byType(Directionality),
          )
          .first,
    );
    expect(directionality.textDirection, TextDirection.ltr);
  });

  testWidgets('catalog:settings.a11y.selectLocale.ar', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-localeA11y');
    await catalogClick(t, 'locale-accessibility-panel');
    expect(find.text('Left-to-right layout is on'), findsOneWidget);
    final locale = find.byKey(const Key('i055-locale-ar'));
    await t.ensureVisible(locale);
    await t.tap(locale);
    await t.pumpAndSettle();
    expect(find.text('تخطيط من اليمين إلى اليسار مفعّل'), findsOneWidget);
    expect(find.text('اللغة وإمكانية الوصول'), findsWidgets);
    expect(find.text('RTL'), findsWidgets);
    final directionality = t.widget<Directionality>(
      find
          .descendant(
            of: find.byType(LocaleAccessibilityPanel),
            matching: find.byType(Directionality),
          )
          .first,
    );
    expect(directionality.textDirection, TextDirection.rtl);
  });

  testWidgets('catalog:settings.compliance.selectRegion.us', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-releaseCompliance');
    await catalogClick(t, 'release-compliance-panel');
    // Default region is US — force a different region first, then select US.
    final cn = find.byKey(const Key('compliance-region-cn'));
    await t.ensureVisible(cn);
    await t.tap(cn);
    await t.pumpAndSettle();
    expect(find.textContaining('Region: China'), findsOneWidget);
    expect(find.textContaining('storeRestricted=true'), findsOneWidget);
    expect(find.textContaining('cloudAi=false'), findsOneWidget);
    final us = find.byKey(const Key('compliance-region-us'));
    await t.ensureVisible(us);
    await t.tap(us);
    await t.pumpAndSettle();
    expect(find.textContaining('Region: United States'), findsOneWidget);
    expect(find.textContaining('storeRestricted=false'), findsOneWidget);
    expect(find.textContaining('cloudAi=true'), findsOneWidget);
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
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(s.drawerTool, StudioFeatureEntry.qaErase);
    expect(find.byKey(const Key('qa-erase-workbench-panel')), findsWidgets);
  });
}
