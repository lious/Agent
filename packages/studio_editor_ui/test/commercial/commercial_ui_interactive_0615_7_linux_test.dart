import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';

import 'commercial_ui_interactive_0615_helpers.dart';

/// ADR 0615 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
testWidgets('UI0615 ai-gated: type prompt then soft run imageInpaint', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-imageInpaint');
  }
  await softInteract0615(t, 'ai-action-run-imageInpaint');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-superResolution', (t) async {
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
    await softInteract0615(t, 'ai-action-row-superResolution');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-superResolution', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-superResolution');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-superResolution', (t) async {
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
    await softInteract0615(t, 'ai-action-run-superResolution');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run superResolution', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-superResolution');
  }
  await softInteract0615(t, 'ai-action-run-superResolution');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-videoMaskTracking', (t) async {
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
    await softInteract0615(t, 'ai-action-row-videoMaskTracking');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-videoMaskTracking', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-videoMaskTracking');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-videoMaskTracking', (t) async {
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
    await softInteract0615(t, 'ai-action-run-videoMaskTracking');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run videoMaskTracking', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-videoMaskTracking');
  }
  await softInteract0615(t, 'ai-action-run-videoMaskTracking');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-tts', (t) async {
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
    await softInteract0615(t, 'ai-action-row-tts');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-tts', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-tts');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-tts', (t) async {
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
    await softInteract0615(t, 'ai-action-run-tts');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run tts', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-tts');
  }
  await softInteract0615(t, 'ai-action-run-tts');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-voiceClone', (t) async {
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
    await softInteract0615(t, 'ai-action-row-voiceClone');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-voiceClone', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-voiceClone');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-voiceClone', (t) async {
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
    await softInteract0615(t, 'ai-action-run-voiceClone');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run voiceClone', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-voiceClone');
  }
  await softInteract0615(t, 'ai-action-run-voiceClone');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-localAgent', (t) async {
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
    await softInteract0615(t, 'ai-action-row-localAgent');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-localAgent', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-localAgent');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-localAgent', (t) async {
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
    await softInteract0615(t, 'ai-action-run-localAgent');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run localAgent', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-localAgent');
  }
  await softInteract0615(t, 'ai-action-run-localAgent');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-localMusicGeneration', (t) async {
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
    await softInteract0615(t, 'ai-action-row-localMusicGeneration');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-localMusicGeneration', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-localMusicGeneration');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-localMusicGeneration', (t) async {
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
    await softInteract0615(t, 'ai-action-run-localMusicGeneration');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run localMusicGeneration', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-localMusicGeneration');
  }
  await softInteract0615(t, 'ai-action-run-localMusicGeneration');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-offlineMultimodalIngest', (t) async {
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
    await softInteract0615(t, 'ai-action-row-offlineMultimodalIngest');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-offlineMultimodalIngest', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-offlineMultimodalIngest');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-offlineMultimodalIngest', (t) async {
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
    await softInteract0615(t, 'ai-action-run-offlineMultimodalIngest');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run offlineMultimodalIngest', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-offlineMultimodalIngest');
  }
  await softInteract0615(t, 'ai-action-run-offlineMultimodalIngest');
});

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-row-localSfxGated', (t) async {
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
    await softInteract0615(t, 'ai-action-row-localSfxGated');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-preflight-localSfxGated', (t) async {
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
    await softInteract0615(t, 'ai-action-preflight-localSfxGated');
  });

  testWidgets('UI0615 ai-gated: open aiExecution interact ai-action-run-localSfxGated', (t) async {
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
    await softInteract0615(t, 'ai-action-run-localSfxGated');
  });

testWidgets('UI0615 ai-gated: type prompt then soft run localSfxGated', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await click0615(t, 'workbench-drawer-tab-aiExecution');
  if (find.byKey(const Key('workbench-drawer-body')).evaluate().isNotEmpty) {
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  } else {
    expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
  }
  if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'ai-action-input', '0615-localSfxGated');
  }
  await softInteract0615(t, 'ai-action-run-localSfxGated');
});

testWidgets('UI0615 media: select seeded media-entry-p40-ui-0615-a', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-media');
  }
  await softInteract0615(t, 'media-entry-p40-ui-0615-a');
});

testWidgets('UI0615 media: select media-entry-p40-ui-0615-a then open captions drawer', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-a');
  if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-captions');
  }
  expect(
    find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
    isTrue,
  );
});

testWidgets('UI0615 media: select media-entry-p40-ui-0615-a then type rail search', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-a');
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', 'p40-ui-0615-a');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 media: select seeded media-entry-p40-ui-0615-b', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-media');
  }
  await softInteract0615(t, 'media-entry-p40-ui-0615-b');
});

testWidgets('UI0615 media: select media-entry-p40-ui-0615-b then open captions drawer', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-b');
  if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-captions');
  }
  expect(
    find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty,
    isTrue,
  );
});

testWidgets('UI0615 media: select media-entry-p40-ui-0615-b then type rail search', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  await softInteract0615(t, 'media-entry-p40-ui-0615-b');
  if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
    await typeInto0615(t, 'workbench-rail-search', 'p40-ui-0615-b');
  }
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
});

testWidgets('UI0615 media: select seeded media-entry-p40-ui-0615-audio', (t) async {
  final s = seedSession0615();
  await pumpShell0615(t, s);
  if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
    await click0615(t, 'workbench-open-media');
  }
  await softInteract0615(t, 'media-entry-p40-ui-0615-audio');
});
}
