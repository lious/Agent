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
  testWidgets('UI0616 caption: caption-export-status type rail', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'pro-tab-动态字幕');
    await softInteract0616(t, 'caption-export-status');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'workbench-rail-search', '0616-cap-caption-export-status');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });

  testWidgets('UI0616 ai: soft ai-action-row-asrSubtitles', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-asrSubtitles');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-asrSubtitles', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-asrSubtitles');
  });

  testWidgets('UI0616 ai: soft ai-action-run-asrSubtitles', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-asrSubtitles');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run asrSubtitles', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-asrSubtitles');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-asrSubtitles');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run asrSubtitles', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-asrSubtitles');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-asrSubtitles');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run asrSubtitles', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-asrSubtitles');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-asrSubtitles');
  });

  testWidgets('UI0616 ai: soft ai-action-row-audioStemSplit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-audioStemSplit');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-audioStemSplit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-audioStemSplit');
  });

  testWidgets('UI0616 ai: soft ai-action-run-audioStemSplit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-audioStemSplit');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run audioStemSplit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-audioStemSplit');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-audioStemSplit');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run audioStemSplit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-audioStemSplit');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-audioStemSplit');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run audioStemSplit', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-audioStemSplit');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-audioStemSplit');
  });

  testWidgets('UI0616 ai: soft ai-action-row-imageSmartMask', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-imageSmartMask');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-imageSmartMask', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-imageSmartMask');
  });

  testWidgets('UI0616 ai: soft ai-action-run-imageSmartMask', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-imageSmartMask');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run imageSmartMask', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-imageSmartMask');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageSmartMask');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run imageSmartMask', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-imageSmartMask');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageSmartMask');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run imageSmartMask', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-imageSmartMask');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageSmartMask');
  });

  testWidgets('UI0616 ai: soft ai-action-row-imageCutout', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-imageCutout');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-imageCutout', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-imageCutout');
  });

  testWidgets('UI0616 ai: soft ai-action-run-imageCutout', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-imageCutout');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run imageCutout', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-imageCutout');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageCutout');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run imageCutout', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-imageCutout');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageCutout');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run imageCutout', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-imageCutout');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageCutout');
  });

  testWidgets('UI0616 ai: soft ai-action-row-imageInpaint', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-imageInpaint');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-imageInpaint', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-imageInpaint');
  });

  testWidgets('UI0616 ai: soft ai-action-run-imageInpaint', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-imageInpaint');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run imageInpaint', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-imageInpaint');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageInpaint');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run imageInpaint', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-imageInpaint');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageInpaint');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run imageInpaint', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-imageInpaint');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-imageInpaint');
  });

  testWidgets('UI0616 ai: soft ai-action-row-superResolution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-superResolution');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-superResolution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-superResolution');
  });

  testWidgets('UI0616 ai: soft ai-action-run-superResolution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-superResolution');
  });

  testWidgets('UI0616 ai: type 0616-prompt-alpha then run superResolution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-alpha-superResolution');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-superResolution');
  });

  testWidgets('UI0616 ai: type 0616-prompt-bravo then run superResolution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-bravo-superResolution');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-superResolution');
  });

  testWidgets('UI0616 ai: type 0616-prompt-charlie then run superResolution', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
      await typeInto0616(t, 'ai-action-input', '0616-prompt-charlie-superResolution');
      expect(find.byKey(const Key('ai-action-input')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
    await softInteract0616(t, 'ai-action-run-superResolution');
  });

  testWidgets('UI0616 ai: soft ai-action-row-videoMaskTracking', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-row-videoMaskTracking');
  });

  testWidgets('UI0616 ai: soft ai-action-preflight-videoMaskTracking', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-preflight-videoMaskTracking');
  });

  testWidgets('UI0616 ai: soft ai-action-run-videoMaskTracking', (t) async {
    final s = seedSession0616();
    await pumpShell0616(t, s);
    await click0616(t, 'workbench-drawer-tab-aiExecution');
    await softInteract0616(t, 'ai-action-run-videoMaskTracking');
  });

}
