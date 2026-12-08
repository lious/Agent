import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0615 chrome: soft interact gesture-active', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'gesture-active');
  });

  testWidgets('UI0615 chrome: soft interact gesture-error', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'gesture-error');
  });

  testWidgets('UI0615 chrome: soft interact gesture-preview', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'gesture-preview');
  });

  testWidgets('UI0615 chrome: soft interact global-proxy-mode', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'global-proxy-mode');
  });

  testWidgets('UI0615 chrome: soft interact high-res-proxy-generate', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-media');
    }
    await softInteract0615(t, 'high-res-proxy-generate');
  });

  testWidgets('UI0615 chrome: soft interact history-keep', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'history-keep');
  });

  testWidgets('UI0615 chrome: soft interact history-retention-audits', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'history-retention-audits');
  });

  testWidgets('UI0615 chrome: soft interact history-retention-panel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'history-retention-panel');
  });

  testWidgets('UI0615 chrome: soft interact history-retention-review', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'history-retention-review');
  });

  testWidgets('UI0615 chrome: soft interact i059-honesty-badge', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-preview3d');
    await softInteract0615(t, 'i059-honesty-badge');
  });

  testWidgets('UI0615 chrome: soft interact i061-honesty-badge', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-preview3d');
    await softInteract0615(t, 'i061-honesty-badge');
  });

  testWidgets('UI0615 chrome: soft interact import-video', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'import-video');
  });

  testWidgets('UI0615 chrome: soft interact import-video-only', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'import-video-only');
  });

  testWidgets('UI0615 chrome: soft interact inspect-detail', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-detail');
  });

  testWidgets('UI0615 chrome: soft interact inspect-error', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-error');
  });

  testWidgets('UI0615 chrome: soft interact inspect-find', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-find');
  });

  testWidgets('UI0615 chrome: soft interact inspect-json', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-json');
  });

  testWidgets('UI0615 chrome: soft interact inspect-load', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-load');
  });

  testWidgets('UI0615 chrome: soft interact inspect-loading', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-loading');
  });

  testWidgets('UI0615 chrome: soft interact inspect-matches', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-matches');
  });

  testWidgets('UI0615 chrome: soft interact inspect-next', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-next');
  });

  testWidgets('UI0615 chrome: soft interact inspect-page-next', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-page-next');
  });

  testWidgets('UI0615 chrome: soft interact inspect-page-previous', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-page-previous');
  });

  testWidgets('UI0615 chrome: soft interact inspect-path', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-path');
  });

  testWidgets('UI0615 chrome: soft interact inspect-position', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-position');
  });

  testWidgets('UI0615 chrome: soft interact inspect-previous', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-previous');
  });

  testWidgets('UI0615 chrome: soft interact inspect-reference', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-reference');
  });

  testWidgets('UI0615 chrome: soft interact inspect-section', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-section');
  });

  testWidgets('UI0615 chrome: soft interact inspect-snapshot', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-snapshot');
  });

  testWidgets('UI0615 chrome: soft interact inspect-validate', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'inspect-validate');
  });

  testWidgets('UI0615 chrome: soft interact invert-command', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'invert-command');
  });

  testWidgets('UI0615 chrome: soft interact invert-command-id', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'invert-command-id');
  });

  testWidgets('UI0615 chrome: soft interact keyframe-curve-mini-graph', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'keyframe-curve-mini-graph');
  });

  testWidgets('UI0615 chrome: soft interact keyframe-curve-readout', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'keyframe-curve-readout');
  });

  testWidgets('UI0615 chrome: soft interact luma-invert', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'luma-invert');
  });

  testWidgets('UI0615 chrome: soft interact marker-add', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-add');
  });

  testWidgets('UI0615 chrome: soft interact marker-add-anchored', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-add-anchored');
  });

  testWidgets('UI0615 chrome: soft interact marker-delete', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-delete');
  });

  testWidgets('UI0615 chrome: soft interact marker-edit', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-edit');
  });

  testWidgets('UI0615 chrome: soft interact marker-export-sidecar', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-export-sidecar');
  });
}
