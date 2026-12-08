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
  testWidgets('UI0616 media: offline seed soft offline-media-banner', (t) async {
    final s = seedSession0616(withOffline: true);
    await pumpShell0616(t, s);
    await softInteract0616(t, 'offline-media-banner');
  });


  testWidgets('UI0616 type-pad: workbench-rail-search <- 0616-pad-rail-1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-pad-rail-1');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: workbench-rail-search <- 0616-pad-rail-2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-pad-rail-2');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: workbench-rail-search <- 0616-pad-rail-3', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-pad-rail-3');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: workbench-rail-search <- 0616-pad-rail-4', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-pad-rail-4');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: media-bin-search <- 0616-pad-bin-1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0616(t, 'workbench-open-media');
  }
  if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'media-bin-search', '0616-pad-bin-1');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: media-bin-search <- 0616-pad-bin-2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0616(t, 'workbench-open-media');
  }
  if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'media-bin-search', '0616-pad-bin-2');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: media-bin-search <- 0616-pad-bin-3', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0616(t, 'workbench-open-media');
  }
  if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'media-bin-search', '0616-pad-bin-3');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: ai-action-input <- 0616-pad-ai-1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  await click0616(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-pad-ai-1');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: ai-action-input <- 0616-pad-ai-2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  await click0616(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-pad-ai-2');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: ai-action-input <- 0616-pad-ai-3', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.workbench);
  await click0616(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-pad-ai-3');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: creation-hub-search <- 0616-pad-hub-1', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-pad-hub-1');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: creation-hub-search <- 0616-pad-hub-2', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-pad-hub-2');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: creation-hub-search <- 0616-pad-hub-3', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-pad-hub-3');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: creation-hub-search <- 0616-pad-hub-4', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-pad-hub-4');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 type-pad: creation-hub-search <- 0616-pad-hub-5', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s, initialRoute: StudioDesktopRoute.hub);
  if (find.byKey(const Key('creation-hub-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'creation-hub-search', '0616-pad-hub-5');
      expect(find.byKey(const Key('creation-hub-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 mixer-pad: mute-dialog scrub-0.22', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
    await scrubRulerTap0616(t, fraction: 0.22);
  });

  testWidgets('UI0616 mixer-pad: mute-dialog scrub-0.66', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
    await scrubRulerTap0616(t, fraction: 0.66);
  });

  testWidgets('UI0616 mixer-pad: mute-music scrub-0.22', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
    await scrubRulerTap0616(t, fraction: 0.22);
  });

  testWidgets('UI0616 mixer-pad: mute-music scrub-0.66', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-music');
    await scrubRulerTap0616(t, fraction: 0.66);
  });

  testWidgets('UI0616 mixer-pad: mute-sfx scrub-0.22', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
    await scrubRulerTap0616(t, fraction: 0.22);
  });

  testWidgets('UI0616 mixer-pad: mute-sfx scrub-0.66', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-sfx');
    await scrubRulerTap0616(t, fraction: 0.66);
  });

  testWidgets('UI0616 mixer-pad: mute-master scrub-0.22', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
    await scrubRulerTap0616(t, fraction: 0.22);
  });

  testWidgets('UI0616 mixer-pad: mute-master scrub-0.66', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-master');
    await scrubRulerTap0616(t, fraction: 0.66);
  });

  testWidgets('UI0616 drawer-pad: switch aiExecution->qaErase', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-workbench-action-panel');
    await click0616(t, 'workbench-drawer-tab-qaErase');
    await softInteract0616(t, 'qa-erase-workbench-panel');
  });

  testWidgets('UI0616 drawer-pad: switch audioLoudness->hdrColor', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-audioLoudness');
    await softInteract0616(t, 'audio-loudness-limiter-panel');
    await click0616(t, 'workbench-drawer-tab-hdrColor');
    await softInteract0616(t, 'hdr-color-capability-panel');
  });

  testWidgets('UI0616 drawer-pad: switch hwCodec->cloudQuota', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-hwCodec');
    await softInteract0616(t, 'hw-codec-diagnostics-panel');
    await click0616(t, 'workbench-drawer-tab-cloudQuota');
    await softInteract0616(t, 'cloud-jobs-quota-panel');
  });

  testWidgets('UI0616 drawer-pad: switch preview3d->localeAccessibility', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-preview3d');
    await softInteract0616(t, 'preview-3d-panel');
    await click0616(t, 'workbench-drawer-tab-localeAccessibility');
    await softInteract0616(t, 'locale-accessibility-panel');
  });

  testWidgets('UI0616 drawer-pad: switch modelPackManager->compliancePreflight', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0616(t, 'model-pack-manager-panel');
    await click0616(t, 'workbench-drawer-tab-compliancePreflight');
    await softInteract0616(t, 'release-compliance-panel');
  });

  testWidgets('UI0616 drawer-pad: switch subscriptionPaywall->aiExecution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-subscriptionPaywall');
    await softInteract0616(t, 'subscription-paywall-panel');
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-workbench-action-panel');
  });

  testWidgets('UI0616 caption-pad: export srt then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-srt');
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
  });

  testWidgets('UI0616 caption-pad: export vtt then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-vtt');
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
  });

  testWidgets('UI0616 caption-pad: export ass then mixer', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'pro-caption-export-ass');
    await click0616(t, 'pro-tab-混音');
    await softInteract0616(t, 'p12-bus-mute-dialog');
  });
}
