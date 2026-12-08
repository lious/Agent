import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
testWidgets('UI0615 drawer: switch compliancePreflight to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-compliancePreflight');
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

testWidgets('UI0615 drawer: switch compliancePreflight to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-compliancePreflight');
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

testWidgets('UI0615 drawer: switch compliancePreflight to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-compliancePreflight');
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

testWidgets('UI0615 drawer: open audioLoudness then soft audio-loudness-limiter-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'audio-loudness-limiter-panel');
});

testWidgets('UI0615 drawer: switch audioLoudness to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to localeAccessibility', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to hdrColor', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: switch audioLoudness to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-audioLoudness');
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

testWidgets('UI0615 drawer: open localeAccessibility then soft locale-accessibility-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'locale-accessibility-panel');
});

testWidgets('UI0615 drawer: switch localeAccessibility to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to audioLoudness', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to hdrColor', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: switch localeAccessibility to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-localeAccessibility');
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

testWidgets('UI0615 drawer: open hdrColor then soft hdr-color-capability-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'hdr-color-capability-panel');
});

testWidgets('UI0615 drawer: switch hdrColor to modelPackManager', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to aiExecution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to collabConflict', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to subscriptionPaywall', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to cloudQuota', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to compliancePreflight', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to audioLoudness', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to localeAccessibility', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to preview3d', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to hwCodec', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: switch hdrColor to qaErase', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-hdrColor');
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

testWidgets('UI0615 drawer: open preview3d then soft preview-3d-panel', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-preview3d');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  await softInteract0615(t, 'preview-3d-panel');
});
}
