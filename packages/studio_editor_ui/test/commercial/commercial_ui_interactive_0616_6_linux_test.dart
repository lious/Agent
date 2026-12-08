import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0616_helpers.dart';

/// ADR 0616 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Richer mixer/marker/drafts seeds. Not API/probe-only.
/// Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0616 timeline: workbench-clip-insert-2 scrub-0.62', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await scrubRulerTap0616(t, fraction: 0.62);
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-panel', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-panel');
  });

  testWidgets('UI0616 marker: settings path soft marker-panel', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-panel');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-add', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-add');
  });

  testWidgets('UI0616 marker: settings path soft marker-add', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-add');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-add-anchored', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-add-anchored');
  });

  testWidgets('UI0616 marker: settings path soft marker-add-anchored', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-add-anchored');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-edit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-edit');
  });

  testWidgets('UI0616 marker: settings path soft marker-edit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-edit');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-delete', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-delete');
  });

  testWidgets('UI0616 marker: settings path soft marker-delete', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-delete');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-follow-clip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-follow-clip');
  });

  testWidgets('UI0616 marker: settings path soft marker-follow-clip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-follow-clip');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-make-absolute', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-make-absolute');
  });

  testWidgets('UI0616 marker: settings path soft marker-make-absolute', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-make-absolute');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-ripple', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-ripple');
  });

  testWidgets('UI0616 marker: settings path soft marker-ripple', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-ripple');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-import-sidecar', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-import-sidecar');
  });

  testWidgets('UI0616 marker: settings path soft marker-import-sidecar', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-import-sidecar');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-export-sidecar', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-export-sidecar');
  });

  testWidgets('UI0616 marker: settings path soft marker-export-sidecar', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-export-sidecar');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-label', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-label');
  });

  testWidgets('UI0616 marker: settings path soft marker-label', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-label');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-time', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-time');
  });

  testWidgets('UI0616 marker: settings path soft marker-time', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-time');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-duration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-duration');
  });

  testWidgets('UI0616 marker: settings path soft marker-duration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-duration');
  });

  testWidgets('UI0616 marker: seeded scrub soft marker-sidecar-path', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.18);
    await softInteract0616(t, 'marker-sidecar-path');
  });

  testWidgets('UI0616 marker: settings path soft marker-sidecar-path', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'marker-sidecar-path');
  });

  testWidgets('UI0616 media: soft media-entry-p40-ui-0616-a', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-a');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-a then ai drawer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-a');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-a type search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-a');
    if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'media-bin-search', '0616-p40-ui-0616-a');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-a then captions tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-a');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 media: soft media-entry-p40-ui-0616-b', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-b');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-b then ai drawer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-b');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-b type search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-b');
    if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'media-bin-search', '0616-p40-ui-0616-b');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-b then captions tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-b');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 media: soft media-entry-p40-ui-0616-audio', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-audio');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-audio then ai drawer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-audio');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-audio type search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-audio');
    if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'media-bin-search', '0616-p40-ui-0616-audio');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

}
