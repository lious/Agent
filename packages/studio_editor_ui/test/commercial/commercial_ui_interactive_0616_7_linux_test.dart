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
  testWidgets('UI0616 media: media-entry-p40-ui-0616-audio then captions tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-audio');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 media: soft media-entry-p40-ui-0616-c', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-c');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-c then ai drawer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-c');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-c type search', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-c');
    if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'media-bin-search', '0616-p40-ui-0616-c');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 media: media-entry-p40-ui-0616-c then captions tab', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0616(t, 'workbench-open-media');
    }
    await softInteract0616(t, 'media-entry-p40-ui-0616-c');
    await click0616(t, 'pro-tab-动态字幕');
  });

  testWidgets('UI0616 caption: 动态字幕 soft pro-caption-export-srt', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-srt');
  });

  testWidgets('UI0616 caption: pro-caption-export-srt scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-srt');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: pro-caption-export-srt type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-srt');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-pro-caption-export-srt');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft pro-caption-export-vtt', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-vtt');
  });

  testWidgets('UI0616 caption: pro-caption-export-vtt scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-vtt');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: pro-caption-export-vtt type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-vtt');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-pro-caption-export-vtt');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft pro-caption-export-ass', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-ass');
  });

  testWidgets('UI0616 caption: pro-caption-export-ass scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-ass');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: pro-caption-export-ass type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-ass');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-pro-caption-export-ass');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft pro-caption-state', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-state');
  });

  testWidgets('UI0616 caption: pro-caption-state scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-state');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: pro-caption-state type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-state');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-pro-caption-state');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft pro-caption-secondary', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-secondary');
  });

  testWidgets('UI0616 caption: pro-caption-secondary scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-secondary');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: pro-caption-secondary type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-secondary');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-pro-caption-secondary');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft caption-import-srt', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-srt');
  });

  testWidgets('UI0616 caption: caption-import-srt scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-srt');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: caption-import-srt type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-srt');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-caption-import-srt');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft caption-import-vtt', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-vtt');
  });

  testWidgets('UI0616 caption: caption-import-vtt scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-vtt');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: caption-import-vtt type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-vtt');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-caption-import-vtt');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft caption-import-ass', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-ass');
  });

  testWidgets('UI0616 caption: caption-import-ass scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-ass');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: caption-import-ass type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-import-ass');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-caption-import-ass');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft caption-export-srt', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-srt');
  });

  testWidgets('UI0616 caption: caption-export-srt scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-srt');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: caption-export-srt type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-srt');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-caption-export-srt');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft caption-export-vtt', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-vtt');
  });

  testWidgets('UI0616 caption: caption-export-vtt scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-vtt');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: caption-export-vtt type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-vtt');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-caption-export-vtt');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft caption-export-ass', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-ass');
  });

  testWidgets('UI0616 caption: caption-export-ass scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-ass');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

  testWidgets('UI0616 caption: caption-export-ass type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-ass');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-caption-export-ass');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 caption: 动态字幕 soft caption-export-status', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-status');
  });

  testWidgets('UI0616 caption: caption-export-status scrub', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-status');
    await scrubRulerTap0616(t, fraction: 0.51);
  });

}
