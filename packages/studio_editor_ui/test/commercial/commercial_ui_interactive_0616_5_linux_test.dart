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
  testWidgets('UI0616 timeline: workbench-clip-clip-v2 then pro-tab-调色', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await click0616(t, 'pro-tab-调色');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v2 then pro-tab-混音', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v2 then pro-tab-动态字幕', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v2 then pro-tab-品牌', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await click0616(t, 'pro-tab-品牌');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-v2 scrub-0.62', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-v2');
    await scrubRulerTap0616(t, fraction: 0.62);
  });

  testWidgets('UI0616 timeline: soft workbench-clip-clip-a1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 soft filmstrip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await softInteract0616(t, 'filmstrip-clip-a1');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 then pro-tab-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 then pro-tab-动效', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await click0616(t, 'pro-tab-动效');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 then pro-tab-调色', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await click0616(t, 'pro-tab-调色');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 then pro-tab-混音', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 then pro-tab-动态字幕', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 then pro-tab-品牌', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await click0616(t, 'pro-tab-品牌');
  });

  testWidgets('UI0616 timeline: workbench-clip-clip-a1 scrub-0.62', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-clip-a1');
    await scrubRulerTap0616(t, fraction: 0.62);
  });

  testWidgets('UI0616 timeline: soft workbench-clip-insert', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert soft filmstrip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await softInteract0616(t, 'filmstrip-insert');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert then pro-tab-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert then pro-tab-动效', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await click0616(t, 'pro-tab-动效');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert then pro-tab-调色', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await click0616(t, 'pro-tab-调色');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert then pro-tab-混音', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert then pro-tab-动态字幕', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert then pro-tab-品牌', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await click0616(t, 'pro-tab-品牌');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert scrub-0.62', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert');
    await scrubRulerTap0616(t, fraction: 0.62);
  });

  testWidgets('UI0616 timeline: soft workbench-clip-insert-1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 soft filmstrip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await softInteract0616(t, 'filmstrip-insert-1');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 then pro-tab-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 then pro-tab-动效', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await click0616(t, 'pro-tab-动效');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 then pro-tab-调色', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await click0616(t, 'pro-tab-调色');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 then pro-tab-混音', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 then pro-tab-动态字幕', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 then pro-tab-品牌', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await click0616(t, 'pro-tab-品牌');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-1 scrub-0.62', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-1');
    await scrubRulerTap0616(t, fraction: 0.62);
  });

  testWidgets('UI0616 timeline: soft workbench-clip-insert-2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-2 soft filmstrip', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await softInteract0616(t, 'filmstrip-insert-2');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-2 then pro-tab-基础', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await click0616(t, 'pro-tab-基础');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-2 then pro-tab-动效', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await click0616(t, 'pro-tab-动效');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-2 then pro-tab-调色', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await click0616(t, 'pro-tab-调色');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-2 then pro-tab-混音', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await click0616(t, 'pro-tab-混音');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-2 then pro-tab-动态字幕', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 timeline: workbench-clip-insert-2 then pro-tab-品牌', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'workbench-clip-insert-2');
    await click0616(t, 'pro-tab-品牌');
  });

}
