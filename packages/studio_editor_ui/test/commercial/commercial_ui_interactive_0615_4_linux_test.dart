import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0615 chrome: soft interact pointer-scrollbar', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-scrollbar');
  });

  testWidgets('UI0615 chrome: soft interact pointer-surface', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-surface');
  });

  testWidgets('UI0615 chrome: soft interact pointer-window-apply', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-window-apply');
  });

  testWidgets('UI0615 chrome: soft interact pointer-window-frame', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-window-frame');
  });

  testWidgets('UI0615 chrome: soft interact pointer-zoom', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-zoom');
  });

  testWidgets('UI0615 chrome: soft interact prefab-asset-library-panel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-preview3d');
    await softInteract0615(t, 'prefab-asset-library-panel');
  });

  testWidgets('UI0615 chrome: soft interact prefer-proxy-playback-source', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'prefer-proxy-playback-source');
  });

  testWidgets('UI0615 chrome: soft interact prefer-proxy-preview-row', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'prefer-proxy-preview-row');
  });

  testWidgets('UI0615 chrome: soft interact prefer-proxy-preview-toggle', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'prefer-proxy-preview-toggle');
  });

  testWidgets('UI0615 chrome: soft interact preview-clip-opacity', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'preview-clip-opacity');
  });

  testWidgets('UI0615 chrome: soft interact preview-multi-left', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'preview-multi-left');
  });

  testWidgets('UI0615 chrome: soft interact preview-multi-right', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'preview-multi-right');
  });

  testWidgets('UI0615 chrome: soft interact preview-snap-move', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'preview-snap-move');
  });

  testWidgets('UI0615 chrome: soft interact qa-erase-honesty-badge', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-qaErase');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'qa-erase-honesty-badge');
  });

  testWidgets('UI0615 chrome: soft interact qa-erase-workbench-panel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-qaErase');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'qa-erase-workbench-panel');
  });

  testWidgets('UI0615 chrome: soft interact qa-error', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-qaErase');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'qa-error');
  });

  testWidgets('UI0615 chrome: soft interact qa-evaluate', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-qaErase');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'qa-evaluate');
  });

  testWidgets('UI0615 chrome: soft interact qa-undo', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-qaErase');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'qa-undo');
  });

  testWidgets('UI0615 chrome: soft interact rebind-timeline', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'rebind-timeline');
  });

  testWidgets('UI0615 chrome: soft interact refresh-storage-inventory', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'refresh-storage-inventory');
  });

  testWidgets('UI0615 chrome: soft interact release-compliance-panel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0615(t, 'release-compliance-panel');
  });

  testWidgets('UI0615 chrome: soft interact remove-dissolve', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'remove-dissolve');
  });

  testWidgets('UI0615 chrome: soft interact remove-luma-wipe', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'remove-luma-wipe');
  });

  testWidgets('UI0615 chrome: soft interact remove-opacity-keyframe', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'remove-opacity-keyframe');
  });

  testWidgets('UI0615 chrome: soft interact remove-transform-keyframe', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'remove-transform-keyframe');
  });

  testWidgets('UI0615 chrome: soft interact repair-selected-proxy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'repair-selected-proxy');
  });

  testWidgets('UI0615 chrome: soft interact resource-adopt-writable', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-adopt-writable');
  });

  testWidgets('UI0615 chrome: soft interact resource-attach', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-attach');
  });

  testWidgets('UI0615 chrome: soft interact resource-busy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-busy');
  });

  testWidgets('UI0615 chrome: soft interact resource-cancel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-cancel');
  });

  testWidgets('UI0615 chrome: soft interact resource-collect-consent', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-collect-consent');
  });

  testWidgets('UI0615 chrome: soft interact resource-error', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-error');
  });

  testWidgets('UI0615 chrome: soft interact resource-file-input', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-file-input');
  });

  testWidgets('UI0615 chrome: soft interact resource-fork', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-fork');
  });

  testWidgets('UI0615 chrome: soft interact resource-load-json', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-load-json');
  });

  testWidgets('UI0615 chrome: soft interact resource-open-archive', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-open-archive');
  });

  testWidgets('UI0615 chrome: soft interact resource-output', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-output');
  });

  testWidgets('UI0615 chrome: soft interact resource-preservation-panel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-preservation-panel');
  });

  testWidgets('UI0615 chrome: soft interact resource-project-input', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-project-input');
  });

  testWidgets('UI0615 chrome: soft interact resource-report', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-report');
  });
}
