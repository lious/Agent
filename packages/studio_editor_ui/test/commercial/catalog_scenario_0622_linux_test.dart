import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'catalog_scenario_linux_harness.dart';

/// ADR 0622 — additional kept catalog scenarioIds as full-chain Linux tests.
/// Each test name embeds `catalog:<scenarioId>`.
void main() {
  // --- settings.close.after.* (6) ---
  for (final entry in catalogSettingsPanelKeys.keys) {
    testWidgets('catalog:settings.close.after.$entry', (t) async {
      final s = catalogSeedSession();
      await catalogPumpWorkbench(t, s);
      await catalogClick(t, 'workbench-settings');
      await catalogClick(t, 'settings-entry-$entry');
      expect(s.settingsOpen, isTrue);
      expect(s.settingsEntry?.name, entry);
      expect(find.byKey(const Key('settings-capability-center')), findsOneWidget);
      await catalogClick(t, 'settings-close');
      expect(s.settingsOpen, isFalse);
      expect(find.byKey(const Key('settings-capability-center')), findsNothing);
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    });
  }

  // --- drawer.switch.* representative pairs (distinct from→to contracts) ---
  for (final pair in <(String, String)>[
    ('collabConflict', 'aiExecution'),
    ('aiExecution', 'audioLoudness'),
    ('audioLoudness', 'hdrColor'),
    ('hdrColor', 'preview3d'),
    ('preview3d', 'qaErase'),
    ('qaErase', 'collabConflict'),
  ]) {
    final from = pair.$1;
    final to = pair.$2;
    testWidgets('catalog:drawer.switch.${from}_to_$to', (t) async {
      final s = catalogSeedSession();
      await catalogPumpWorkbench(t, s);
      await catalogClick(t, 'workbench-drawer-tab-$from');
      expect(s.drawerTool?.name, from);
      expect(find.byKey(Key(catalogDrawerPanelKeys[from]!)), findsWidgets);
      await catalogClick(t, 'workbench-drawer-tab-$to');
      expect(s.drawerTool?.name, to);
      expect(find.byKey(Key(catalogDrawerPanelKeys[to]!)), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsWidgets);
    });
  }

  testWidgets('catalog:hub.renameDraft.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    await catalogOpenDraftMenu(t, 'draft-demo-1');
    await catalogPickDraftMenuAction(t, 'draft-menu-rename');
    expect(find.byKey(const Key('creation-hub-rename-field')), findsOneWidget);
    await catalogTypeInto(t, 'creation-hub-rename-field', 'renamed-draft-demo-1');
    await catalogClick(t, 'creation-hub-rename-confirm');
    expect(drafts.drafts.any((d) => d.id == 'draft-demo-1' && d.title == 'renamed-draft-demo-1'), isTrue);
    expect(find.text('renamed-draft-demo-1'), findsWidgets);
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
  });

  testWidgets('catalog:hub.deleteDraftConfirm.draft-demo-1', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    final before = drafts.drafts.length;
    await catalogOpenDraftMenu(t, 'draft-demo-1');
    await catalogPickDraftMenuAction(t, 'draft-menu-delete');
    expect(find.byKey(const Key('creation-hub-confirm-delete')), findsOneWidget);
    await catalogClick(t, 'creation-hub-confirm-delete');
    expect(drafts.drafts.length, before - 1);
    expect(drafts.drafts.any((d) => d.id == 'draft-demo-1'), isFalse);
    expect(find.byKey(const Key('creation-hub-draft-draft-demo-1')), findsNothing);
    expect(find.byKey(const Key('creation-hub-screen')), findsOneWidget);
  });

  testWidgets('catalog:hub.chrome.newDraft', (t) async {
    final drafts = catalogSeedDrafts();
    final s = catalogSeedSession();
    await catalogPumpHub(t, drafts: drafts, session: s);
    final before = drafts.drafts.length;
    final beforeIds = drafts.drafts.map((d) => d.id).toSet();
    await catalogClick(t, 'creation-hub-new-draft');
    // Product creates a draft then opens the workbench (same path as hub tools).
    expect(drafts.drafts.length, before + 1);
    final added = drafts.drafts.where((d) => !beforeIds.contains(d.id)).toList();
    expect(added, hasLength(1));
    expect(drafts.openDraft?.id, added.single.id);
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    expect(find.byKey(const Key('workbench-back-to-hub')), findsOneWidget);
  });

  testWidgets('catalog:settings.a11y.selectLocale.zh-Hans', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-localeA11y');
    await catalogClick(t, 'locale-accessibility-panel');
    final locale = find.byKey(const Key('i055-locale-zh-Hans'));
    await t.ensureVisible(locale);
    await t.tap(locale);
    await t.pumpAndSettle();
    expect(find.text('当前为从左到右布局'), findsOneWidget);
    expect(find.text('语言与无障碍'), findsWidgets);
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

  testWidgets('catalog:settings.a11y.selectLocale.ja', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-localeA11y');
    await catalogClick(t, 'locale-accessibility-panel');
    final locale = find.byKey(const Key('i055-locale-ja'));
    await t.ensureVisible(locale);
    await t.tap(locale);
    await t.pumpAndSettle();
    expect(find.text('左から右のレイアウトがオンです'), findsOneWidget);
    expect(find.text('言語とアクセシビリティ'), findsWidgets);
  });

  testWidgets('catalog:settings.a11y.selectLocale.es', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-localeA11y');
    await catalogClick(t, 'locale-accessibility-panel');
    final locale = find.byKey(const Key('i055-locale-es'));
    await t.ensureVisible(locale);
    await t.tap(locale);
    await t.pumpAndSettle();
    expect(find.text('El diseño de izquierda a derecha está activo'), findsOneWidget);
    expect(find.text('Idioma y accesibilidad'), findsWidgets);
  });

  testWidgets('catalog:settings.compliance.selectRegion.cn', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-releaseCompliance');
    await catalogClick(t, 'release-compliance-panel');
    final region = find.byKey(const Key('compliance-region-cn'));
    await t.ensureVisible(region);
    await t.tap(region);
    await t.pumpAndSettle();
    expect(find.textContaining('Region: China'), findsOneWidget);
    expect(find.textContaining('storeRestricted=true'), findsOneWidget);
    expect(find.textContaining('cloudAi=false'), findsOneWidget);
  });

  testWidgets('catalog:settings.compliance.selectRegion.eu', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-releaseCompliance');
    await catalogClick(t, 'release-compliance-panel');
    final region = find.byKey(const Key('compliance-region-eu'));
    await t.ensureVisible(region);
    await t.tap(region);
    await t.pumpAndSettle();
    expect(find.textContaining('Region: European Union'), findsOneWidget);
    expect(find.textContaining('storeRestricted=false'), findsOneWidget);
    expect(find.textContaining('cloudAi=true'), findsOneWidget);
  });

  testWidgets('catalog:settings.compliance.selectRegion.uk', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-releaseCompliance');
    await catalogClick(t, 'release-compliance-panel');
    final region = find.byKey(const Key('compliance-region-uk'));
    await t.ensureVisible(region);
    await t.tap(region);
    await t.pumpAndSettle();
    expect(find.textContaining('Region: United Kingdom'), findsOneWidget);
  });

  testWidgets('catalog:settings.compliance.selectRegion.jp', (t) async {
    final s = catalogSeedSession();
    await catalogPumpWorkbench(t, s);
    await catalogClick(t, 'workbench-settings');
    await catalogClick(t, 'settings-entry-releaseCompliance');
    await catalogClick(t, 'release-compliance-panel');
    final region = find.byKey(const Key('compliance-region-jp'));
    await t.ensureVisible(region);
    await t.tap(region);
    await t.pumpAndSettle();
    expect(find.textContaining('Region: Japan'), findsOneWidget);
  });

  // editingBay opens via settings entries (product maps bay panels → settings)
  for (final row in <(String, String, String)>[
    ('aiExecution', 'aiExecution', 'ai-workbench-action-panel'),
    ('collabConflict', 'collabConflict', 'collab-edit-panel'),
    ('audioLoudness', 'audioLoudness', 'audio-loudness-limiter-panel'),
    ('hdrColor', 'hdrColor', 'hdr-color-capability-panel'),
    ('preview3d', 'preview3d', 'preview-3d-panel'),
    ('qaErase', 'qaErase', 'qa-erase-workbench-panel'),
  ]) {
    // These catalog IDs are shell.editingBay.open.* but desktop shell surfaces
    // them through the drawer (same panel Keys / session.drawerTool contract).
    testWidgets('catalog:shell.editingBay.open.${row.$1}', (t) async {
      final s = catalogSeedSession();
      await catalogPumpWorkbench(t, s);
      await catalogClick(t, 'workbench-drawer-tab-${row.$2}');
      expect(s.drawerTool?.name, row.$2);
      expect(find.byKey(Key(row.$3)), findsWidgets);
    });
  }
}
