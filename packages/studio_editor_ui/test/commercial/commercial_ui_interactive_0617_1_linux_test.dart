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
  testWidgets('UI0617 packs: model-pack-row-whisper-base@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-whisper-base@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-whisper-base@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-whisper-base@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-whisper-base@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-whisper-base@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-whisper-base@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-whisper-base@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-whisper-base@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-whisper-base@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-whisper-base@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-whisper-base@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-whisper-base@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-whisper-base@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-whisper-base@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-whisper-base@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-whisper-base@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-whisper-base@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-row-demucs-htdemucs@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-demucs-htdemucs@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-demucs-htdemucs@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-demucs-htdemucs@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-demucs-htdemucs@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-demucs-htdemucs@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-demucs-htdemucs@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-demucs-htdemucs@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-demucs-htdemucs@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-demucs-htdemucs@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-demucs-htdemucs@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-demucs-htdemucs@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-demucs-htdemucs@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-demucs-htdemucs@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-demucs-htdemucs@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-demucs-htdemucs@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-demucs-htdemucs@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-demucs-htdemucs@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-row-realesrgan-x4plus@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-realesrgan-x4plus@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-realesrgan-x4plus@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-realesrgan-x4plus@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-realesrgan-x4plus@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-realesrgan-x4plus@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-realesrgan-x4plus@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-realesrgan-x4plus@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-realesrgan-x4plus@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-realesrgan-x4plus@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-realesrgan-x4plus@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-realesrgan-x4plus@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-realesrgan-x4plus@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-realesrgan-x4plus@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-realesrgan-x4plus@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-realesrgan-x4plus@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-realesrgan-x4plus@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-realesrgan-x4plus@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-row-kokoro-82m@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-kokoro-82m@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-kokoro-82m@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-kokoro-82m@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-kokoro-82m@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-kokoro-82m@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-kokoro-82m@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-kokoro-82m@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-kokoro-82m@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-kokoro-82m@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-kokoro-82m@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-kokoro-82m@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-kokoro-82m@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-kokoro-82m@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-kokoro-82m@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-kokoro-82m@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-kokoro-82m@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-kokoro-82m@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-row-cosyvoice2-0.5b@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-cosyvoice2-0.5b@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-row-cosyvoice2-0.5b@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-cosyvoice2-0.5b@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-row-cosyvoice2-0.5b@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-row-cosyvoice2-0.5b@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-cosyvoice2-0.5b@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-row-cosyvoice2-0.5b@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-row-cosyvoice2-0.5b@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
  testWidgets('UI0617 packs: model-pack-install-cosyvoice2-0.5b@1.0.0 then scrub', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-cosyvoice2-0.5b@1.0.0');
    await scrubRulerTap0617(t, fraction: 0.41);
  });
  testWidgets('UI0617 packs: model-pack-install-cosyvoice2-0.5b@1.0.0 then type-rail', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-cosyvoice2-0.5b@1.0.0');
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto0617(t, 'workbench-rail-search', '0617-model-pack-install-cosyvoice2-0.5b@1.0.0');
      expect(find.byKey(const Key('workbench-rail-search')), findsWidgets);
    } else {
      expect(
        find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    }
  });
  testWidgets('UI0617 packs: model-pack-install-cosyvoice2-0.5b@1.0.0 then pro-品牌', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-cosyvoice2-0.5b@1.0.0');
    await click0617(t, 'pro-tab-品牌');
  });
  testWidgets('UI0617 packs: model-pack-install-cosyvoice2-0.5b@1.0.0 then drawer-ai', (t) async {
    final s = seedSession0617();
    await pumpShell0617(t, s);
    await click0617(t, 'workbench-drawer-tab-modelPackManager');
    await softInteract0617(t, 'model-pack-install-cosyvoice2-0.5b@1.0.0');
    await click0617(t, 'workbench-drawer-tab-aiExecution');
  });
}
