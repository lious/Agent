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
  testWidgets('UI0617 packs: model-pack-capability-asrSubtitles then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-asrSubtitles');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-asrSubtitles then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-asrSubtitles');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-asrSubtitles');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-asrSubtitles then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-asrSubtitles');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-audioStemSplit then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-audioStemSplit');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-audioStemSplit then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-audioStemSplit');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-audioStemSplit');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-audioStemSplit then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-audioStemSplit');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-imageSmartMask then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageSmartMask');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-imageSmartMask then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageSmartMask');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-imageSmartMask');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-imageSmartMask then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageSmartMask');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-imageCutout then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageCutout');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-imageCutout then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageCutout');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-imageCutout');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-imageCutout then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageCutout');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-imageInpaint then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageInpaint');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-imageInpaint then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageInpaint');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-imageInpaint');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-imageInpaint then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-imageInpaint');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-superResolution then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-superResolution');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-superResolution then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-superResolution');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-superResolution');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-superResolution then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-superResolution');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-videoMaskTracking then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-videoMaskTracking');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-videoMaskTracking then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-videoMaskTracking');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-videoMaskTracking');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-videoMaskTracking then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-videoMaskTracking');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-tts then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-tts');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-tts then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-tts');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-tts');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-tts then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-tts');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-voiceClone then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-voiceClone');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-voiceClone then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-voiceClone');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-voiceClone');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-voiceClone then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-voiceClone');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-localAgent then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localAgent');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-localAgent then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localAgent');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-localAgent');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-localAgent then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localAgent');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-localMusicGeneration then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localMusicGeneration');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-localMusicGeneration then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localMusicGeneration');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-localMusicGeneration');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-localMusicGeneration then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localMusicGeneration');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-offlineMultimodalIngest then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-offlineMultimodalIngest');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-offlineMultimodalIngest then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-offlineMultimodalIngest');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-offlineMultimodalIngest');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-offlineMultimodalIngest then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-offlineMultimodalIngest');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-capability-localSfxGated then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localSfxGated');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-capability-localSfxGated then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localSfxGated');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-capability-localSfxGated');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-capability-localSfxGated then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-capability-localSfxGated');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-license-banner then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-license-banner');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
}
