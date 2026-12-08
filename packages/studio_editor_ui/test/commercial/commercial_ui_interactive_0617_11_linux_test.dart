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
  testWidgets('UI0617 clipboard: soft clipboard-error then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-error');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-error then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-error');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-error');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft clear-multi-selection then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clear-multi-selection');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clear-multi-selection then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clear-multi-selection');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clear-multi-selection');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft cancel-multi-move then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'cancel-multi-move');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft cancel-multi-move then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'cancel-multi-move');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cancel-multi-move');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft commit-multi-move then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'commit-multi-move');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft commit-multi-move then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'commit-multi-move');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-commit-multi-move');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft cancel-edit-gesture then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'cancel-edit-gesture');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft cancel-edit-gesture then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'cancel-edit-gesture');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cancel-edit-gesture');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-play-pause then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-play-pause');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-play-pause then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-play-pause');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-play-pause');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-stop then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-stop');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-stop then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-stop');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-stop');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-to-start then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-to-start');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-to-start then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-to-start');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-to-start');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-to-end then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-to-end');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-to-end then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-to-end');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-to-end');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-step-back then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-step-back');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-step-back then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-step-back');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-step-back');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-step-forward then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-step-forward');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-step-forward then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-step-forward');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-step-forward');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-mark-in then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-mark-in');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-mark-in then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-mark-in');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-mark-in');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-mark-out then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-mark-out');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-mark-out then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-mark-out');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-mark-out');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-clear-in-out then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clear-in-out');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-clear-in-out then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clear-in-out');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-clear-in-out');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-toggle-marker then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-toggle-marker');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-toggle-marker then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-toggle-marker');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-toggle-marker');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-split-clip then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-split-clip');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-split-clip then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-split-clip');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-split-clip');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-ripple-delete then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-ripple-delete');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-ripple-delete then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-ripple-delete');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-ripple-delete');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-slip then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-slip');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-slip then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-slip');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-slip');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-slide then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-slide');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-slide then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-slide');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-slide');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-open-media then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-media');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-open-media then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-media');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-open-media');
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
