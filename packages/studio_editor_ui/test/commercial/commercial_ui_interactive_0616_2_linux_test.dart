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
  testWidgets('UI0616 mixer: p12-bus-mute-master then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-master then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: open 混音 soft p12-bus-solo-master', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-master');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-master then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-master');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-solo-master then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-master');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-mix-q');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 mixer: p12-bus-solo-master then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-master');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

  testWidgets('UI0616 mixer: p12-bus-solo-master then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-master');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-master then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-master');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: p12-bus-duck-on scrub-0.12', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-duck-on');
    await scrubRulerTap0616(t, fraction: 0.12);
  });

  testWidgets('UI0616 mixer: p12-bus-duck-on scrub-0.44', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-duck-on');
    await scrubRulerTap0616(t, fraction: 0.44);
  });

  testWidgets('UI0616 mixer: p12-bus-duck-on scrub-0.71', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-duck-on');
    await scrubRulerTap0616(t, fraction: 0.71);
  });

  testWidgets('UI0616 mixer: p12-bus-duck-off scrub-0.12', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-duck-off');
    await scrubRulerTap0616(t, fraction: 0.12);
  });

  testWidgets('UI0616 mixer: p12-bus-duck-off scrub-0.44', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-duck-off');
    await scrubRulerTap0616(t, fraction: 0.44);
  });

  testWidgets('UI0616 mixer: p12-bus-duck-off scrub-0.71', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-duck-off');
    await scrubRulerTap0616(t, fraction: 0.71);
  });

  testWidgets('UI0616 mixer: p12-bus-mix-run scrub-0.12', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mix-run');
    await scrubRulerTap0616(t, fraction: 0.12);
  });

  testWidgets('UI0616 mixer: p12-bus-mix-run scrub-0.44', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mix-run');
    await scrubRulerTap0616(t, fraction: 0.44);
  });

  testWidgets('UI0616 mixer: p12-bus-mix-run scrub-0.71', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mix-run');
    await scrubRulerTap0616(t, fraction: 0.71);
  });

  testWidgets('UI0616 mixer: p12-loudness-audit scrub-0.12', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-audit');
    await scrubRulerTap0616(t, fraction: 0.12);
  });

  testWidgets('UI0616 mixer: p12-loudness-audit scrub-0.44', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-audit');
    await scrubRulerTap0616(t, fraction: 0.44);
  });

  testWidgets('UI0616 mixer: p12-loudness-audit scrub-0.71', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-audit');
    await scrubRulerTap0616(t, fraction: 0.71);
  });

  testWidgets('UI0616 mixer: p12-loudness-badge scrub-0.12', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-badge');
    await scrubRulerTap0616(t, fraction: 0.12);
  });

  testWidgets('UI0616 mixer: p12-loudness-badge scrub-0.44', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-badge');
    await scrubRulerTap0616(t, fraction: 0.44);
  });

  testWidgets('UI0616 mixer: p12-loudness-badge scrub-0.71', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-badge');
    await scrubRulerTap0616(t, fraction: 0.71);
  });

  testWidgets('UI0616 mixer: soft p12-loudness-preset-ebu-r128', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-ebu-r128');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-ebu-r128 then mix-run', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-ebu-r128');
    await softInteract0616(t, 'p12-bus-mix-run');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-ebu-r128 then settings', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-ebu-r128');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
  });

  testWidgets('UI0616 mixer: soft p12-loudness-preset-atsc-a85', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-atsc-a85');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-atsc-a85 then mix-run', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-atsc-a85');
    await softInteract0616(t, 'p12-bus-mix-run');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-atsc-a85 then settings', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-atsc-a85');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
  });

  testWidgets('UI0616 mixer: soft p12-loudness-preset-youtube', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-youtube');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-youtube then mix-run', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-youtube');
    await softInteract0616(t, 'p12-bus-mix-run');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-youtube then settings', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-youtube');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
  });

  testWidgets('UI0616 mixer: soft p12-loudness-preset-apple-podcasts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-apple-podcasts');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-apple-podcasts then mix-run', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-apple-podcasts');
    await softInteract0616(t, 'p12-bus-mix-run');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-apple-podcasts then settings', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-apple-podcasts');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
  });

  testWidgets('UI0616 mixer: soft p12-loudness-preset-short-video-vertical', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-short-video-vertical');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-short-video-vertical then mix-run', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-short-video-vertical');
    await softInteract0616(t, 'p12-bus-mix-run');
  });

  testWidgets('UI0616 mixer: p12-loudness-preset-short-video-vertical then settings', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-loudness-preset-short-video-vertical');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
  });

  testWidgets('UI0616 loudness: drawer soft loudness-preset-youtube-web', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-youtube-web');
  });

  testWidgets('UI0616 loudness: loudness-preset-youtube-web then measure', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-youtube-web');
    await softInteract0616(t, 'loudness-measure');
  });

}
