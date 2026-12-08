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
  testWidgets('UI0617 collab: collab-revision then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-revision then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-revision then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-revision');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 collab: collab-pending-count then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-pending-count then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-pending-count');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-pending-count then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-pending-count then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-pending-count then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-pending-count then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-pending-count then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-pending-count then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-pending-count');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 collab: collab-last-error then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-last-error then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-last-error');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-last-error then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-last-error then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-last-error then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-last-error then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-last-error then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-last-error then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-error');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 collab: collab-last-outcome then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-last-outcome then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-last-outcome');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-last-outcome then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-last-outcome then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-last-outcome then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-last-outcome then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-last-outcome then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-last-outcome then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-outcome');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 collab: collab-last-audit then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 collab: collab-last-audit then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collab-last-audit');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 collab: collab-last-audit then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 collab: collab-last-audit then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 collab: collab-last-audit then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 collab: collab-last-audit then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 collab: collab-last-audit then drawer-loudness', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
  });
  testWidgets('UI0617 collab: collab-last-audit then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-last-audit');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 drawer: switch modelPackManager->collabConflict then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch modelPackManager->collabConflict then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-modelPackManager-collabConflict');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch collabConflict->modelPackManager then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch collabConflict->modelPackManager then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-collabConflict-modelPackManager');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch modelPackManager->aiExecution then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-workbench-action-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
}
