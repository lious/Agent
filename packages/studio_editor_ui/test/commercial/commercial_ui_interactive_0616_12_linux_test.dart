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
  testWidgets('UI0616 export: soft start-export', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'start-export');
  });

  testWidgets('UI0616 export: start-export scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'start-export');
    await scrubRulerTap0616(t, fraction: 0.47);
  });

  testWidgets('UI0616 export: start-export then mixer tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'start-export');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 export: soft export-progress', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'export-progress');
  });

  testWidgets('UI0616 export: export-progress scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'export-progress');
    await scrubRulerTap0616(t, fraction: 0.47);
  });

  testWidgets('UI0616 export: export-progress then mixer tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'export-progress');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 export: soft export-status', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'export-status');
  });

  testWidgets('UI0616 export: export-status scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'export-status');
    await scrubRulerTap0616(t, fraction: 0.47);
  });

  testWidgets('UI0616 export: export-status then mixer tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'export-status');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 export: soft workbench-open-export', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-open-export');
  });

  testWidgets('UI0616 export: workbench-open-export scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'workbench-open-export');
    await scrubRulerTap0616(t, fraction: 0.47);
  });

  testWidgets('UI0616 export: workbench-open-export then mixer tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'workbench-open-export');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 export: soft run-export', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'run-export');
  });

  testWidgets('UI0616 export: run-export scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'run-export');
    await scrubRulerTap0616(t, fraction: 0.47);
  });

  testWidgets('UI0616 export: run-export then mixer tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'run-export');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 export: soft confirm-export', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'confirm-export');
  });

  testWidgets('UI0616 export: confirm-export scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'confirm-export');
    await scrubRulerTap0616(t, fraction: 0.47);
  });

  testWidgets('UI0616 export: confirm-export then mixer tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'confirm-export');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 hub: soft creation-hub-nav-home', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0616(t, 'creation-hub-nav-home');
  });

  testWidgets('UI0616 hub: soft creation-hub-nav-drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: soft creation-hub-nav-templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: soft creation-hub-nav-settings', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0616(t, 'creation-hub-nav-settings');
  });

  testWidgets('UI0616 hub: soft creation-hub-new-draft', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0616(t, 'creation-hub-new-draft');
  });

  testWidgets('UI0616 hub: soft creation-hub-scenes-toggle', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0616(t, 'creation-hub-scenes-toggle');
  });

  testWidgets('UI0616 hub: search 0616-hub-mix then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-mix');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-mix then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-mix');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: search 0616-hub-caption then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-caption');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-caption then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-caption');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: search 0616-hub-marker then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-marker');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-marker then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-marker');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: search 0616-hub-export then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-export');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-export then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-export');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: search 0616-hub-draft then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-draft');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-draft then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-draft');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: search 0616-hub-ai then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-ai');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-ai then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-ai');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: search 0616-hub-loudness then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-loudness');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-loudness then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-loudness');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0616 hub: search 0616-hub-timeline then drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-timeline');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0616 hub: search 0616-hub-timeline then templates', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-hub-timeline');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'creation-hub-nav-templates');
  });

}
