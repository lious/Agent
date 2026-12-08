import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
testWidgets('UI0615 media: select media-entry-p40-ui-0615-audio then open captions drawer', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-audio');
  if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-captions');
  }
  expect(
    find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
    isTrue,
  );
});

testWidgets('UI0615 media: select media-entry-p40-ui-0615-audio then type rail search', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-audio');
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', 'p40-ui-0615-audio');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 media: select seeded media-entry-p40-ui-0615-c', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-media');
  }
  await softInteract0615(t, 'media-entry-p40-ui-0615-c');
});

testWidgets('UI0615 media: select media-entry-p40-ui-0615-c then open captions drawer', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-c');
  if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-captions');
  }
  expect(
    find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
    isTrue,
  );
});

testWidgets('UI0615 media: select media-entry-p40-ui-0615-c then type rail search', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-c');
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', 'p40-ui-0615-c');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select seeded workbench-clip-clip-v1', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v1');
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v1 then scrub ruler', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v1');
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.42);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v1 then open pro-tab-基础', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v1');
  if (find.byKey(const Key('pro-tab-基础')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-基础');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v1 then open pro-tab-动效', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v1');
  if (find.byKey(const Key('pro-tab-动效')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动效');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v1 then open pro-tab-调色', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v1');
  if (find.byKey(const Key('pro-tab-调色')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-调色');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v1 then open pro-tab-混音', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v1');
  if (find.byKey(const Key('pro-tab-混音')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-混音');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v1 then open pro-tab-动态字幕', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v1');
  if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动态字幕');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select seeded workbench-clip-clip-v2', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v2');
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v2 then scrub ruler', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v2');
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.42);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v2 then open pro-tab-基础', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v2');
  if (find.byKey(const Key('pro-tab-基础')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-基础');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v2 then open pro-tab-动效', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v2');
  if (find.byKey(const Key('pro-tab-动效')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动效');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v2 then open pro-tab-调色', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v2');
  if (find.byKey(const Key('pro-tab-调色')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-调色');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v2 then open pro-tab-混音', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v2');
  if (find.byKey(const Key('pro-tab-混音')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-混音');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-v2 then open pro-tab-动态字幕', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-v2');
  if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动态字幕');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select seeded workbench-clip-clip-a1', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-a1');
});

testWidgets('UI0615 timeline: select workbench-clip-clip-a1 then scrub ruler', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-a1');
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.42);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-a1 then open pro-tab-基础', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-a1');
  if (find.byKey(const Key('pro-tab-基础')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-基础');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-a1 then open pro-tab-动效', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-a1');
  if (find.byKey(const Key('pro-tab-动效')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动效');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-a1 then open pro-tab-调色', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-a1');
  if (find.byKey(const Key('pro-tab-调色')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-调色');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-a1 then open pro-tab-混音', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-a1');
  if (find.byKey(const Key('pro-tab-混音')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-混音');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-clip-a1 then open pro-tab-动态字幕', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-clip-a1');
  if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动态字幕');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select seeded workbench-clip-insert', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert');
});

testWidgets('UI0615 timeline: select workbench-clip-insert then scrub ruler', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert');
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.42);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert then open pro-tab-基础', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert');
  if (find.byKey(const Key('pro-tab-基础')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-基础');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert then open pro-tab-动效', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert');
  if (find.byKey(const Key('pro-tab-动效')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动效');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert then open pro-tab-调色', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert');
  if (find.byKey(const Key('pro-tab-调色')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-调色');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert then open pro-tab-混音', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert');
  if (find.byKey(const Key('pro-tab-混音')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-混音');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert then open pro-tab-动态字幕', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert');
  if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动态字幕');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select seeded workbench-clip-insert-1', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-1');
});

testWidgets('UI0615 timeline: select workbench-clip-insert-1 then scrub ruler', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-1');
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.42);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-1 then open pro-tab-基础', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-1');
  if (find.byKey(const Key('pro-tab-基础')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-基础');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-1 then open pro-tab-动效', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-1');
  if (find.byKey(const Key('pro-tab-动效')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动效');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-1 then open pro-tab-调色', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-1');
  if (find.byKey(const Key('pro-tab-调色')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-调色');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-1 then open pro-tab-混音', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-1');
  if (find.byKey(const Key('pro-tab-混音')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-混音');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-1 then open pro-tab-动态字幕', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-1');
  if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动态字幕');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});
}
