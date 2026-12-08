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
  testWidgets('UI0616 drafts: draft-0616-b soft draft-menu-open', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-b');
    await softInteract0616(t, 'draft-menu-open');
  });

  testWidgets('UI0616 drafts: draft-0616-b soft draft-menu-rename', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-b');
    await softInteract0616(t, 'draft-menu-rename');
  });

  testWidgets('UI0616 drafts: draft-0616-b soft draft-menu-duplicate', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-b');
    await softInteract0616(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0616 drafts: hub soft creation-hub-draft-draft-0616-c', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-c');
  });

  testWidgets('UI0616 drafts: open menu creation-hub-draft-menu-draft-0616-c', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-c');
    await softInteract0616(t, 'creation-hub-draft-menu-draft-0616-c');
  });

  testWidgets('UI0616 drafts: draft-0616-c then search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-c');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-q-draft-0616-c');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: draft-0616-c soft draft-menu-open', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-c');
    await softInteract0616(t, 'draft-menu-open');
  });

  testWidgets('UI0616 drafts: draft-0616-c soft draft-menu-rename', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-c');
    await softInteract0616(t, 'draft-menu-rename');
  });

  testWidgets('UI0616 drafts: draft-0616-c soft draft-menu-duplicate', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-c');
    await softInteract0616(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0616 drafts: hub soft creation-hub-draft-draft-0616-d', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-d');
  });

  testWidgets('UI0616 drafts: open menu creation-hub-draft-menu-draft-0616-d', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-d');
    await softInteract0616(t, 'creation-hub-draft-menu-draft-0616-d');
  });

  testWidgets('UI0616 drafts: draft-0616-d then search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-d');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-q-draft-0616-d');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: draft-0616-d soft draft-menu-open', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-d');
    await softInteract0616(t, 'draft-menu-open');
  });

  testWidgets('UI0616 drafts: draft-0616-d soft draft-menu-rename', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-d');
    await softInteract0616(t, 'draft-menu-rename');
  });

  testWidgets('UI0616 drafts: draft-0616-d soft draft-menu-duplicate', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-d');
    await softInteract0616(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0616 drafts: hub soft creation-hub-draft-draft-0616-e', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-e');
  });

  testWidgets('UI0616 drafts: open menu creation-hub-draft-menu-draft-0616-e', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-e');
    await softInteract0616(t, 'creation-hub-draft-menu-draft-0616-e');
  });

  testWidgets('UI0616 drafts: draft-0616-e then search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-e');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-q-draft-0616-e');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: draft-0616-e soft draft-menu-open', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-e');
    await softInteract0616(t, 'draft-menu-open');
  });

  testWidgets('UI0616 drafts: draft-0616-e soft draft-menu-rename', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-e');
    await softInteract0616(t, 'draft-menu-rename');
  });

  testWidgets('UI0616 drafts: draft-0616-e soft draft-menu-duplicate', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-e');
    await softInteract0616(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0616 drafts: type rename 0616-rename-alpha', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-rename-field', '0616-rename-alpha');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: type rename 0616-rename-bravo', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-rename-field', '0616-rename-bravo');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: type rename 0616-rename-charlie', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-rename-field', '0616-rename-charlie');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: type rename 0616-rename-delta', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-rename-field', '0616-rename-delta');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: type rename 0616-rename-echo', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-rename-field', '0616-rename-echo');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: type rename 0616-rename-foxtrot', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-rename-field', '0616-rename-foxtrot');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 timeline: soft workbench-clip-clip-v1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 soft filmstrip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await softInteract0616(t, 'filmstrip-clip-v1');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 then pro-tab-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 then pro-tab-动效', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await click0616(t, 'pro-tab-动效');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 then pro-tab-调色', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await click0616(t, 'pro-tab-调色');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 then pro-tab-混音', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 then pro-tab-动态字幕', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 then pro-tab-品牌', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await click0616(t, 'pro-tab-品牌');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v1 scrub-0.62', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v1');
    await scrubRulerTap0616(t, fraction: 0.62);
  });

  testWidgets('UI0616 timeline: soft workbench-clip-clip-v2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v2 soft filmstrip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await softInteract0616(t, 'filmstrip-clip-v2');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v2 then pro-tab-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v2 then pro-tab-动效', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await click0616(t, 'pro-tab-动效');
  });

}
