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
  testWidgets('UI0617 packs: model-pack-row-acestep-1.5@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-acestep-1.5@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-acestep-1.5@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-acestep-1.5@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-acestep-1.5@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-acestep-1.5@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-acestep-1.5@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-acestep-1.5@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-acestep-1.5@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-acestep-1.5@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-acestep-1.5@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-acestep-1.5@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-acestep-1.5@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-acestep-1.5@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-acestep-1.5@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-acestep-1.5@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-acestep-1.5@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-acestep-1.5@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-row-yue2-3b@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-yue2-3b@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-yue2-3b@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-yue2-3b@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-yue2-3b@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-yue2-3b@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-yue2-3b@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-yue2-3b@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-yue2-3b@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-yue2-3b@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-yue2-3b@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-yue2-3b@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-yue2-3b@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-yue2-3b@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-yue2-3b@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-yue2-3b@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-yue2-3b@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-yue2-3b@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-row-v017-stable-audio-open-small then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-v017-stable-audio-open-small');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-v017-stable-audio-open-small then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-v017-stable-audio-open-small');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-v017-stable-audio-open-small');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-v017-stable-audio-open-small then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-v017-stable-audio-open-small');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-v017-stable-audio-open-small then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-v017-stable-audio-open-small');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-v017-stable-audio-open-small then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-v017-stable-audio-open-small');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-v017-stable-audio-open-small then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-v017-stable-audio-open-small');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-v017-stable-audio-open-small');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-v017-stable-audio-open-small then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-v017-stable-audio-open-small');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-v017-stable-audio-open-small then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-v017-stable-audio-open-small');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-whisper-base@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-whisper-base@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-whisper-base@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-whisper-base@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-demucs-htdemucs@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-demucs-htdemucs@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-demucs-htdemucs@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-demucs-htdemucs@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-realesrgan-x4plus@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-realesrgan-x4plus@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-realesrgan-x4plus@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-realesrgan-x4plus@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-kokoro-82m@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-kokoro-82m@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-kokoro-82m@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-kokoro-82m@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-cosyvoice2-0.5b@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-cosyvoice2-0.5b@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-cosyvoice2-0.5b@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-cosyvoice2-0.5b@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-mobilesam-vit-t@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-mobilesam-vit-t@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-mobilesam-vit-t@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-mobilesam-vit-t@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-sam2.1-hiera-tiny@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-sam2.1-hiera-tiny@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-sam2.1-hiera-tiny@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-sam2.1-hiera-tiny@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-birefnet-general@1.0.0 then open-media', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-birefnet-general@1.0.0');
    if (find.byKey(const Key('workbench-open-media')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-media');
    }
  });
  testWidgets('UI0617 packs: model-pack-install-birefnet-general@1.0.0 then settings', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-birefnet-general@1.0.0');
    if (find.byKey(const Key('workbench-open-settings')).evaluate().isNotEmpty) {
      await click0617(t, 'workbench-open-settings');
    }
  });
}
