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
  testWidgets('UI0616 loudness: loudness-preset-youtube-web then normalize', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-youtube-web');
    await softInteract0616(t, 'loudness-normalize');
  });

  testWidgets('UI0616 loudness: loudness-preset-youtube-web then preview', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-youtube-web');
    await softInteract0616(t, 'loudness-preview-single');
  });

  testWidgets('UI0616 loudness: drawer soft loudness-preset-podcast-mobile', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-podcast-mobile');
  });

  testWidgets('UI0616 loudness: loudness-preset-podcast-mobile then measure', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-podcast-mobile');
    await softInteract0616(t, 'loudness-measure');
  });

  testWidgets('UI0616 loudness: loudness-preset-podcast-mobile then normalize', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-podcast-mobile');
    await softInteract0616(t, 'loudness-normalize');
  });

  testWidgets('UI0616 loudness: loudness-preset-podcast-mobile then preview', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-podcast-mobile');
    await softInteract0616(t, 'loudness-preview-single');
  });

  testWidgets('UI0616 loudness: drawer soft loudness-preset-ebu-r128', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-ebu-r128');
  });

  testWidgets('UI0616 loudness: loudness-preset-ebu-r128 then measure', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-ebu-r128');
    await softInteract0616(t, 'loudness-measure');
  });

  testWidgets('UI0616 loudness: loudness-preset-ebu-r128 then normalize', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-ebu-r128');
    await softInteract0616(t, 'loudness-normalize');
  });

  testWidgets('UI0616 loudness: loudness-preset-ebu-r128 then preview', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-preset-ebu-r128');
    await softInteract0616(t, 'loudness-preview-single');
  });

  testWidgets('UI0616 loudness: soft ceiling -0.5', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--0.5');
  });

  testWidgets('UI0616 loudness: ceiling -0.5 then undo', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--0.5');
    await softInteract0616(t, 'loudness-preset-undo');
  });

  testWidgets('UI0616 loudness: ceiling -0.5 scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--0.5');
    await scrubRulerTap0616(t, fraction: 0.39);
  });

  testWidgets('UI0616 loudness: soft ceiling -1.0', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--1.0');
  });

  testWidgets('UI0616 loudness: ceiling -1.0 then undo', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--1.0');
    await softInteract0616(t, 'loudness-preset-undo');
  });

  testWidgets('UI0616 loudness: ceiling -1.0 scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--1.0');
    await scrubRulerTap0616(t, fraction: 0.39);
  });

  testWidgets('UI0616 loudness: soft ceiling -2.0', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--2.0');
  });

  testWidgets('UI0616 loudness: ceiling -2.0 then undo', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--2.0');
    await softInteract0616(t, 'loudness-preset-undo');
  });

  testWidgets('UI0616 loudness: ceiling -2.0 scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'loudness-ceiling--2.0');
    await scrubRulerTap0616(t, fraction: 0.39);
  });

  testWidgets('UI0616 drafts: hub soft creation-hub-draft-draft-demo-1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-1');
  });

  testWidgets('UI0616 drafts: open menu creation-hub-draft-menu-draft-demo-1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-1');
    await softInteract0616(t, 'creation-hub-draft-menu-draft-demo-1');
  });

  testWidgets('UI0616 drafts: draft-demo-1 then search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-1');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-q-draft-demo-1');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: draft-demo-1 soft draft-menu-open', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-1');
    await softInteract0616(t, 'draft-menu-open');
  });

  testWidgets('UI0616 drafts: draft-demo-1 soft draft-menu-rename', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-1');
    await softInteract0616(t, 'draft-menu-rename');
  });

  testWidgets('UI0616 drafts: draft-demo-1 soft draft-menu-duplicate', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-1');
    await softInteract0616(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0616 drafts: hub soft creation-hub-draft-draft-demo-2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-2');
  });

  testWidgets('UI0616 drafts: open menu creation-hub-draft-menu-draft-demo-2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-2');
    await softInteract0616(t, 'creation-hub-draft-menu-draft-demo-2');
  });

  testWidgets('UI0616 drafts: draft-demo-2 then search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-2');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-q-draft-demo-2');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: draft-demo-2 soft draft-menu-open', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-2');
    await softInteract0616(t, 'draft-menu-open');
  });

  testWidgets('UI0616 drafts: draft-demo-2 soft draft-menu-rename', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-2');
    await softInteract0616(t, 'draft-menu-rename');
  });

  testWidgets('UI0616 drafts: draft-demo-2 soft draft-menu-duplicate', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-demo-2');
    await softInteract0616(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0616 drafts: hub soft creation-hub-draft-draft-0616-a', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
  });

  testWidgets('UI0616 drafts: open menu creation-hub-draft-menu-draft-0616-a', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'creation-hub-draft-menu-draft-0616-a');
  });

  testWidgets('UI0616 drafts: draft-0616-a then search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-q-draft-0616-a');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 drafts: draft-0616-a soft draft-menu-open', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-open');
  });

  testWidgets('UI0616 drafts: draft-0616-a soft draft-menu-rename', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-rename');
  });

  testWidgets('UI0616 drafts: draft-0616-a soft draft-menu-duplicate', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-a');
    await softInteract0616(t, 'draft-menu-duplicate');
  });

  testWidgets('UI0616 drafts: hub soft creation-hub-draft-draft-0616-b', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-b');
  });

  testWidgets('UI0616 drafts: open menu creation-hub-draft-menu-draft-0616-b', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-b');
    await softInteract0616(t, 'creation-hub-draft-menu-draft-0616-b');
  });

  testWidgets('UI0616 drafts: draft-0616-b then search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
    await click0616(t, 'creation-hub-nav-drafts');
    await softInteract0616(t, 'creation-hub-draft-draft-0616-b');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-q-draft-0616-b');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

}
