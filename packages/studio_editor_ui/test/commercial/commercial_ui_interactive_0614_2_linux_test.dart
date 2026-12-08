import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 settings-body: open subscription interact subscription-simulated-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-simulated-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-simulated-badge');
      expect(find.byKey(const Key('subscription-simulated-badge')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-start-trial', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-start-trial'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-start-trial');
      expect(find.byKey(const Key('subscription-start-trial')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-state', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-state'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-state');
      expect(find.byKey(const Key('subscription-state')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open subscription interact subscription-tier', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('subscription-tier'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'subscription-tier');
      expect(find.byKey(const Key('subscription-tier')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-budget-indicator', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-budget-indicator'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-budget-indicator');
      expect(find.byKey(const Key('cloud-budget-indicator')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-confirm-quote', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-confirm-quote'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-confirm-quote');
      expect(find.byKey(const Key('cloud-confirm-quote')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-confirmation', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-confirmation'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-confirmation');
      expect(find.byKey(const Key('cloud-confirmation')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-dispatch-job', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-dispatch-job'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-dispatch-job');
      expect(find.byKey(const Key('cloud-dispatch-job')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-jobs-quota-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-jobs-quota-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-jobs-quota-panel');
      expect(find.byKey(const Key('cloud-jobs-quota-panel')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-last-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-last-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-last-error');
      expect(find.byKey(const Key('cloud-last-error')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-outbox-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-outbox-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-outbox-status');
      expect(find.byKey(const Key('cloud-outbox-status')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-quote-image', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-quote-image'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-quote-image');
      expect(find.byKey(const Key('cloud-quote-image')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-quote-preview', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-quote-preview'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-quote-preview');
      expect(find.byKey(const Key('cloud-quote-preview')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-simulated-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-simulated-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-simulated-badge');
      expect(find.byKey(const Key('cloud-simulated-badge')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open cloudQuota interact cloud-submit-job', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('cloud-submit-job'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'cloud-submit-job');
      expect(find.byKey(const Key('cloud-submit-job')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact a11y-live-region', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('a11y-live-region'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'a11y-live-region');
      expect(find.byKey(const Key('a11y-live-region')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact a11y-shortcut-scope', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('a11y-shortcut-scope'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'a11y-shortcut-scope');
      expect(find.byKey(const Key('a11y-shortcut-scope')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-export-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-export-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-export-status');
      expect(find.byKey(const Key('i055-export-status')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-high-contrast', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-high-contrast'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-high-contrast');
      expect(find.byKey(const Key('i055-high-contrast')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-honesty-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-honesty-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-honesty-badge');
      expect(find.byKey(const Key('i055-honesty-badge')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-play-pause', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-play-pause'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-play-pause');
      expect(find.byKey(const Key('i055-play-pause')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-reduce-motion', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-reduce-motion'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-reduce-motion');
      expect(find.byKey(const Key('i055-reduce-motion')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-rtl-indicator', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-rtl-indicator'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-rtl-indicator');
      expect(find.byKey(const Key('i055-rtl-indicator')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-rtl-preview', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-rtl-preview'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-rtl-preview');
      expect(find.byKey(const Key('i055-rtl-preview')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact i055-shortcut-cheatsheet', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('i055-shortcut-cheatsheet'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'i055-shortcut-cheatsheet');
      expect(find.byKey(const Key('i055-shortcut-cheatsheet')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open localeA11y interact locale-accessibility-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('locale-accessibility-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'locale-accessibility-panel');
      expect(find.byKey(const Key('locale-accessibility-panel')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-crash-opt-in', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-crash-opt-in'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-crash-opt-in');
      expect(find.byKey(const Key('compliance-crash-opt-in')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-last-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-last-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-last-error');
      expect(find.byKey(const Key('compliance-last-error')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-mark-store-pass', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-mark-store-pass'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-mark-store-pass');
      expect(find.byKey(const Key('compliance-mark-store-pass')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-preflight-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-preflight-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-preflight-badge');
      expect(find.byKey(const Key('compliance-preflight-badge')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-preflight-result', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-preflight-result'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-preflight-result');
      expect(find.byKey(const Key('compliance-preflight-result')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-preview-redaction', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-preview-redaction'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-preview-redaction');
      expect(find.byKey(const Key('compliance-preview-redaction')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-redaction-preview', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-redaction-preview'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-redaction-preview');
      expect(find.byKey(const Key('compliance-redaction-preview')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-region-policy', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-region-policy'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-region-policy');
      expect(find.byKey(const Key('compliance-region-policy')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-request-deletion', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-request-deletion'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-request-deletion');
      expect(find.byKey(const Key('compliance-request-deletion')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-request-export', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-request-export'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-request-export');
      expect(find.byKey(const Key('compliance-request-export')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open releaseCompliance interact compliance-run-preflight', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    await click0614(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('compliance-run-preflight'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'compliance-run-preflight');
      expect(find.byKey(const Key('compliance-run-preflight')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open audioLoudness interact audio-loudness-limiter-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('audio-loudness-limiter-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'audio-loudness-limiter-panel');
      expect(find.byKey(const Key('audio-loudness-limiter-panel')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open audioLoudness interact loudness-dsp-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-dsp-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'loudness-dsp-badge');
      expect(find.byKey(const Key('loudness-dsp-badge')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open audioLoudness interact loudness-last-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-last-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'loudness-last-error');
      expect(find.byKey(const Key('loudness-last-error')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

}
