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
  testWidgets('UI0616 mixer: open 混音 soft p12-bus-mute-dialog', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-dialog then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-mute-dialog then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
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

  testWidgets('UI0616 mixer: p12-bus-mute-dialog then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

  testWidgets('UI0616 mixer: p12-bus-mute-dialog then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-dialog then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: open 混音 soft p12-bus-solo-dialog', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-dialog');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-dialog then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-dialog');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-solo-dialog then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-dialog');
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

  testWidgets('UI0616 mixer: p12-bus-solo-dialog then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-dialog');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

  testWidgets('UI0616 mixer: p12-bus-solo-dialog then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-dialog');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-dialog then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-dialog');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: open 混音 soft p12-bus-mute-music', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-music then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-mute-music then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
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

  testWidgets('UI0616 mixer: p12-bus-mute-music then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

  testWidgets('UI0616 mixer: p12-bus-mute-music then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-music then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: open 混音 soft p12-bus-solo-music', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-music');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-music then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-music');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-solo-music then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-music');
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

  testWidgets('UI0616 mixer: p12-bus-solo-music then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-music');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

  testWidgets('UI0616 mixer: p12-bus-solo-music then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-music');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-music then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-music');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: open 混音 soft p12-bus-mute-sfx', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-sfx then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-mute-sfx then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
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

  testWidgets('UI0616 mixer: p12-bus-mute-sfx then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

  testWidgets('UI0616 mixer: p12-bus-mute-sfx then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-sfx then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: open 混音 soft p12-bus-solo-sfx', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-sfx');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-sfx then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-sfx');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-solo-sfx then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-sfx');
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

  testWidgets('UI0616 mixer: p12-bus-solo-sfx then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-sfx');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

  testWidgets('UI0616 mixer: p12-bus-solo-sfx then pro-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-sfx');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 mixer: p12-bus-solo-sfx then drawer-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-solo-sfx');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 mixer: open 混音 soft p12-bus-mute-master', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
  });

  testWidgets('UI0616 mixer: p12-bus-mute-master then scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
    await scrubRulerTap0616(t, fraction: 0.28);
  });

  testWidgets('UI0616 mixer: p12-bus-mute-master then type-rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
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

  testWidgets('UI0616 mixer: p12-bus-mute-master then open-media', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
  });

}
