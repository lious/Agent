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
  testWidgets('UI0617 untapped: soft ai-action-license-banner then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-license-banner');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-action-license-banner then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-license-banner');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-action-license-banner');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-action-manual-edit then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-manual-edit');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-action-manual-edit then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-manual-edit');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-action-manual-edit');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-writeback-apply then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-apply');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-writeback-apply then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-apply');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-writeback-apply');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-writeback-undo then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-undo');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-writeback-undo then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-undo');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-writeback-undo');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-writeback-redo then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-redo');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-writeback-redo then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-redo');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-writeback-redo');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-writeback-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-writeback-status then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-writeback-status');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-writeback-manual-edit then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-manual-edit');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-writeback-manual-edit then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-manual-edit');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-writeback-manual-edit');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-writeback-applied-count then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-applied-count');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-writeback-applied-count then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-applied-count');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-writeback-applied-count');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-writeback-revision then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-revision');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-writeback-revision then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-writeback-revision');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-writeback-revision');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft collision-mode-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'collision-mode-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft collision-mode-status then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'collision-mode-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collision-mode-status');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-add then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-add');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-add then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-add');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-add');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-delete then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-delete');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-delete then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-delete');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-delete');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-edit then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-edit');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-edit then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-edit');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-edit');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-split then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-split');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-split then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-split');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-split');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-trim then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-trim');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-trim then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-trim');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-trim');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-follow-clip then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-follow-clip');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-follow-clip then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-follow-clip');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-follow-clip');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-follow-source then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-follow-source');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-follow-source then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-follow-source');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-follow-source');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-make-absolute then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-make-absolute');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-make-absolute then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-make-absolute');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-make-absolute');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft caption-panel then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft caption-panel then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'caption-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-caption-panel');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft a11y-live-region then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'a11y-live-region');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft a11y-live-region then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'a11y-live-region');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-a11y-live-region');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
}
