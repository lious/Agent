import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

const _greenCube = '''
TITLE "all-green"
LUT_3D_SIZE 2
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
''';

Future<StudioDesktopShellAppState> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s,
) async {
  const size = Size(1600, 1100);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.webDesktop,
      session: s,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const UnavailableRenderExecutor(),
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const motion.UnavailableLocalVisionTracker(),
      portraitMatter: const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
      proxyTranscoder: const UnavailableProxyTranscoder(),
      preRenderExecutor: const UnavailablePreRenderExecutor(),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<StudioDesktopShellAppState>(
    find.byType(StudioDesktopShellApp),
  );
}

void main() {
  testWidgets('desktop shell applyWorkbenchSequenceFileLut writes nle effects',
      (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final state = await pumpShell(t, s);

    final beforeEffects = s.professional.nleDocument.toJson()['effects'] as List;
    final beforeLuts = beforeEffects
        .where((e) => doc.isS2FileLutEffectType('${e['type']}'))
        .length;

    state.applyWorkbenchSequenceFileLut(_greenCube);
    await t.pump();

    final after = s.professional.nleDocument.toJson()['effects'] as List;
    final luts = after
        .where((e) => doc.isS2FileLutEffectType('${e['type']}'))
        .toList();
    expect(luts.length, beforeLuts + 1);
    expect(luts.last['parameters']['cubeText'], contains('LUT_3D_SIZE 2'));
    expect(luts.last['type'], 'fileLut');

    state.applyWorkbenchSequenceFileLutPreset('teal_orange_cinematic');
    await t.pump();
    final replaced = (s.professional.nleDocument.toJson()['effects'] as List)
        .where((e) => doc.isS2FileLutEffectType('${e['type']}'))
        .toList();
    expect(replaced, hasLength(1));
    expect(replaced.single['parameters']['cubeText'], contains('LUT_3D_SIZE'));

    state.removeWorkbenchSequenceFileLut();
    await t.pump();
    expect(
      (s.professional.nleDocument.toJson()['effects'] as List)
          .where((e) => doc.isS2FileLutEffectType('${e['type']}')),
      isEmpty,
    );
  });

  testWidgets('setLutPreset does not write nleDocument.effects fileLut',
      (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    s.professional.setLutPreset('warm_vintage_fade');
    await t.pump();
    expect(s.professional.lutPresetId, 'warm_vintage_fade');
    expect(
      (s.professional.nleDocument.toJson()['effects'] as List)
          .where((e) => doc.isS2FileLutEffectType('${e['type']}')),
      isEmpty,
      reason: 'setLutPreset must stay session preview only',
    );
  });
}
