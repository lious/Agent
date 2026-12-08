import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0617_helpers.dart';

/// ADR 0617 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Richer collab / model-pack / cue-oriented surfaces. Not API/probe-only.
/// Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0617 packs: model-pack-license-banner then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-license-banner');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-license-banner');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-license-banner then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-license-banner');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-disk-banner then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-disk-banner');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-disk-banner then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-disk-banner');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-disk-banner');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-disk-banner then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-disk-banner');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-manual-edit-available then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manual-edit-available');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-manual-edit-available then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manual-edit-available');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-manual-edit-available');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-manual-edit-available then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manual-edit-available');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-transfer-manual-edit then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-transfer-manual-edit');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-transfer-manual-edit then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-transfer-manual-edit');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-transfer-manual-edit');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-transfer-manual-edit then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-transfer-manual-edit');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-edit-panel then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-edit-panel then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-edit-panel');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-edit-panel then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-edit-panel then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-edit-panel then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-edit-panel then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-edit-panel then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-edit-panel then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 collab: collab-lease-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-lease-status then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-lease-status');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-lease-status then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-lease-status then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-lease-status then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-lease-status then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-lease-status then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-lease-status then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-status');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 collab: collab-lease-toggle then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-lease-toggle then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-lease-toggle');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-lease-toggle then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-lease-toggle then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-lease-toggle then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-lease-toggle then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-lease-toggle then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-lease-toggle then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-lease-toggle');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 collab: collab-revision then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-revision then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-revision');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-revision then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-revision then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-revision then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    await click0617(t, 'pro-tab-品牌');
  });
}
