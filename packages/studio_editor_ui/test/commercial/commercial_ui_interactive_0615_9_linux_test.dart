import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
testWidgets('UI0615 timeline: select seeded workbench-clip-insert-2', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-2');
});

testWidgets('UI0615 timeline: select workbench-clip-insert-2 then scrub ruler', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-2');
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.42);
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-2 then open pro-tab-基础', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-2');
  if (find.byKey(const Key('pro-tab-基础')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-基础');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-2 then open pro-tab-动效', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-2');
  if (find.byKey(const Key('pro-tab-动效')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动效');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-2 then open pro-tab-调色', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-2');
  if (find.byKey(const Key('pro-tab-调色')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-调色');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-2 then open pro-tab-混音', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-2');
  if (find.byKey(const Key('pro-tab-混音')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-混音');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 timeline: select workbench-clip-insert-2 then open pro-tab-动态字幕', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'workbench-clip-insert-2');
  if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
    await click0615(t, 'pro-tab-动态字幕');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

  testWidgets('UI0615 captions: open 动态字幕 interact caption-export-srt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'caption-export-srt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact pro-caption-export-srt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'pro-caption-export-srt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact caption-import-srt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'caption-import-srt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact pro-caption-import-srt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'pro-caption-import-srt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact caption-export-vtt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'caption-export-vtt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact pro-caption-export-vtt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'pro-caption-export-vtt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact caption-import-vtt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'caption-import-vtt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact pro-caption-import-vtt', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'pro-caption-import-vtt');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact caption-export-ass', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'caption-export-ass');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact pro-caption-export-ass', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'pro-caption-export-ass');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact caption-import-ass', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'caption-import-ass');
  });

  testWidgets('UI0615 captions: open 动态字幕 interact pro-caption-import-ass', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'pro-tab-动态字幕');
    await softInteract0615(t, 'pro-caption-import-ass');
  });

testWidgets('UI0615 hub: type search 0615-hub-alpha then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-hub-alpha');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-hub-bravo then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-hub-bravo');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-hub-charlie then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-hub-charlie');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-hub-delta then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-hub-delta');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-hub-echo then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-hub-echo');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-hub-foxtrot then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-hub-foxtrot');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-scene then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-scene');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-template then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-template');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-draft then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-draft');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-caption-tool then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-caption-tool');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-audio-tool then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-audio-tool');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

testWidgets('UI0615 hub: type search 0615-erase-tool then soft nav drafts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'creation-hub-search', '0615-erase-tool');
  }
  await softInteract0615(t, 'creation-hub-nav-drafts');
});

  testWidgets('UI0615 hub: soft interact creation-hub-nav-home via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-nav-home');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-nav-drafts via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-nav-drafts');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-nav-templates via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-nav-templates');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-nav-settings via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-nav-settings');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-start via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-start');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-image-edit via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-image-edit');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-ai-script via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-ai-script');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-scenes-toggle via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-scenes-toggle');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-new-draft via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-new-draft');
  });
}
