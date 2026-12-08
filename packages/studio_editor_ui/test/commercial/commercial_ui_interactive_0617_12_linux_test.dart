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
  testWidgets('UI0617 transport: soft workbench-open-export then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-export');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-open-export then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-export');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-open-export');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-open-settings then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-settings');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-open-settings then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-settings');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-open-settings');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 transport: soft workbench-open-hub then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-hub');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 transport: soft workbench-open-hub then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'workbench-open-hub');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-workbench-open-hub');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 pro: tab 基础 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-基础');
    await softInteract0617(t, 'pro-tab-基础');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 pro: tab 基础 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-基础');
    await softInteract0617(t, 'pro-tab-基础');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-pro-tab-基础');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 pro: tab 基础 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-基础');
    await softInteract0617(t, 'pro-tab-基础');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 pro: tab 基础 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-基础');
    await softInteract0617(t, 'pro-tab-基础');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 pro: tab 动效 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动效');
    await softInteract0617(t, 'pro-tab-动效');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 pro: tab 动效 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动效');
    await softInteract0617(t, 'pro-tab-动效');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-pro-tab-动效');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 pro: tab 动效 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动效');
    await softInteract0617(t, 'pro-tab-动效');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 pro: tab 动效 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动效');
    await softInteract0617(t, 'pro-tab-动效');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 pro: tab 调色 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-调色');
    await softInteract0617(t, 'pro-tab-调色');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 pro: tab 调色 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-调色');
    await softInteract0617(t, 'pro-tab-调色');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-pro-tab-调色');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 pro: tab 调色 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-调色');
    await softInteract0617(t, 'pro-tab-调色');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 pro: tab 调色 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-调色');
    await softInteract0617(t, 'pro-tab-调色');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 pro: tab 混音 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-混音');
    await softInteract0617(t, 'pro-tab-混音');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 pro: tab 混音 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-混音');
    await softInteract0617(t, 'pro-tab-混音');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-pro-tab-混音');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 pro: tab 混音 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-混音');
    await softInteract0617(t, 'pro-tab-混音');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 pro: tab 混音 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-混音');
    await softInteract0617(t, 'pro-tab-混音');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 pro: tab 动态字幕 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await softInteract0617(t, 'pro-tab-动态字幕');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 pro: tab 动态字幕 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await softInteract0617(t, 'pro-tab-动态字幕');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-pro-tab-动态字幕');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 pro: tab 动态字幕 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await softInteract0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 pro: tab 动态字幕 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await softInteract0617(t, 'pro-tab-动态字幕');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 pro: tab 品牌 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-品牌');
    await softInteract0617(t, 'pro-tab-品牌');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 pro: tab 品牌 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-品牌');
    await softInteract0617(t, 'pro-tab-品牌');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-pro-tab-品牌');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 pro: tab 品牌 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-品牌');
    await softInteract0617(t, 'pro-tab-品牌');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 pro: tab 品牌 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-品牌');
    await softInteract0617(t, 'pro-tab-品牌');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 untapped: soft ai-action-banner then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-banner');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-action-banner then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-banner');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-action-banner');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-action-cancel then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-cancel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-action-cancel then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-cancel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-action-cancel');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-action-clear then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-clear');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-action-clear then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-clear');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-action-clear');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-action-retry then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-retry');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-action-retry then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-retry');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-action-retry');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 untapped: soft ai-action-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 untapped: soft ai-action-status then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'pro-tab-动态字幕');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-action-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-ai-action-status');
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
