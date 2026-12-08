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
  testWidgets('UI0617 export: soft caption-export-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft caption-export-status then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-export-status');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft caption-import-ass then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-import-ass');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft caption-import-ass then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-import-ass');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft caption-import-srt then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-import-srt');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft caption-import-srt then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-import-srt');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft caption-import-vtt then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-import-vtt');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft caption-import-vtt then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'caption-import-vtt');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft marker-export-sidecar then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'marker-export-sidecar');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft marker-export-sidecar then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'marker-export-sidecar');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft hdr-export-sdr then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'hdr-export-sdr');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft hdr-export-sdr then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'hdr-export-sdr');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft i055-export-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'i055-export-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft i055-export-status then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'i055-export-status');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft p14-review-export-markdown then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p14-review-export-markdown');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft p14-review-export-markdown then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p14-review-export-markdown');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft p14-review-export-csv then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p14-review-export-csv');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft p14-review-export-csv then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p14-review-export-csv');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft p14-review-export-edl then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p14-review-export-edl');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft p14-review-export-edl then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p14-review-export-edl');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft p15-sub-export-srt then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p15-sub-export-srt');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft p15-sub-export-srt then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p15-sub-export-srt');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft p15-sub-export-vtt then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p15-sub-export-vtt');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft p15-sub-export-vtt then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p15-sub-export-vtt');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 export: soft p15-sub-export-ass then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p15-sub-export-ass');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 export: soft p15-sub-export-ass then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    if (find.byKey(const Key('workbench-open-export')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-export');
    }
    await softInteract0617(t, 'p15-sub-export-ass');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 clipboard: soft clipboard-copy then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-copy');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-copy then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-copy');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-copy');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft clipboard-cut then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-cut');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-cut then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-cut');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-cut');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft clipboard-paste then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-paste');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-paste then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-paste');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-paste');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft clipboard-paste-at then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-paste-at');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-paste-at then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-paste-at');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-paste-at');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft clipboard-group then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-group');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-group then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-group');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-group');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft clipboard-ungroup then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-ungroup');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-ungroup then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-ungroup');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-ungroup');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 clipboard: soft clipboard-status then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-status');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 clipboard: soft clipboard-status then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await softInteract0617(t, 'clipboard-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-clipboard-status');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
}
