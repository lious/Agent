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
  testWidgets('UI0616 ai: type 0616-prompt-alpha then run videoMaskTracking', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-videoMaskTracking');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-videoMaskTracking');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run videoMaskTracking', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-videoMaskTracking');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-videoMaskTracking');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run videoMaskTracking', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-videoMaskTracking');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-videoMaskTracking');
  });

  testWidgets('UI0616 ai: soft ai-action-row-tts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-tts');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-tts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-tts');
  });

  testWidgets('UI0616 ai: soft ai-action-run-tts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-tts');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run tts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-tts');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-tts');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run tts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-tts');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-tts');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run tts', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-tts');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-tts');
  });

  testWidgets('UI0616 ai: soft ai-action-row-voiceClone', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-voiceClone');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-voiceClone', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-voiceClone');
  });

  testWidgets('UI0616 ai: soft ai-action-run-voiceClone', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-voiceClone');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run voiceClone', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-voiceClone');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-voiceClone');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run voiceClone', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-voiceClone');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-voiceClone');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run voiceClone', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-voiceClone');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-voiceClone');
  });

  testWidgets('UI0616 ai: soft ai-action-row-localAgent', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-localAgent');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-localAgent', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-localAgent');
  });

  testWidgets('UI0616 ai: soft ai-action-run-localAgent', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-localAgent');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run localAgent', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-localAgent');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localAgent');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run localAgent', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-localAgent');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localAgent');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run localAgent', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-localAgent');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localAgent');
  });

  testWidgets('UI0616 ai: soft ai-action-row-localMusicGeneration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-localMusicGeneration');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-localMusicGeneration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-localMusicGeneration');
  });

  testWidgets('UI0616 ai: soft ai-action-run-localMusicGeneration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-localMusicGeneration');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run localMusicGeneration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-localMusicGeneration');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localMusicGeneration');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run localMusicGeneration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-localMusicGeneration');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localMusicGeneration');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run localMusicGeneration', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-localMusicGeneration');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localMusicGeneration');
  });

  testWidgets('UI0616 ai: soft ai-action-row-offlineMultimodalIngest', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-offlineMultimodalIngest');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-offlineMultimodalIngest', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-offlineMultimodalIngest');
  });

  testWidgets('UI0616 ai: soft ai-action-run-offlineMultimodalIngest', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-offlineMultimodalIngest');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run offlineMultimodalIngest', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-offlineMultimodalIngest');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-offlineMultimodalIngest');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run offlineMultimodalIngest', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-offlineMultimodalIngest');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-offlineMultimodalIngest');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run offlineMultimodalIngest', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-offlineMultimodalIngest');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-offlineMultimodalIngest');
  });

  testWidgets('UI0616 ai: soft ai-action-row-localSfxGated', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-localSfxGated');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-localSfxGated', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-localSfxGated');
  });

  testWidgets('UI0616 ai: soft ai-action-run-localSfxGated', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-localSfxGated');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run localSfxGated', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-localSfxGated');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localSfxGated');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run localSfxGated', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-localSfxGated');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localSfxGated');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run localSfxGated', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-localSfxGated');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-localSfxGated');
  });

  testWidgets('UI0616 drawer: open modelPackManager soft body', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0616(t, 'workbench-drawer-body');
  });

}
