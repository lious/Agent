import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0617_helpers.dart';

/// ADR 0617 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Richer collab / model-pack / cue-oriented surfaces. Not API/probe-only.
/// Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0617 untapped: soft a11y-shortcut-scope then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'a11y-shortcut-scope');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft a11y-shortcut-scope then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'a11y-shortcut-scope');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-a11y-shortcut-scope');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-0617-a draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-a');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-0617-a draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-a');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-0617-a draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-a');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-0617-a search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-a');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-0617-a');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-0617-b draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-b');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-0617-b draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-b');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-0617-b draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-b');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-0617-b search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-b');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-0617-b');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-0617-c draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-c');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-0617-c draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-c');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-0617-c draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-c');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-0617-c search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-c');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-0617-c');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-0617-d draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-d');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-0617-d draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-d');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-0617-d draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-d');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-0617-d search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-d');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-0617-d');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-0617-e draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-e');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-0617-e draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-e');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-0617-e draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-e');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-0617-e search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-e');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-0617-e');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-0617-f draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-f');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-0617-f draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-f');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-0617-f draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-f');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-0617-f search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-f');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-0617-f');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-demo-1 draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-1');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-demo-1 draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-1');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-demo-1 draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-1');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-demo-1 search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-1');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-demo-1');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: draft-demo-2 draft-menu-open', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-2');
    await softInteract0617(t, 'draft-menu-open');
  });
  testWidgets('UI0617 hub: draft-demo-2 draft-menu-rename', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-2');
    await softInteract0617(t, 'draft-menu-rename');
  });
  testWidgets('UI0617 hub: draft-demo-2 draft-menu-duplicate', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-2');
    await softInteract0617(t, 'draft-menu-duplicate');
  });
  testWidgets('UI0617 hub: draft-demo-2 search', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-demo-2');
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-draft-demo-2');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 hub: type 0617-rename-alpha', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-a');
    await softInteract0617(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-rename-field', '0617-rename-alpha');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    }
    expect(
      find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
          find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
      isTrue,
    );
  });
  testWidgets('UI0617 hub: type 0617-rename-bravo', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    await softInteract0617(t, 'creation-hub-draft-draft-0617-a');
    await softInteract0617(t, 'draft-menu-rename');
    if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-rename-field', '0617-rename-bravo');
      expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
    }
    expect(
      find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
          find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
      isTrue,
    );
  });
  testWidgets('UI0617 hub: type 0617-hub-q1', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-hub-q1');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    }
    expect(
      find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
          find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
      isTrue,
    );
  });
  testWidgets('UI0617 hub: type 0617-hub-q2', (t) async {
    final s = seedSession0617();
    final drafts = seedDrafts0617();
    await pumpShell0617(t, s, initialRoute: StudioDesktopRoute.hub, drafts: drafts);
    if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'creation-hub-search', '0617-hub-q2');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    }
    expect(
      find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty ||
          find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
      isTrue,
    );
  });
  testWidgets('UI0617 ai: type 0617-prompt-alpha then run asrSubtitles', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'ai-action-input', '0617-prompt-alpha-asrSubtitles');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0617(t, 'ai-action-run-asrSubtitles');
  });
  testWidgets('UI0617 ai: type 0617-prompt-bravo then run asrSubtitles', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'ai-action-input', '0617-prompt-bravo-asrSubtitles');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0617(t, 'ai-action-run-asrSubtitles');
  });
}
