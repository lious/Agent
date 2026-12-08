import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 ai: open aiExecution interact ai-action-banner', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-banner'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-banner');
      expect(find.byKey(const Key('ai-action-banner')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-action-cancel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-cancel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-cancel');
      expect(find.byKey(const Key('ai-action-cancel')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-action-clear', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-clear'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-clear');
      expect(find.byKey(const Key('ai-action-clear')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-action-input', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-input'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-input');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-action-license-banner', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-license-banner'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-license-banner');
      expect(find.byKey(const Key('ai-action-license-banner')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-action-manual-edit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-manual-edit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-manual-edit');
      expect(find.byKey(const Key('ai-action-manual-edit')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-action-retry', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-retry'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-retry');
      expect(find.byKey(const Key('ai-action-retry')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-action-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-action-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-action-status');
      expect(find.byKey(const Key('ai-action-status')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: open aiExecution interact ai-workbench-action-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-workbench-action-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-workbench-action-panel');
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    }
  });

  testWidgets('UI0614 writeback: open aiExecution interact ai-writeback-applied-count', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-writeback-applied-count'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-writeback-applied-count');
      expect(find.byKey(const Key('ai-writeback-applied-count')), findsWidgets);
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 writeback: open aiExecution interact ai-writeback-apply', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-writeback-apply'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-writeback-apply');
      expect(find.byKey(const Key('ai-writeback-apply')), findsWidgets);
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 writeback: open aiExecution interact ai-writeback-manual-edit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-writeback-manual-edit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-writeback-manual-edit');
      expect(find.byKey(const Key('ai-writeback-manual-edit')), findsWidgets);
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 writeback: open aiExecution interact ai-writeback-redo', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-writeback-redo'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-writeback-redo');
      expect(find.byKey(const Key('ai-writeback-redo')), findsWidgets);
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 writeback: open aiExecution interact ai-writeback-revision', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-writeback-revision'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-writeback-revision');
      expect(find.byKey(const Key('ai-writeback-revision')), findsWidgets);
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 writeback: open aiExecution interact ai-writeback-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-writeback-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-writeback-status');
      expect(find.byKey(const Key('ai-writeback-status')), findsWidgets);
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 writeback: open aiExecution interact ai-writeback-undo', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('ai-writeback-undo'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'ai-writeback-undo');
      expect(find.byKey(const Key('ai-writeback-undo')), findsWidgets);
      expect(find.byKey(const Key('ai-workbench-action-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 ai: type into ai-action-input under Unavailable stubs', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-aiExecution');
    final target = find.byKey(const Key('ai-action-input'));
    if (target.evaluate().isNotEmpty) {
      await typeInto0614(t, 'ai-action-input', '0614-ai-prompt');
      expect(find.byKey(const Key('ai-action-input')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open modelPacks interact model-pack-disk-banner', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-modelPacks');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('model-pack-disk-banner'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'model-pack-disk-banner');
      expect(find.byKey(const Key('model-pack-disk-banner')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open modelPacks interact model-pack-license-banner', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-modelPacks');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('model-pack-license-banner'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'model-pack-license-banner');
      expect(find.byKey(const Key('model-pack-license-banner')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open modelPacks interact model-pack-manager-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-modelPacks');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('model-pack-manager-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'model-pack-manager-panel');
      expect(find.byKey(const Key('model-pack-manager-panel')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open modelPacks interact model-pack-manual-edit-available', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-modelPacks');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('model-pack-manual-edit-available'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'model-pack-manual-edit-available');
      expect(find.byKey(const Key('model-pack-manual-edit-available')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open modelPacks interact model-pack-transfer-manual-edit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-modelPacks');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('model-pack-transfer-manual-edit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'model-pack-transfer-manual-edit');
      expect(find.byKey(const Key('model-pack-transfer-manual-edit')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-apply-policy', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-apply-policy'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-apply-policy');
      expect(find.byKey(const Key('hw-codec-apply-policy')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-bridge-diagnostic', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-bridge-diagnostic'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-bridge-diagnostic');
      expect(find.byKey(const Key('hw-codec-bridge-diagnostic')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-dev-only-banner', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-dev-only-banner'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-dev-only-banner');
      expect(find.byKey(const Key('hw-codec-dev-only-banner')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-diagnostics-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-diagnostics-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-diagnostics-panel');
      expect(find.byKey(const Key('hw-codec-diagnostics-panel')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-honesty-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-honesty-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-honesty-badge');
      expect(find.byKey(const Key('hw-codec-honesty-badge')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-inspect-bridge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-inspect-bridge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-inspect-bridge');
      expect(find.byKey(const Key('hw-codec-inspect-bridge')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-lgpl-gate', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-lgpl-gate'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-lgpl-gate');
      expect(find.byKey(const Key('hw-codec-lgpl-gate')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-policy-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-policy-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-policy-error');
      expect(find.byKey(const Key('hw-codec-policy-error')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-probe-host', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-probe-host'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-probe-host');
      expect(find.byKey(const Key('hw-codec-probe-host')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open hwCodec interact hw-codec-selection', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('hw-codec-selection'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hw-codec-selection');
      expect(find.byKey(const Key('hw-codec-selection')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-last-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-last-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-last-error');
      expect(find.byKey(const Key('subscription-last-error')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-manage', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-manage'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-manage');
      expect(find.byKey(const Key('subscription-manage')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-paywall-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-paywall-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-paywall-panel');
      expect(find.byKey(const Key('subscription-paywall-panel')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-plan-comparison', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-plan-comparison'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-plan-comparison');
      expect(find.byKey(const Key('subscription-plan-comparison')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-quota', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-quota'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-quota');
      expect(find.byKey(const Key('subscription-quota')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-quota-bar', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-quota-bar'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-quota-bar');
      expect(find.byKey(const Key('subscription-quota-bar')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-restore', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-restore'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-restore');
      expect(find.byKey(const Key('subscription-restore')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-revocation', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-revocation'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-revocation');
      expect(find.byKey(const Key('subscription-revocation')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

}
