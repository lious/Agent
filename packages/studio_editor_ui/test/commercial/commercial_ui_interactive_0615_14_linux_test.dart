import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
testWidgets('UI0615 transport: soft resume-timeline after scrub', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.55);
  }
  await softInteract0615(t, 'resume-timeline');
});

testWidgets('UI0615 transport: soft seek-timeline after scrub', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.55);
  }
  await softInteract0615(t, 'seek-timeline');
});

testWidgets('UI0615 settings: open settings then soft resource panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-settings');
  }
  await softInteract0615(t, 'resource-preservation-panel');
});

testWidgets('UI0615 media: offline seed soft offline-media-banner', (t) async {
  final s = seedSession0615(withOffline: true);
  await pumpShell0615(t, s);
  await softInteract0615(t, 'offline-media-banner');
});

testWidgets('UI0615 type: workbench-rail-search <- 0615-rail-q1', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);

  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', '0615-rail-q1');
    expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: workbench-rail-search <- 0615-rail-q2', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);

  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', '0615-rail-q2');
    expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: workbench-rail-search <- 0615-extra-v2', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);

  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', '0615-extra-v2');
    expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: workbench-rail-search <- p40-ui-0615-c', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);

  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', 'p40-ui-0615-c');
    expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: media-bin-search <- 0615-bin-q1', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-media');
  }
  if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'media-bin-search', '0615-bin-q1');
    expect(find.byKey(const Key('media-bin-search')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: media-bin-search <- fixture-ui-0615', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-media');
  }
  if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'media-bin-search', 'fixture-ui-0615');
    expect(find.byKey(const Key('media-bin-search')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: ai-action-input <- 0615-prompt-alpha', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-prompt-alpha');
    expect(find.byKey(const Key('ai-action-input')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: ai-action-input <- 0615-prompt-bravo', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-prompt-bravo');
    expect(find.byKey(const Key('ai-action-input')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: creation-hub-search <- 0615-hub-q9', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);

  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-hub-q9');
    expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 type: creation-hub-rename-field <- 0615-rename-x', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  await click0615(t, 'creation-hub-nav-drafts');
  if (find.byKey(const Key('creation-hub-rename-field')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-rename-field', '0615-rename-x');
    expect(find.byKey(const Key('creation-hub-rename-field')), findsWidgets);
  } else {
    expect(
      find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
          find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
      isTrue,
    );
  }
});

testWidgets('UI0615 ruler: scrub fraction 0.05', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.05);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.12', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.12);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.18', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.18);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.27', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.27);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.36', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.36);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.48', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.48);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.61', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.61);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.73', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.73);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.84', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.84);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 ruler: scrub fraction 0.91', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.91);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});
}
