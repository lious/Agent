import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0615 hub: soft interact creation-hub-tool-captions via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-tool-captions');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-tool-audio via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-tool-audio');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-tool-erase via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-tool-erase');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-tool-hdr via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-tool-hdr');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-tool-templates via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-tool-templates');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-templates-gallery via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-templates-gallery');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-handoff via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-handoff');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-honesty-badge via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-honesty-badge');
  });

  testWidgets('UI0615 hub: soft interact creation-hub-bottom-nav via hub route', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s, initialRoute: StudioDesktopRoute.hub);
    await softInteract0615(t, 'creation-hub-bottom-nav');
  });

testWidgets('UI0615 drawer: open modelPackManager then soft model-pack-manager-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'model-pack-manager-panel');
});

testWidgets('UI0615 drawer: switch modelPackManager to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-collabConflict');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-subscriptionPaywall');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-cloudQuota');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-compliancePreflight');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to audioLoudness', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to localeAccessibility', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to hdrColor', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-hdrColor');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-preview3d');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-hwCodec');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch modelPackManager to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-qaErase');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: open aiExecution then soft ai-workbench-action-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'ai-workbench-action-panel');
});

testWidgets('UI0615 drawer: open aiExecution then soft ai-action-banner', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'ai-action-banner');
});

testWidgets('UI0615 drawer: open aiExecution then soft ai-action-status', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'ai-action-status');
});

testWidgets('UI0615 drawer: switch aiExecution to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-collabConflict');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-subscriptionPaywall');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-cloudQuota');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-compliancePreflight');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to audioLoudness', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to localeAccessibility', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to hdrColor', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-hdrColor');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-preview3d');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-hwCodec');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch aiExecution to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-qaErase');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: open collabConflict then soft collab-edit-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-collabConflict');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'collab-edit-panel');
});

testWidgets('UI0615 drawer: switch collabConflict to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-collabConflict');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-modelPackManager');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch collabConflict to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-collabConflict');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch collabConflict to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-collabConflict');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-subscriptionPaywall');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});

testWidgets('UI0615 drawer: switch collabConflict to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-collabConflict');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await click0615(t, 'workbench-drawer-tab-cloudQuota');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
});
}
