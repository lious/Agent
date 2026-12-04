import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1100),
}) async {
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
}

Future<void> click(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

void main() {
  testWidgets('22.05 room-tone ambience heal assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p22-room-title')), findsOneWidget);

    await click(t, 'p22-room-plan');
    expect(s.professional.roomTonePresetId, 'dialogue_edit');
    expect(s.professional.roomTonePlan, isNotNull);
    final edit = s.professional.roomTonePlan!;
    expect(edit.preset.id, audio.RoomTonePresetId.dialogueEdit);
    expect(edit.canFill, isTrue);
    expect(edit.fills, hasLength(1));
    expect(edit.fills.single.filled, isTrue);
    expect(edit.fills.single.sample?.id, 'bed');
    expect(edit.fills.single.looped, isTrue);
    expect(edit.fills.single.loopCount, 1);
    expect(edit.fills.single.cycleSamples, 23040);
    expect(edit.fills.single.edgeCrossfadeSec, closeTo(0.02, 1e-9));
    expect(edit.fills.single.loopCrossfadeSec, closeTo(0.02, 1e-9));
    expect(edit.filterGraph, contains('atrim='));
    expect(edit.filterGraph, contains('acrossfade='));
    expect(edit.filterGraph, contains('aloop='));
    expect(edit.filterGraph, contains('concat='));
    expect(edit.filterGraph, isNot(contains('adelay=')));
    expect(edit.filterGraph, isNot(contains('amix=')));
    expect(find.byKey(const Key('p22-room-fill')), findsOneWidget);
    expect(find.byKey(const Key('p22-room-graph')), findsOneWidget);

    await click(t, 'p22-room-preset-interview_room');
    expect(s.professional.roomTonePresetId, 'interview_room');
    final interview = s.professional.roomTonePlan!;
    expect(interview.canFill, isTrue);
    expect(interview.fills.single.sample?.id, 'bed');
    expect(interview.fills.single.edgeCrossfadeSec, closeTo(0.08, 1e-9));
    expect(interview.fills.single.loopCrossfadeSec, closeTo(0.06, 1e-9));

    await click(t, 'p22-room-preset-podcast_booth');
    expect(s.professional.roomTonePresetId, 'podcast_booth');
    expect(s.professional.roomTonePlan!.canFill, isTrue);

    await click(t, 'p22-room-preset-outdoor_ambience');
    expect(s.professional.roomTonePresetId, 'outdoor_ambience');
    final outdoor = s.professional.roomTonePlan!;
    expect(outdoor.canFill, isTrue);
    expect(outdoor.fills.single.sample?.id, 'bed');
    expect(outdoor.fills.single.edgeCrossfadeSec, closeTo(0.12, 1e-9));
    expect(
      outdoor.warnings.map((item) => item.code),
      contains(audio.RoomToneWarning.windLikeEnergyRejectedCode),
    );
  });

  testWidgets('22.05 filler-word disfluency cut assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p22-filler-title')), findsOneWidget);

    await click(t, 'p22-filler-plan');
    expect(s.professional.fillerCutPresetId, 'interview_safe');
    expect(
      s.professional.fillerCutMissingCode,
      nle.FillerCutCodes.missingWordTimestamps,
    );
    expect(s.professional.fillerCutOutcome?.isOk, isTrue);
    expect(s.professional.fillerCutPlan, isNotNull);
    final safe = s.professional.fillerCutPlan!;
    expect(safe, isA<nle.FillerCutPlan>());
    expect(
      [for (final cut in safe.cuts) cut.matchedLexeme],
      containsAll(['um', 'you know', '嗯']),
    );
    expect(
      [for (final cut in safe.cuts) cut.matchedLexeme],
      isNot(contains('like')),
    );
    expect(
      [
        for (final hit in safe.suppressed) '${hit.matchedLexeme}:${hit.reason}',
      ],
      containsAll([
        'um:sentence_start_protect',
        'like:lexical_like',
        'uh:locked',
      ]),
    );
    expect(find.byKey(const Key('p22-filler-missing')), findsOneWidget);
    expect(find.text(nle.FillerCutCodes.missingWordTimestamps), findsWidgets);
    expect(find.byKey(const Key('p22-filler-cuts')), findsOneWidget);
    expect(find.byKey(const Key('p22-filler-suppressed')), findsOneWidget);

    await click(t, 'p22-filler-preset-podcast_tight');
    expect(s.professional.fillerCutPresetId, 'podcast_tight');
    final tight = s.professional.fillerCutPlan!;
    expect(tight.cuts.length, greaterThan(safe.cuts.length));
    expect(
      [for (final hit in tight.suppressed) hit.reason],
      isNot(contains('sentence_start_protect')),
    );

    await click(t, 'p22-filler-preset-presentation_clear');
    expect(s.professional.fillerCutPresetId, 'presentation_clear');
    expect(s.professional.fillerCutPlan, isNotNull);
    expect(s.professional.fillerCutOutcome?.isOk, isTrue);
  });

  testWidgets('22.05 karaoke open-caption burn-in assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p22-caption-title')), findsOneWidget);

    await click(t, 'p22-caption-plan');
    expect(s.professional.captionBurninPresetId, 'tiktok_center');
    expect(s.professional.captionBurninPlan, isNotNull);
    final tiktok = s.professional.captionBurninPlan!;
    expect(tiktok.presetId, 'tiktok_center');
    expect(tiktok.frame.width, 360);
    expect(tiktok.frame.height, 640);
    expect(tiktok.safeRectPx.x, 14);
    expect(tiktok.safeRectPx.y, 89);
    expect(tiktok.safeRectPx.width, 282);
    expect(tiktok.safeRectPx.height, 372);
    expect(tiktok.typography.highlightColor.toHex(), '#ffd400');
    expect(tiktok.words, hasLength(3));
    expect(
      [
        for (final word in tiktok.words)
          '${word.text} ${word.box.x},${word.box.y},${word.box.width},${word.box.height}',
      ],
      [
        'HELLO 29,263,81,25',
        'WORLD 113,263,92,25',
        'CREW 208,263,74,25',
      ],
    );
    expect(
      tiktok.canonicalHash,
      'sha256:fb02b5ba0b37667fe47ca00be242463d1605ab6a4abc8aa60eb9b5737a77ef1c',
    );
    expect(tiktok.ffmpegFilter, contains('ass='));
    expect(tiktok.ass, contains('HELLO'));
    expect(find.byKey(const Key('p22-caption-layout')), findsOneWidget);
    expect(find.byKey(const Key('p22-caption-hash')), findsOneWidget);
    expect(find.byKey(const Key('p22-caption-ass')), findsOneWidget);

    await click(t, 'p22-caption-preset-reels_bottom');
    expect(s.professional.captionBurninPresetId, 'reels_bottom');
    final reels = s.professional.captionBurninPlan!;
    expect(reels.canonicalHash, isNot(equals(tiktok.canonicalHash)));
    expect(reels.safeRectPx.y, isNot(equals(tiktok.safeRectPx.y)));

    await click(t, 'p22-caption-preset-youtube_open_caption');
    expect(s.professional.captionBurninPresetId, 'youtube_open_caption');
    expect(s.professional.captionBurninPlan, isNotNull);

    await click(t, 'p22-caption-preset-podcast_audiogram_lower');
    expect(s.professional.captionBurninPresetId, 'podcast_audiogram_lower');
    expect(s.professional.captionBurninPlan, isNotNull);
  });

  testWidgets('22.05 chroma-key / despill assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p22-chroma-title')), findsOneWidget);

    await click(t, 'p22-chroma-plan');
    expect(s.professional.chromaKeyPresetId, 'studio_green');
    expect(s.professional.chromaKeyPlan, isNotNull);
    final green = s.professional.chromaKeyPlan!;
    expect(green.request.preset.id, 'studio_green');
    expect(green.edgeShrinkPixels, 2);
    expect(green.exportPixelFormat, 'yuv420p');
    expect(green.previewPixelFormat, 'rgb24');
    expect(green.exportFilterGraph, contains('chromakey='));
    expect(green.exportFilterGraph, contains('yuv420p'));
    expect(green.exportFilterGraph, contains('despill='));
    expect(green.exportFilterGraph, contains('colorchannelmixer='));
    expect(green.exportFilterGraph, isNot(contains('hue=')));
    expect(green.previewFilterGraph, contains('colorkey='));
    expect(green.previewFilterGraph, contains('rgb24'));
    expect(find.byKey(const Key('p22-chroma-export')), findsOneWidget);
    expect(find.byKey(const Key('p22-chroma-preview')), findsOneWidget);

    await click(t, 'p22-chroma-preset-studio_blue');
    expect(s.professional.chromaKeyPresetId, 'studio_blue');
    expect(s.professional.chromaKeyPlan!.exportFilterGraph, contains('chromakey='));

    await click(t, 'p22-chroma-preset-uneven_green');
    expect(s.professional.chromaKeyPresetId, 'uneven_green');
    expect(
      s.professional.chromaKeyPlan!.edgeShrinkPixels,
      greaterThan(green.edgeShrinkPixels),
    );

    await click(t, 'p22-chroma-preset-hair_edge_safe');
    expect(s.professional.chromaKeyPresetId, 'hair_edge_safe');
    expect(
      s.professional.chromaKeyPlan!.edgeShrinkPixels,
      lessThan(green.edgeShrinkPixels),
    );
  });
}
