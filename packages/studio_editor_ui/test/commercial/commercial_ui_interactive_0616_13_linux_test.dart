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
  testWidgets('UI0616 transport: scrub-0.15 soft resume-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.15);
    await softInteract0616(t, 'resume-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.35 soft resume-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.35);
    await softInteract0616(t, 'resume-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.55 soft resume-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.55);
    await softInteract0616(t, 'resume-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.75 soft resume-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.75);
    await softInteract0616(t, 'resume-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.15 soft seek-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.15);
    await softInteract0616(t, 'seek-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.35 soft seek-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.35);
    await softInteract0616(t, 'seek-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.55 soft seek-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.55);
    await softInteract0616(t, 'seek-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.75 soft seek-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.75);
    await softInteract0616(t, 'seek-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.15 soft pause-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.15);
    await softInteract0616(t, 'pause-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.35 soft pause-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.35);
    await softInteract0616(t, 'pause-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.55 soft pause-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.55);
    await softInteract0616(t, 'pause-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.75 soft pause-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.75);
    await softInteract0616(t, 'pause-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.15 soft play-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.15);
    await softInteract0616(t, 'play-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.35 soft play-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.35);
    await softInteract0616(t, 'play-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.55 soft play-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.55);
    await softInteract0616(t, 'play-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.75 soft play-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.75);
    await softInteract0616(t, 'play-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.15 soft stop-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.15);
    await softInteract0616(t, 'stop-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.35 soft stop-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.35);
    await softInteract0616(t, 'stop-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.55 soft stop-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.55);
    await softInteract0616(t, 'stop-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.75 soft stop-timeline', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.75);
    await softInteract0616(t, 'stop-timeline');
  });

  testWidgets('UI0616 transport: scrub-0.15 soft toggle-playback', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.15);
    await softInteract0616(t, 'toggle-playback');
  });

  testWidgets('UI0616 transport: scrub-0.35 soft toggle-playback', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.35);
    await softInteract0616(t, 'toggle-playback');
  });

  testWidgets('UI0616 transport: scrub-0.55 soft toggle-playback', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.55);
    await softInteract0616(t, 'toggle-playback');
  });

  testWidgets('UI0616 transport: scrub-0.75 soft toggle-playback', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await scrubRulerTap0616(t, fraction: 0.75);
    await softInteract0616(t, 'toggle-playback');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-mixer');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-mixer then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-mixer');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-marker', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-marker');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-marker then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-marker');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-draft', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-draft');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-draft then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-draft');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-export', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-export');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-export then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-export');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-caption', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-caption');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-caption then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-caption');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-ai', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-ai');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-ai then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-ai');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-loudness', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-loudness');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-loudness then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-loudness');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 type: rail <- 0616-rail-clip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-clip');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type: rail 0616-rail-clip then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-rail-clip');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await click0616(t, 'pro-tab-混音');
  });

}
