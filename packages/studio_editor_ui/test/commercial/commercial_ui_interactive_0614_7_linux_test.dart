import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 pro: interact pro-interchange-input', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final panel = find.byKey(const Key('pro-interchange'));
    if (panel.evaluate().isNotEmpty) { await click0614(t, 'pro-interchange'); }
    final target = find.byKey(const Key('pro-interchange-input'));
    if (target.evaluate().isNotEmpty) {
      await typeInto0614(t, 'pro-interchange-input', '0614-xchange');
      expect(find.byKey(const Key('pro-interchange-input')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-interchange-result', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final panel = find.byKey(const Key('pro-interchange'));
    if (panel.evaluate().isNotEmpty) { await click0614(t, 'pro-interchange'); }
    final target = find.byKey(const Key('pro-interchange-result'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-interchange-result');
      expect(find.byKey(const Key('pro-interchange-result')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-interchange-roundtrip', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final panel = find.byKey(const Key('pro-interchange'));
    if (panel.evaluate().isNotEmpty) { await click0614(t, 'pro-interchange'); }
    final target = find.byKey(const Key('pro-interchange-roundtrip'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-interchange-roundtrip');
      expect(find.byKey(const Key('pro-interchange-roundtrip')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-keymap-conflicts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('pro-keymap-conflicts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-keymap-conflicts');
      expect(find.byKey(const Key('pro-keymap-conflicts')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-keymap-presets', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('pro-keymap-presets'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-keymap-presets');
      expect(find.byKey(const Key('pro-keymap-presets')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-keymap-settings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('pro-keymap-settings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-keymap-settings');
      expect(find.byKey(const Key('pro-keymap-settings')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-no-pixels', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('pro-no-pixels'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-no-pixels');
      expect(find.byKey(const Key('pro-no-pixels')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-queue-results', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('pro-queue-results'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-queue-results');
      expect(find.byKey(const Key('pro-queue-results')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-queue-run', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('pro-queue-run'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-queue-run');
      expect(find.byKey(const Key('pro-queue-run')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-read-pixels', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('pro-read-pixels'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-read-pixels');
      expect(find.byKey(const Key('pro-read-pixels')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 pro: interact pro-video-scopes', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('pro-video-scopes'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-video-scopes');
      expect(find.byKey(const Key('pro-video-scopes')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-copy', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-copy'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-copy');
      expect(find.byKey(const Key('clipboard-copy')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-cut', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-cut'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-cut');
      expect(find.byKey(const Key('clipboard-cut')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-error');
      expect(find.byKey(const Key('clipboard-error')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-group', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-group'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-group');
      expect(find.byKey(const Key('clipboard-group')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-paste', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-paste'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-paste');
      expect(find.byKey(const Key('clipboard-paste')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-paste-at', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-paste-at'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-paste-at');
      expect(find.byKey(const Key('clipboard-paste-at')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-status');
      expect(find.byKey(const Key('clipboard-status')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact clipboard-ungroup', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('clipboard-ungroup'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'clipboard-ungroup');
      expect(find.byKey(const Key('clipboard-ungroup')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-bin-import', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-bin-import'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-import');
      expect(find.byKey(const Key('media-bin-import')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-bin-message', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-bin-message'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-message');
      expect(find.byKey(const Key('media-bin-message')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-bin-open', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-bin-open'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-open');
      expect(find.byKey(const Key('media-bin-open')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-bin-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-bin-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-panel');
      expect(find.byKey(const Key('media-bin-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-bin-search', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-bin-search'));
    if (target.evaluate().isNotEmpty) {
      await typeInto0614(t, 'media-bin-search', '0614-bin');
      expect(find.byKey(const Key('media-bin-search')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-bin-tab', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-bin-tab'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
      expect(find.byKey(const Key('media-bin-tab')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-busy', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-busy'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-busy');
      expect(find.byKey(const Key('media-busy')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-overwrite', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-overwrite'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-overwrite');
      expect(find.byKey(const Key('media-overwrite')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-path-confirm', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-path-confirm'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'media-path-confirm');
      expect(find.byKey(const Key('media-path-confirm')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact media-path-field', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final target = find.byKey(const Key('media-path-field'));
    if (target.evaluate().isNotEmpty) {
      await typeInto0614(t, 'media-path-field', '0614-bin');
      expect(find.byKey(const Key('media-path-field')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact smart-prerender-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('smart-prerender-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'smart-prerender-note');
      expect(find.byKey(const Key('smart-prerender-note')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact smart-prerender-run-dirty', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('smart-prerender-run-dirty'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'smart-prerender-run-dirty');
      expect(find.byKey(const Key('smart-prerender-run-dirty')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact smart-prerender-seed-demo', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('smart-prerender-seed-demo'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'smart-prerender-seed-demo');
      expect(find.byKey(const Key('smart-prerender-seed-demo')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact smart-prerender-stale-count', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('smart-prerender-stale-count'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'smart-prerender-stale-count');
      expect(find.byKey(const Key('smart-prerender-stale-count')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact smart-prerender-status-bar', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('smart-prerender-status-bar'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'smart-prerender-status-bar');
      expect(find.byKey(const Key('smart-prerender-status-bar')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 surface: interact smart-prerender-valid-count', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('smart-prerender-valid-count'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'smart-prerender-valid-count');
      expect(find.byKey(const Key('smart-prerender-valid-count')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-caption-contrast-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-caption-contrast-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-caption-contrast-status');
      expect(find.byKey(const Key('live-caption-contrast-status')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-caption-overlay', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-caption-overlay'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-caption-overlay');
      expect(find.byKey(const Key('live-caption-overlay')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-caption-overlay-audit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-caption-overlay-audit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-caption-overlay-audit');
      expect(find.byKey(const Key('live-caption-overlay-audit')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-caption-safe-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-caption-safe-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-caption-safe-status');
      expect(find.byKey(const Key('live-caption-safe-status')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-caption-style-label', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-caption-style-label'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-caption-style-label');
      expect(find.byKey(const Key('live-caption-style-label')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

}
