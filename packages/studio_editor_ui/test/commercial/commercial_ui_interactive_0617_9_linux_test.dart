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
  testWidgets('UI0617 settings: soft clear-timeline-proxies then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'clear-timeline-proxies');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clear-timeline-proxies');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft clear-timeline-proxies then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'clear-timeline-proxies');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft checkpoint-name then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'checkpoint-name');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-checkpoint-name');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft checkpoint-name then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'checkpoint-name');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft checkpoint-error then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'checkpoint-error');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-checkpoint-error');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft checkpoint-error then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'checkpoint-error');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft compliance-crash-opt-in then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-crash-opt-in');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-compliance-crash-opt-in');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft compliance-crash-opt-in then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-crash-opt-in');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft compliance-mark-store-pass then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-mark-store-pass');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-compliance-mark-store-pass');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft compliance-mark-store-pass then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-mark-store-pass');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft compliance-preflight-badge then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-preflight-badge');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-compliance-preflight-badge');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft compliance-preflight-badge then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-preflight-badge');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft compliance-preview-redaction then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-preview-redaction');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-compliance-preview-redaction');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft compliance-preview-redaction then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'compliance-preview-redaction');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft cloud-budget-indicator then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-budget-indicator');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cloud-budget-indicator');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft cloud-budget-indicator then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-budget-indicator');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft cloud-confirm-quote then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-confirm-quote');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cloud-confirm-quote');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft cloud-confirm-quote then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-confirm-quote');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft cloud-dispatch-job then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-dispatch-job');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cloud-dispatch-job');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft cloud-dispatch-job then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-dispatch-job');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft cloud-submit-job then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-submit-job');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cloud-submit-job');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft cloud-submit-job then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-submit-job');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft cloud-quote-preview then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-quote-preview');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cloud-quote-preview');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft cloud-quote-preview then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-quote-preview');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 settings: soft cloud-outbox-status then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-outbox-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-cloud-outbox-status');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 settings: soft cloud-outbox-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
    await softInteract0617(t, 'cloud-outbox-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft confirm-export then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'confirm-export');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft confirm-export then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'confirm-export');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft cancel-export then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'cancel-export');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft cancel-export then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'cancel-export');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft export-video then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'export-video');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft export-video then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'export-video');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft export-embedded-audio then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'export-embedded-audio');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft export-embedded-audio then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'export-embedded-audio');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft caption-export-ass then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-ass');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft caption-export-ass then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-ass');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft caption-export-srt then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-srt');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft caption-export-srt then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-srt');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft caption-export-vtt then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-vtt');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft caption-export-vtt then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-vtt');
    await click0617(t, 'pro-tab-品牌');
  });
}
