import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0615 chrome: soft interact marker-follow-clip', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-follow-clip');
  });

  testWidgets('UI0615 chrome: soft interact marker-import-sidecar', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-import-sidecar');
  });

  testWidgets('UI0615 chrome: soft interact marker-make-absolute', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-make-absolute');
  });

  testWidgets('UI0615 chrome: soft interact marker-panel', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-panel');
  });

  testWidgets('UI0615 chrome: soft interact marker-ripple', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('marker-panel')).evaluate().isNotEmpty) {
      await click0615(t, 'marker-panel');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-captions');
    }
    await softInteract0615(t, 'marker-ripple');
  });

  testWidgets('UI0615 chrome: soft interact master-audio-mute', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-混音');
    await softInteract0615(t, 'master-audio-mute');
  });

  testWidgets('UI0615 chrome: soft interact motion-curve-canvas', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'motion-curve-canvas');
  });

  testWidgets('UI0615 chrome: soft interact motion-easing-preset', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'motion-easing-preset');
  });

  testWidgets('UI0615 chrome: soft interact motion-interpolation', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'motion-interpolation');
  });

  testWidgets('UI0615 chrome: soft interact motion-redo', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'motion-redo');
  });

  testWidgets('UI0615 chrome: soft interact motion-speed-toggle', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'motion-speed-toggle');
  });

  testWidgets('UI0615 chrome: soft interact motion-undo', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'motion-undo');
  });

  testWidgets('UI0615 chrome: soft interact move-ignore-links', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'move-ignore-links');
  });

  testWidgets('UI0615 chrome: soft interact multi-error', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'multi-error');
  });

  testWidgets('UI0615 chrome: soft interact multi-gesture-active', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'multi-gesture-active');
  });

  testWidgets('UI0615 chrome: soft interact multi-ghost-preview', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'multi-ghost-preview');
  });

  testWidgets('UI0615 chrome: soft interact multi-preview-busy', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'multi-preview-busy');
  });

  testWidgets('UI0615 chrome: soft interact multi-selection-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'multi-selection-status');
  });

  testWidgets('UI0615 chrome: soft interact name-checkpoint', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0615(t, 'workbench-open-settings');
    }
    await softInteract0615(t, 'name-checkpoint');
  });

  testWidgets('UI0615 chrome: soft interact offline-media-banner', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'offline-media-banner');
  });

  testWidgets('UI0615 chrome: soft interact opacity-gesture-slider', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'opacity-gesture-slider');
  });

  testWidgets('UI0615 chrome: soft interact opacity-keyframe-hold', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动效');
    await softInteract0615(t, 'opacity-keyframe-hold');
  });

  testWidgets('UI0615 chrome: soft interact operation-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'operation-status');
  });

  testWidgets('UI0615 chrome: soft interact pause-timeline', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pause-timeline');
  });

  testWidgets('UI0615 chrome: soft interact peer-adopt-hash', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'peer-adopt-hash');
  });

  testWidgets('UI0615 chrome: soft interact peer-adopt-video', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'peer-adopt-video');
  });

  testWidgets('UI0615 chrome: soft interact persistence-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'persistence-status');
  });

  testWidgets('UI0615 chrome: soft interact play-timeline', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'play-timeline');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-budget', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-budget');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-fps', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-fps');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-prefetch', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-prefetch');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-prerender', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-prerender');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-quality', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-quality');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-rate-status', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-rate-status');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-scheduler', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-scheduler');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-source', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-source');
  });

  testWidgets('UI0615 chrome: soft interact playback-perf-hud-strip', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'playback-perf-hud-strip');
  });

  testWidgets('UI0615 chrome: soft interact pointer-feedback', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-feedback');
  });

  testWidgets('UI0615 chrome: soft interact pointer-gesture-active', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-gesture-active');
  });

  testWidgets('UI0615 chrome: soft interact pointer-native-ghost', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'pointer-native-ghost');
  });
}
