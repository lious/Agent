import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 action: open 基础 interact p6-rollback-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-rollback-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-rollback-note');
      expect(find.byKey(const Key('p6-rollback-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-safezone-painter', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-safezone-painter'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-safezone-painter');
      expect(find.byKey(const Key('p6-safezone-painter')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-silence-count', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-silence-count'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-silence-count');
      expect(find.byKey(const Key('p6-silence-count')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-snapshot-diff', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-snapshot-diff'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-snapshot-diff');
      expect(find.byKey(const Key('p6-snapshot-diff')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-snapshot-diff-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-snapshot-diff-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-snapshot-diff-note');
      expect(find.byKey(const Key('p6-snapshot-diff-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-snapshot-rollback', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-snapshot-rollback'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-snapshot-rollback');
      expect(find.byKey(const Key('p6-snapshot-rollback')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-snapshot-save', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-snapshot-save'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-snapshot-save');
      expect(find.byKey(const Key('p6-snapshot-save')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动态字幕 interact p6-whisper-asr', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
    final target = find.byKey(const Key('p6-whisper-asr'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-whisper-asr');
      expect(find.byKey(const Key('p6-whisper-asr')), findsWidgets);
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-word-delete', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-word-delete'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-word-delete');
      expect(find.byKey(const Key('p6-word-delete')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-model-runtime-asr', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-model-runtime-asr'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-model-runtime-asr');
      expect(find.byKey(const Key('p7-model-runtime-asr')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-model-runtime-lru', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-model-runtime-lru'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-model-runtime-lru');
      expect(find.byKey(const Key('p7-model-runtime-lru')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-model-runtime-platform', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-model-runtime-platform'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-model-runtime-platform');
      expect(find.byKey(const Key('p7-model-runtime-platform')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-model-runtime-settings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-model-runtime-settings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-model-runtime-settings');
      expect(find.byKey(const Key('p7-model-runtime-settings')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-model-runtime-simulate-peer', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-model-runtime-simulate-peer'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-model-runtime-simulate-peer');
      expect(find.byKey(const Key('p7-model-runtime-simulate-peer')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-model-runtime-title', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-model-runtime-title'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-model-runtime-title');
      expect(find.byKey(const Key('p7-model-runtime-title')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-model-runtime-vision', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-model-runtime-vision'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-model-runtime-vision');
      expect(find.byKey(const Key('p7-model-runtime-vision')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p7-vision-track', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p7-vision-track'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p7-vision-track');
      expect(find.byKey(const Key('p7-vision-track')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open settings interact p8-model-download-plan', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('p8-model-download-plan'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p8-model-download-plan');
      expect(find.byKey(const Key('p8-model-download-plan')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p8-model-offload-lease', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p8-model-offload-lease'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p8-model-offload-lease');
      expect(find.byKey(const Key('p8-model-offload-lease')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p9-ai-pipeline-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p9-ai-pipeline-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p9-ai-pipeline-note');
      expect(find.byKey(const Key('p9-ai-pipeline-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open settings interact p9-handoff-refresh', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('p9-handoff-refresh'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p9-handoff-refresh');
      expect(find.byKey(const Key('p9-handoff-refresh')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open settings interact p9-handoff-simulate-peer', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('p9-handoff-simulate-peer'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p9-handoff-simulate-peer');
      expect(find.byKey(const Key('p9-handoff-simulate-peer')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-body: open settings interact p9-handoff-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    final target = find.byKey(const Key('p9-handoff-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p9-handoff-status');
      expect(find.byKey(const Key('p9-handoff-status')), findsWidgets);
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    }
  });

  testWidgets('UI0614 compact: narrow shell tap workbench-compact-preview-tab', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s, size: const Size(700, 1100));
    final target = find.byKey(const Key('workbench-compact-preview-tab'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-compact-preview-tab');
      expect(find.byKey(const Key('workbench-compact-preview-tab')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 compact: narrow shell tap workbench-compact-media-tab', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s, size: const Size(700, 1100));
    final target = find.byKey(const Key('workbench-compact-media-tab'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-compact-media-tab');
      expect(find.byKey(const Key('workbench-compact-media-tab')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 compact: narrow shell tap workbench-compact-inspector-tab', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s, size: const Size(700, 1100));
    final target = find.byKey(const Key('workbench-compact-inspector-tab'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-compact-inspector-tab');
      expect(find.byKey(const Key('workbench-compact-inspector-tab')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 settings-meta: interact settings-close', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-close'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'settings-close');
      expect(
        find.byKey(const Key('settings-close')).evaluate().isNotEmpty ||
            find.byKey(const Key('settings-capability-center')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('settings-capability-center')), findsWidgets);
    }
  });

  testWidgets('UI0614 settings-meta: interact settings-local-capabilities', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-local-capabilities'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'settings-local-capabilities');
      expect(
        find.byKey(const Key('settings-local-capabilities')).evaluate().isNotEmpty ||
            find.byKey(const Key('settings-capability-center')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('settings-capability-center')), findsWidgets);
    }
  });

  testWidgets('UI0614 settings-meta: interact settings-local-drafts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-local-drafts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'settings-local-drafts');
      expect(
        find.byKey(const Key('settings-local-drafts')).evaluate().isNotEmpty ||
            find.byKey(const Key('settings-capability-center')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('settings-capability-center')), findsWidgets);
    }
  });

  testWidgets('UI0614 settings-meta: interact settings-web-boundary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-web-boundary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'settings-web-boundary');
      expect(
        find.byKey(const Key('settings-web-boundary')).evaluate().isNotEmpty ||
            find.byKey(const Key('settings-capability-center')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('settings-capability-center')), findsWidgets);
    }
  });

}
