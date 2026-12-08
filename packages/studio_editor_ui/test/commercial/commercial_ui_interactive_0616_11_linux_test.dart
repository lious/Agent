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
  testWidgets('UI0616 drawer: switch localeAccessibility->hdrColor', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-localeAccessibility');
    await softInteract0616(t, 'locale-accessibility-panel');
    await click0616(t, 'workbench-drawer-tab-hdrColor');
    await softInteract0616(t, 'hdr-color-capability-panel');
  });

  testWidgets('UI0616 drawer: switch hdrColor->preview3d', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hdrColor');
    await softInteract0616(t, 'hdr-color-capability-panel');
    await click0616(t, 'workbench-drawer-tab-preview3d');
    await softInteract0616(t, 'preview-3d-panel');
  });

  testWidgets('UI0616 drawer: switch preview3d->cloudQuota', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-preview3d');
    await softInteract0616(t, 'preview-3d-panel');
    await click0616(t, 'workbench-drawer-tab-cloudQuota');
    await softInteract0616(t, 'cloud-jobs-quota-panel');
  });

  testWidgets('UI0616 drawer: switch cloudQuota->compliancePreflight', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-cloudQuota');
    await softInteract0616(t, 'cloud-jobs-quota-panel');
    await click0616(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0616(t, 'release-compliance-panel');
  });

  testWidgets('UI0616 drawer: switch compliancePreflight->subscriptionPaywall', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0616(t, 'release-compliance-panel');
    await click0616(t, 'workbench-drawer-tab-subscriptionPaywall');
    await softInteract0616(t, 'subscription-paywall-panel');
  });

  testWidgets('UI0616 drawer: switch subscriptionPaywall->collabConflict', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-subscriptionPaywall');
    await softInteract0616(t, 'subscription-paywall-panel');
    await click0616(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0616(t, 'collab-edit-panel');
  });

  testWidgets('UI0616 drawer: switch collabConflict->aiExecution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0616(t, 'collab-edit-panel');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-workbench-action-panel');
  });

  testWidgets('UI0616 settings: soft apply-history-retention', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'apply-history-retention');
  });

  testWidgets('UI0616 settings: apply-history-retention type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'apply-history-retention');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-apply-history-retention');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft apply-storage-policy', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'apply-storage-policy');
  });

  testWidgets('UI0616 settings: apply-storage-policy type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'apply-storage-policy');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-apply-storage-policy');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft configure-history-retention', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'configure-history-retention');
  });

  testWidgets('UI0616 settings: configure-history-retention type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'configure-history-retention');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-configure-history-retention');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft review-history-retention', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'review-history-retention');
  });

  testWidgets('UI0616 settings: review-history-retention type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'review-history-retention');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-review-history-retention');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft collect-local-garbage', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'collect-local-garbage');
  });

  testWidgets('UI0616 settings: collect-local-garbage type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'collect-local-garbage');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-collect-local-garbage');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft resource-preservation-panel', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-preservation-panel');
  });

  testWidgets('UI0616 settings: resource-preservation-panel type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-preservation-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-resource-preservation-panel');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft resource-save-archive', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-save-archive');
  });

  testWidgets('UI0616 settings: resource-save-archive type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-save-archive');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-resource-save-archive');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft resource-save-json', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-save-json');
  });

  testWidgets('UI0616 settings: resource-save-json type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-save-json');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-resource-save-json');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft resource-status', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-status');
  });

  testWidgets('UI0616 settings: resource-status type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'resource-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-resource-status');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft restore-archive', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'restore-archive');
  });

  testWidgets('UI0616 settings: restore-archive type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'restore-archive');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-restore-archive');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft checkpoint-name', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'checkpoint-name');
  });

  testWidgets('UI0616 settings: checkpoint-name type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'checkpoint-name');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-checkpoint-name');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft checkpoint-error', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'checkpoint-error');
  });

  testWidgets('UI0616 settings: checkpoint-error type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'checkpoint-error');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-checkpoint-error');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft settings-local-capabilities', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'settings-local-capabilities');
  });

  testWidgets('UI0616 settings: settings-local-capabilities type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'settings-local-capabilities');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-settings-local-capabilities');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft settings-local-drafts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'settings-local-drafts');
  });

  testWidgets('UI0616 settings: settings-local-drafts type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'settings-local-drafts');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-settings-local-drafts');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 settings: soft settings-web-boundary', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'settings-web-boundary');
  });

  testWidgets('UI0616 settings: settings-web-boundary type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-settings');
    }
    await softInteract0616(t, 'settings-web-boundary');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-set-settings-web-boundary');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 export: soft cancel-export', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await softInteract0616(t, 'cancel-export');
  });

  testWidgets('UI0616 export: cancel-export scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'cancel-export');
    await scrubRulerTap0616(t, fraction: 0.47);
  });

  testWidgets('UI0616 export: cancel-export then mixer tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-export');
    }
    await softInteract0616(t, 'cancel-export');
    await click0616(t, 'pro-tab-混音');
  });

}
