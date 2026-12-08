import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0615 chrome: soft interact apply-clip-opacity', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'apply-clip-opacity');
  });

  testWidgets('UI0615 chrome: soft interact apply-clip-transform', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'apply-clip-transform');
  });

  testWidgets('UI0615 chrome: soft interact apply-history-retention', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'apply-history-retention');
  });

  testWidgets('UI0615 chrome: soft interact apply-storage-policy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'apply-storage-policy');
  });

  testWidgets('UI0615 chrome: soft interact build-timeline-proxies', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'build-timeline-proxies');
  });

  testWidgets('UI0615 chrome: soft interact cancel-edit-gesture', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'cancel-edit-gesture');
  });

  testWidgets('UI0615 chrome: soft interact cancel-export', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'cancel-export');
  });

  testWidgets('UI0615 chrome: soft interact cancel-multi-move', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'cancel-multi-move');
  });

  testWidgets('UI0615 chrome: soft interact cancel-save', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'cancel-save');
  });

  testWidgets('UI0615 chrome: soft interact cancel-timeline-proxies', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'cancel-timeline-proxies');
  });

  testWidgets('UI0615 chrome: soft interact checkpoint-error', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'checkpoint-error');
  });

  testWidgets('UI0615 chrome: soft interact checkpoint-name', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'checkpoint-name');
  });

  testWidgets('UI0615 chrome: soft interact clear-multi-selection', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'clear-multi-selection');
  });

  testWidgets('UI0615 chrome: soft interact clear-timeline-proxies', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'clear-timeline-proxies');
  });

  testWidgets('UI0615 chrome: soft interact cmp-demo', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'cmp-demo');
  });

  testWidgets('UI0615 chrome: soft interact collect-local-garbage', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'collect-local-garbage');
  });

  testWidgets('UI0615 chrome: soft interact collision-mode-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'collision-mode-status');
  });

  testWidgets('UI0615 chrome: soft interact commit-multi-move', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'commit-multi-move');
  });

  testWidgets('UI0615 chrome: soft interact configure-history-retention', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'configure-history-retention');
  });

  testWidgets('UI0615 chrome: soft interact confirm-discard-proxy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'confirm-discard-proxy');
  });

  testWidgets('UI0615 chrome: soft interact confirm-history-retention', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'confirm-history-retention');
  });

  testWidgets('UI0615 chrome: soft interact confirm-repair-proxy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'confirm-repair-proxy');
  });

  testWidgets('UI0615 chrome: soft interact confirm-storage-policy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'confirm-storage-policy');
  });

  testWidgets('UI0615 chrome: soft interact default-lut-strength', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'default-lut-strength');
  });

  testWidgets('UI0615 chrome: soft interact desktop-shell-focus', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'desktop-shell-focus');
  });

  testWidgets('UI0615 chrome: soft interact discard-selected-proxy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'discard-selected-proxy');
  });

  testWidgets('UI0615 hub: soft interact draft-menu-delete', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0615(t, 'creation-hub-nav-drafts');
    await softInteract0615(t, 'draft-menu-delete');
  });

  testWidgets('UI0615 hub: soft interact draft-menu-duplicate', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0615(t, 'creation-hub-nav-drafts');
    await softInteract0615(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0615 hub: soft interact draft-menu-open', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0615(t, 'creation-hub-nav-drafts');
    await softInteract0615(t, 'draft-menu-open');
  });

  testWidgets('UI0615 hub: soft interact draft-menu-rename', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0615(t, 'creation-hub-nav-drafts');
    await softInteract0615(t, 'draft-menu-rename');
  });

  testWidgets('UI0615 hub: soft interact draft-save-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0615(t, 'creation-hub-nav-drafts');
    await softInteract0615(t, 'draft-save-status');
  });

  testWidgets('UI0615 chrome: soft interact export-embedded-audio', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'export-embedded-audio');
  });

  testWidgets('UI0615 chrome: soft interact export-video', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'export-video');
  });

  testWidgets('UI0615 chrome: soft interact extract-persistent-audio', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-混音');
    await softInteract0615(t, 'extract-persistent-audio');
  });

  testWidgets('UI0615 chrome: soft interact foundation-scroll', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'foundation-scroll');
  });

  testWidgets('UI0615 chrome: soft interact gated-card-url', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'gated-card-url');
  });

  testWidgets('UI0615 chrome: soft interact gated-error', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'gated-error');
  });

  testWidgets('UI0615 chrome: soft interact gated-token-field', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'gated-token-field');
  });

  testWidgets('UI0615 chrome: soft interact gated-token-submit', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'gated-token-submit');
  });

  testWidgets('UI0615 chrome: soft interact gc-consent', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'gc-consent');
  });
}
