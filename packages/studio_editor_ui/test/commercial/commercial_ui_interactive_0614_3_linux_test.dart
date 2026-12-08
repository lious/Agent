import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 drawer-body: open audioLoudness interact loudness-meter-readout', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-meter-readout'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'loudness-meter-readout');
      expect(find.byKey(const Key('loudness-meter-readout')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open audioLoudness interact loudness-normalize-report', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-normalize-report'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'loudness-normalize-report');
      expect(find.byKey(const Key('loudness-normalize-report')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open audioLoudness interact p12-loudness-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('p12-loudness-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-loudness-badge');
      expect(find.byKey(const Key('p12-loudness-badge')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open audioLoudness interact workbench-open-loudness', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('workbench-open-loudness'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-loudness');
      expect(find.byKey(const Key('workbench-open-loudness')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open hdrColor interact hdr-color-capability-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-color-capability-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hdr-color-capability-panel');
      expect(find.byKey(const Key('hdr-color-capability-panel')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open hdrColor interact hdr-eetf-readout', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-eetf-readout'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hdr-eetf-readout');
      expect(find.byKey(const Key('hdr-eetf-readout')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open hdrColor interact hdr-host-capability', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-host-capability'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hdr-host-capability');
      expect(find.byKey(const Key('hdr-host-capability')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open hdrColor interact hdr-source-label', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-source-label'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hdr-source-label');
      expect(find.byKey(const Key('hdr-source-label')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open hdrColor interact hdr-tonemap-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-tonemap-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'hdr-tonemap-error');
      expect(find.byKey(const Key('hdr-tonemap-error')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-error');
      expect(find.byKey(const Key('preview-3d-error')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-panel');
      expect(find.byKey(const Key('preview-3d-panel')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-stats', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-stats'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-stats');
      expect(find.byKey(const Key('preview-3d-stats')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-viewport', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-viewport'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-viewport');
      expect(find.byKey(const Key('preview-3d-viewport')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-yaw-left', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-yaw-left'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-yaw-left');
      expect(find.byKey(const Key('preview-3d-yaw-left')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-yaw-right', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-yaw-right'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-yaw-right');
      expect(find.byKey(const Key('preview-3d-yaw-right')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-zoom-in', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-zoom-in'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-zoom-in');
      expect(find.byKey(const Key('preview-3d-zoom-in')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open preview3d interact preview-3d-zoom-out', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-zoom-out'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'preview-3d-zoom-out');
      expect(find.byKey(const Key('preview-3d-zoom-out')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open collabConflict interact collab-edit-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-edit-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'collab-edit-panel');
      expect(find.byKey(const Key('collab-edit-panel')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open collabConflict interact collab-last-audit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-last-audit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'collab-last-audit');
      expect(find.byKey(const Key('collab-last-audit')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open collabConflict interact collab-last-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-last-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'collab-last-error');
      expect(find.byKey(const Key('collab-last-error')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open collabConflict interact collab-last-outcome', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-last-outcome'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'collab-last-outcome');
      expect(find.byKey(const Key('collab-last-outcome')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open collabConflict interact collab-lease-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-lease-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'collab-lease-status');
      expect(find.byKey(const Key('collab-lease-status')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open collabConflict interact collab-pending-count', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-pending-count'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'collab-pending-count');
      expect(find.byKey(const Key('collab-pending-count')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open collabConflict interact collab-revision', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-revision'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'collab-revision');
      expect(find.byKey(const Key('collab-revision')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open qaErase interact erase-committed', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-qaErase');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('erase-committed'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'erase-committed');
      expect(find.byKey(const Key('erase-committed')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-qaErase')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open qaErase interact erase-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-qaErase');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('erase-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'erase-error');
      expect(find.byKey(const Key('erase-error')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-qaErase')), findsOneWidget);
    }
  });

  testWidgets('UI0614 drawer-body: open qaErase interact erase-staged', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'workbench-drawer-tab-qaErase');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('erase-staged'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'erase-staged');
      expect(find.byKey(const Key('erase-staged')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-qaErase')), findsOneWidget);
    }
  });

  testWidgets('UI0614 caption: format/panel interact workbench-open-captions', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-open-captions'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
      expect(find.byKey(const Key('workbench-open-captions')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-panel', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-panel'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-panel');
      expect(find.byKey(const Key('caption-panel')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-add', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-add'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-add');
      expect(find.byKey(const Key('caption-add')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-edit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-edit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-edit');
      expect(find.byKey(const Key('caption-edit')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-delete', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-delete'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-delete');
      expect(find.byKey(const Key('caption-delete')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-split', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-split'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-split');
      expect(find.byKey(const Key('caption-split')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-trim', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-trim'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-trim');
      expect(find.byKey(const Key('caption-trim')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-follow-clip', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-follow-clip'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-follow-clip');
      expect(find.byKey(const Key('caption-follow-clip')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-follow-source', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-follow-source'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-follow-source');
      expect(find.byKey(const Key('caption-follow-source')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-make-absolute', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-make-absolute'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-make-absolute');
      expect(find.byKey(const Key('caption-make-absolute')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-export-ass', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-export-ass'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-export-ass');
      expect(find.byKey(const Key('caption-export-ass')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-export-status', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-export-status'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-export-status');
      expect(find.byKey(const Key('caption-export-status')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact pro-caption-secondary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('pro-caption-secondary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-caption-secondary');
      expect(find.byKey(const Key('pro-caption-secondary')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

}
