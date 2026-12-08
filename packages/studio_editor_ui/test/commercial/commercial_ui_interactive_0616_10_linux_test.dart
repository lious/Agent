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
  testWidgets('UI0616 drawer: open modelPackManager soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0616(t, 'model-pack-manager-panel');
  });

  testWidgets('UI0616 drawer: open modelPackManager scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-modelPackManager');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open aiExecution soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open aiExecution soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-workbench-action-panel');
  });

  testWidgets('UI0616 drawer: open aiExecution scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open collabConflict soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open collabConflict soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0616(t, 'collab-edit-panel');
  });

  testWidgets('UI0616 drawer: open collabConflict scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-collabConflict');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open subscriptionPaywall soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-subscriptionPaywall');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open subscriptionPaywall soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-subscriptionPaywall');
    await softInteract0616(t, 'subscription-paywall-panel');
  });

  testWidgets('UI0616 drawer: open subscriptionPaywall scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-subscriptionPaywall');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open cloudQuota soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-cloudQuota');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open cloudQuota soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-cloudQuota');
    await softInteract0616(t, 'cloud-jobs-quota-panel');
  });

  testWidgets('UI0616 drawer: open cloudQuota scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-cloudQuota');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open compliancePreflight soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open compliancePreflight soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0616(t, 'release-compliance-panel');
  });

  testWidgets('UI0616 drawer: open compliancePreflight scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-compliancePreflight');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open audioLoudness soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open audioLoudness soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'audio-loudness-limiter-panel');
  });

  testWidgets('UI0616 drawer: open audioLoudness scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open localeAccessibility soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-localeAccessibility');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open localeAccessibility soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-localeAccessibility');
    await softInteract0616(t, 'locale-accessibility-panel');
  });

  testWidgets('UI0616 drawer: open localeAccessibility scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-localeAccessibility');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open hdrColor soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hdrColor');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open hdrColor soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hdrColor');
    await softInteract0616(t, 'hdr-color-capability-panel');
  });

  testWidgets('UI0616 drawer: open hdrColor scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hdrColor');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open preview3d soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-preview3d');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open preview3d soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-preview3d');
    await softInteract0616(t, 'preview-3d-panel');
  });

  testWidgets('UI0616 drawer: open preview3d scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-preview3d');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open hwCodec soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hwCodec');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open hwCodec soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hwCodec');
    await softInteract0616(t, 'hw-codec-diagnostics-panel');
  });

  testWidgets('UI0616 drawer: open hwCodec scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hwCodec');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: open qaErase soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-qaErase');
    await softInteract0616(t, 'workbench-drawer-body');
  });

  testWidgets('UI0616 drawer: open qaErase soft panel key', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-qaErase');
    await softInteract0616(t, 'qa-erase-workbench-panel');
  });

  testWidgets('UI0616 drawer: open qaErase scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-qaErase');
    await scrubRulerTap0616(t, fraction: 0.33);
  });

  testWidgets('UI0616 drawer: switch aiExecution->audioLoudness', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-workbench-action-panel');
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'audio-loudness-limiter-panel');
  });

  testWidgets('UI0616 drawer: switch audioLoudness->modelPackManager', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'audio-loudness-limiter-panel');
    await click0616(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0616(t, 'model-pack-manager-panel');
  });

  testWidgets('UI0616 drawer: switch modelPackManager->hwCodec', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0616(t, 'model-pack-manager-panel');
    await click0616(t, 'workbench-drawer-tab-hwCodec');
    await softInteract0616(t, 'hw-codec-diagnostics-panel');
  });

  testWidgets('UI0616 drawer: switch hwCodec->qaErase', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hwCodec');
    await softInteract0616(t, 'hw-codec-diagnostics-panel');
    await click0616(t, 'workbench-drawer-tab-qaErase');
    await softInteract0616(t, 'qa-erase-workbench-panel');
  });

  testWidgets('UI0616 drawer: switch qaErase->localeAccessibility', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-qaErase');
    await softInteract0616(t, 'qa-erase-workbench-panel');
    await click0616(t, 'workbench-drawer-tab-localeAccessibility');
    await softInteract0616(t, 'locale-accessibility-panel');
  });

}
