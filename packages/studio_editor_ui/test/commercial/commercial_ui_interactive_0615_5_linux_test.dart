import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0615 chrome: soft interact resource-save-archive', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-save-archive');
  });

  testWidgets('UI0615 chrome: soft interact resource-save-json', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-save-json');
  });

  testWidgets('UI0615 chrome: soft interact resource-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'resource-status');
  });

  testWidgets('UI0615 chrome: soft interact restore-archive', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'restore-archive');
  });

  testWidgets('UI0615 chrome: soft interact resume-timeline', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'resume-timeline');
  });

  testWidgets('UI0615 chrome: soft interact review-history-retention', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'review-history-retention');
  });

  testWidgets('UI0615 chrome: soft interact ripple-close-duration', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-close-duration');
  });

  testWidgets('UI0615 chrome: soft interact ripple-close-range', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-close-range');
  });

  testWidgets('UI0615 chrome: soft interact ripple-close-start', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-close-start');
  });

  testWidgets('UI0615 chrome: soft interact ripple-delete', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-delete');
  });

  testWidgets('UI0615 chrome: soft interact ripple-trim', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-trim');
  });

  testWidgets('UI0615 chrome: soft interact ripple-trim-in', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-trim-in');
  });

  testWidgets('UI0615 chrome: soft interact ripple-trim-in-lengthen', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-trim-in-lengthen');
  });

  testWidgets('UI0615 chrome: soft interact ripple-trim-out-lengthen', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'ripple-trim-out-lengthen');
  });

  testWidgets('UI0615 chrome: soft interact save-archive', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'save-archive');
  });

  testWidgets('UI0615 chrome: soft interact save-managed', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'save-managed');
  });

  testWidgets('UI0615 chrome: soft interact save-master-audio', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-混音');
    await softInteract0615(t, 'save-master-audio');
  });

  testWidgets('UI0615 chrome: soft interact schema-inspector', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'schema-inspector');
  });

  testWidgets('UI0615 chrome: soft interact seek-source-frame', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'seek-source-frame');
  });

  testWidgets('UI0615 chrome: soft interact seek-timeline', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'seek-timeline');
  });

  testWidgets('UI0615 chrome: soft interact set-dissolve', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'set-dissolve');
  });

  testWidgets('UI0615 chrome: soft interact set-luma-wipe', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'set-luma-wipe');
  });

  testWidgets('UI0615 chrome: soft interact set-opacity-keyframe', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'set-opacity-keyframe');
  });

  testWidgets('UI0615 chrome: soft interact set-transform-keyframe', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'set-transform-keyframe');
  });

  testWidgets('UI0615 chrome: soft interact snap-decision', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'snap-decision');
  });

  testWidgets('UI0615 chrome: soft interact snap-ruler', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'snap-ruler');
  });

  testWidgets('UI0615 chrome: soft interact snap-settings', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'snap-settings');
  });

  testWidgets('UI0615 chrome: soft interact source-preview', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'source-preview');
  });

  testWidgets('UI0615 chrome: soft interact stop-timeline', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'stop-timeline');
  });

  testWidgets('UI0615 chrome: soft interact storage-budget-panel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'storage-budget-panel');
  });

  testWidgets('UI0615 chrome: soft interact storage-byte-limit', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'storage-byte-limit');
  });

  testWidgets('UI0615 chrome: soft interact storage-inventory', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'storage-inventory');
  });

  testWidgets('UI0615 chrome: soft interact studio-workbench-shell', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'studio-workbench-shell');
  });

  testWidgets('UI0615 chrome: soft interact timeline-audio-clock', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'timeline-audio-clock');
  });

  testWidgets('UI0615 chrome: soft interact timeline-preview', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'timeline-preview');
  });

  testWidgets('UI0615 chrome: soft interact timeline-snap-guide', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'timeline-snap-guide');
  });

  testWidgets('UI0615 chrome: soft interact timeline-video-enabled', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'timeline-video-enabled');
  });

  testWidgets('UI0615 chrome: soft interact timeline-video-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'timeline-video-status');
  });

  testWidgets('UI0615 chrome: soft interact transform-keyframe-hold', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'transform-keyframe-hold');
  });

  testWidgets('UI0615 chrome: soft interact unlink-persistent-audio', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-混音');
    await softInteract0615(t, 'unlink-persistent-audio');
  });
}
