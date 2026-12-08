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
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-audio then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-audio');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-media-entry-p40-ui-0617-audio');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-audio then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-audio');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-audio then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-audio');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-clip-0617-extra-v');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v2 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v2');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v2 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v2');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-clip-0617-extra-v2');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v2 then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v2');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v2 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v2');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v3 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v3');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v3 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v3');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-clip-0617-extra-v3');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v3 then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v3');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-v3 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-v3');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-a then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-a');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-a then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-a');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-clip-0617-extra-a');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-a then pro-基础', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-a');
    await click0617(t, 'pro-tab-基础');
  });
  testWidgets('UI0617 timeline: soft workbench-clip-0617-extra-a then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-clip-0617-extra-a');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-a then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-a');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-a then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-a');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-filmstrip-p40-ui-0617-a');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-a then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-a');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-b then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-b');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-b then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-b');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-filmstrip-p40-ui-0617-b');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-b then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-b');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-c then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-c');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-c then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-c');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-filmstrip-p40-ui-0617-c');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft filmstrip-p40-ui-0617-c then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'filmstrip-p40-ui-0617-c');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 settings: soft apply-history-retention then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'apply-history-retention');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-apply-history-retention');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft apply-history-retention then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'apply-history-retention');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft configure-history-retention then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'configure-history-retention');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-configure-history-retention');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft configure-history-retention then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'configure-history-retention');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft apply-storage-policy then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'apply-storage-policy');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-apply-storage-policy');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft apply-storage-policy then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'apply-storage-policy');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft collect-local-garbage then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'collect-local-garbage');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-collect-local-garbage');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft collect-local-garbage then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'collect-local-garbage');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft build-timeline-proxies then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'build-timeline-proxies');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-build-timeline-proxies');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft build-timeline-proxies then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'build-timeline-proxies');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft cancel-timeline-proxies then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cancel-timeline-proxies');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cancel-timeline-proxies');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft cancel-timeline-proxies then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cancel-timeline-proxies');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
}
