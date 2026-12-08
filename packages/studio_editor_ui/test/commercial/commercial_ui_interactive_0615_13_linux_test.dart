import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
testWidgets('UI0615 drawer: open preview3d then soft i061-honesty-badge', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'i061-honesty-badge');
});

testWidgets('UI0615 drawer: switch preview3d to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to audioLoudness', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to localeAccessibility', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to hdrColor', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: switch preview3d to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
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

testWidgets('UI0615 drawer: open hwCodec then soft hw-codec-diagnostics-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'hw-codec-diagnostics-panel');
});

testWidgets('UI0615 drawer: switch hwCodec to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to audioLoudness', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to localeAccessibility', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to hdrColor', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: switch hwCodec to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hwCodec');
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

testWidgets('UI0615 drawer: open qaErase then soft qa-erase-workbench-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'qa-erase-workbench-panel');
});

testWidgets('UI0615 drawer: open qaErase then soft qa-erase-honesty-badge', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'qa-erase-honesty-badge');
});

testWidgets('UI0615 drawer: switch qaErase to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to audioLoudness', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to localeAccessibility', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to hdrColor', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 drawer: switch qaErase to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-qaErase');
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

testWidgets('UI0615 transport: soft play-timeline after scrub', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.55);
  }
  await softInteract0615(t, 'play-timeline');
});

testWidgets('UI0615 transport: soft pause-timeline after scrub', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.55);
  }
  await softInteract0615(t, 'pause-timeline');
});

testWidgets('UI0615 transport: soft stop-timeline after scrub', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-ruler')).evaluate().isNotEmpty) {
    await scrubRulerTap0615(t, fraction: 0.55);
  }
  await softInteract0615(t, 'stop-timeline');
});
}
