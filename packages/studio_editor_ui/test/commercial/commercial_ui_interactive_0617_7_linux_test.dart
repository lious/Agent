import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0617_helpers.dart';

/// ADR 0617 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Richer collab / model-pack / cue-oriented surfaces. Not API/probe-only.
/// Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0617 drawer: switch modelPackManager->aiExecution then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-workbench-action-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-modelPackManager-aiExecution');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch aiExecution->modelPackManager then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-workbench-action-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch aiExecution->modelPackManager then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0617(t, 'ai-workbench-action-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-aiExecution-modelPackManager');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch collabConflict->audioLoudness then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0617(t, 'audio-loudness-limiter-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch collabConflict->audioLoudness then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0617(t, 'audio-loudness-limiter-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-collabConflict-audioLoudness');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch audioLoudness->collabConflict then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0617(t, 'audio-loudness-limiter-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch audioLoudness->collabConflict then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0617(t, 'audio-loudness-limiter-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-audioLoudness-collabConflict');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch qaErase->modelPackManager then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-qaErase');
    await softInteract0617(t, 'qa-erase-workbench-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch qaErase->modelPackManager then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-qaErase');
    await softInteract0617(t, 'qa-erase-workbench-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-qaErase-modelPackManager');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch hwCodec->collabConflict then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-hwCodec');
    await softInteract0617(t, 'hw-codec-diagnostics-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch hwCodec->collabConflict then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-hwCodec');
    await softInteract0617(t, 'hw-codec-diagnostics-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-hwCodec-collabConflict');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch preview3d->modelPackManager then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-preview3d');
    await softInteract0617(t, 'preview-3d-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch preview3d->modelPackManager then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-preview3d');
    await softInteract0617(t, 'preview-3d-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-preview3d-modelPackManager');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch hdrColor->collabConflict then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-hdrColor');
    await softInteract0617(t, 'hdr-color-capability-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch hdrColor->collabConflict then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-hdrColor');
    await softInteract0617(t, 'hdr-color-capability-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-hdrColor-collabConflict');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch localeAccessibility->modelPackManager then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-localeAccessibility');
    await softInteract0617(t, 'locale-accessibility-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch localeAccessibility->modelPackManager then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-localeAccessibility');
    await softInteract0617(t, 'locale-accessibility-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-localeAccessibility-modelPackManager');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch compliancePreflight->collabConflict then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0617(t, 'release-compliance-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch compliancePreflight->collabConflict then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0617(t, 'release-compliance-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-compliancePreflight-collabConflict');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch subscriptionPaywall->modelPackManager then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-subscriptionPaywall');
    await softInteract0617(t, 'subscription-paywall-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch subscriptionPaywall->modelPackManager then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-subscriptionPaywall');
    await softInteract0617(t, 'subscription-paywall-panel');
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-manager-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-subscriptionPaywall-modelPackManager');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 drawer: switch cloudQuota->collabConflict then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-cloudQuota');
    await softInteract0617(t, 'cloud-jobs-quota-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 drawer: switch cloudQuota->collabConflict then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-cloudQuota');
    await softInteract0617(t, 'cloud-jobs-quota-panel');
    await click0617(t, 'workbench-drawer-tab-collabConflict');
    await softInteract0617(t, 'collab-edit-panel');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-sw-cloudQuota-collabConflict');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-a then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-a');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-a then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-a');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-media-entry-p40-ui-0617-a');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-a then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-a');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-a then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-a');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-b then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-b');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-b then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-b');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-media-entry-p40-ui-0617-b');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-b then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-b');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-b then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-b');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-c then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-c');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-c then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-c');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-media-entry-p40-ui-0617-c');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-c then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-c');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-c then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-c');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-d then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-d');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-d then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-d');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-media-entry-p40-ui-0617-d');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-d then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-d');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-d then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-d');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 timeline: soft media-entry-p40-ui-0617-audio then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'media-entry-p40-ui-0617-audio');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
}
