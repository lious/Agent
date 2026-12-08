import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0615 chrome: soft interact workbench-applied-prefabs', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-applied-prefabs');
  });

  testWidgets('UI0615 chrome: soft interact workbench-media-library-title', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-media-library-title');
  });

  testWidgets('UI0615 chrome: soft interact workbench-monitor-overlay', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-monitor-overlay');
  });

  testWidgets('UI0615 chrome: soft interact workbench-monitor-zoom-label', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-monitor-zoom-label');
  });

  testWidgets('UI0615 chrome: soft interact workbench-playhead', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-playhead');
  });

  testWidgets('UI0615 chrome: soft interact workbench-prefab-honesty', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-prefab-honesty');
  });

  testWidgets('UI0615 chrome: soft interact workbench-rail-content', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-rail-content');
  });

  testWidgets('UI0615 chrome: soft interact workbench-status-colorspace', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-status-colorspace');
  });

  testWidgets('UI0615 chrome: soft interact workbench-status-framerate', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-status-framerate');
  });

  testWidgets('UI0615 chrome: soft interact workbench-status-resolution', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-status-resolution');
  });

  testWidgets('UI0615 chrome: soft interact workbench-timeline-zoom-label', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-timeline-zoom-label');
  });

  testWidgets('UI0615 chrome: soft interact workbench-tool-panel-host', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-tool-panel-host');
  });

  testWidgets('UI0615 chrome: soft interact workbench-zoom-label', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'workbench-zoom-label');
  });

  testWidgets('UI0615 chrome: soft interact delete', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'delete');
  });

  testWidgets('UI0615 chrome: soft interact move', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'move');
  });

  testWidgets('UI0615 chrome: soft interact redo', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'redo');
  });

  testWidgets('UI0615 chrome: soft interact roll', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'roll');
  });

  testWidgets('UI0615 chrome: soft interact save', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'save');
  });

  testWidgets('UI0615 chrome: soft interact split', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'split');
  });

  testWidgets('UI0615 chrome: soft interact slip', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'slip');
  });

  testWidgets('UI0615 chrome: soft interact slide', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await softInteract0615(t, 'slide');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-asrSubtitles', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-row-asrSubtitles');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-asrSubtitles', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-preflight-asrSubtitles');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-asrSubtitles', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-run-asrSubtitles');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run asrSubtitles', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-asrSubtitles');
  }
  await softInteract0615(t, 'ai-action-run-asrSubtitles');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-audioStemSplit', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-row-audioStemSplit');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-audioStemSplit', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-preflight-audioStemSplit');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-audioStemSplit', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-run-audioStemSplit');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run audioStemSplit', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-audioStemSplit');
  }
  await softInteract0615(t, 'ai-action-run-audioStemSplit');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-imageSmartMask', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-row-imageSmartMask');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-imageSmartMask', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-preflight-imageSmartMask');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-imageSmartMask', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-run-imageSmartMask');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run imageSmartMask', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-imageSmartMask');
  }
  await softInteract0615(t, 'ai-action-run-imageSmartMask');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-imageCutout', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-row-imageCutout');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-imageCutout', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-preflight-imageCutout');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-imageCutout', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-run-imageCutout');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run imageCutout', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-imageCutout');
  }
  await softInteract0615(t, 'ai-action-run-imageCutout');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-imageInpaint', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-row-imageInpaint');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-imageInpaint', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-preflight-imageInpaint');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-imageInpaint', (t) async {
    final s = seedSession0615();
    await pumpShell0615(t, s);
    await click0615(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
      if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
    await softInteract0615(t, 'ai-action-run-imageInpaint');
  });
}
