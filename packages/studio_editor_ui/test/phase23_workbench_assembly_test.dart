import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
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
  testWidgets('23.05 dub/VO timing conform assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p23-dub-title')), findsOneWidget);

    await click(t, 'p23-dub-plan');
    expect(s.professional.dubConformPresetId, 'interview_vo');
    expect(
      s.professional.dubConformMissingCode,
      contains(audio.DubConformWarning.missingMeasuredDurationCode),
    );
    expect(s.professional.dubConformPlan, isNotNull);
    final interview = s.professional.dubConformPlan!;
    expect(interview.preset.id, audio.DubConformPresetId.interviewVo);
    expect(interview.canConform, isTrue);
    expect(interview.rateClamped, isFalse);
    expect(interview.requiredRate, closeTo(1.25, 1e-9));
    expect(interview.appliedRate, closeTo(1.25, 1e-9));
    expect(interview.expectedOutputDurationSec, closeTo(4.0, 1e-9));
    expect(interview.remainderSec, closeTo(0.0, 1e-9));
    expect(interview.filterGraph, 'atempo=1.25');
    expect(interview.warnings, isEmpty);
    expect(find.byKey(const Key('p23-dub-missing')), findsOneWidget);
    expect(find.byKey(const Key('p23-dub-rate')), findsOneWidget);
    expect(find.byKey(const Key('p23-dub-filter')), findsOneWidget);
    expect(find.text('atempo=1.25'), findsWidgets);

    await click(t, 'p23-dub-preset-drama_lip_sync_safe');
    expect(s.professional.dubConformPresetId, 'drama_lip_sync_safe');
    final drama = s.professional.dubConformPlan!;
    expect(drama.canConform, isTrue);
    expect(drama.rateClamped, isTrue);
    expect(drama.requiredRate, closeTo(1.25, 1e-9));
    expect(drama.appliedRate, closeTo(1.08, 1e-9));
    expect(drama.expectedOutputDurationSec, closeTo(4.62962963, 1e-8));
    expect(drama.remainderSec, closeTo(0.62962963, 1e-8));
    expect(drama.filterGraph, 'atempo=1.08');
    expect(
      [for (final warning in drama.warnings) warning.code],
      containsAll([
        audio.DubConformWarning.rateExceedsLimitsCode,
        audio.DubConformWarning.landingMissedCode,
      ]),
    );

    await click(t, 'p23-dub-preset-documentary_narration');
    expect(s.professional.dubConformPresetId, 'documentary_narration');
    expect(s.professional.dubConformPlan!.rateClamped, isTrue);

    await click(t, 'p23-dub-preset-podcast_insert');
    expect(s.professional.dubConformPresetId, 'podcast_insert');
    expect(s.professional.dubConformPlan!.rateClamped, isFalse);
    expect(s.professional.dubConformPlan!.appliedRate, closeTo(1.25, 1e-9));
  });

  testWidgets('23.05 speaker-energy multicam auto-switch assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p23-switch-title')), findsOneWidget);

    await click(t, 'p23-switch-plan');
    expect(s.professional.speakerEnergyPresetId, 'talk_show');
    expect(s.professional.speakerEnergyOutcome?.isOk, isTrue);
    expect(s.professional.speakerEnergyPlan, isNotNull);
    final talk = s.professional.speakerEnergyPlan!;
    expect(talk, isA<nle.SpeakerEnergyAutoSwitchPlan>());
    expect(
      [for (final cut in talk.cuts) '${cut.atMs}:${cut.toAngleId}'],
      ['3000:cam_b', '6000:cam_c'],
    );
    expect(
      [
        for (final shot in talk.shots)
          '${shot.startMs}-${shot.endMs}:${shot.angleId}',
      ],
      ['0-3000:cam_a', '3000-6000:cam_b', '6000-8000:cam_c'],
    );
    expect(talk.audioTrack.lockedMaster, isFalse);
    expect(talk.ffmpegCompose.filterComplex, contains('trim='));
    expect(talk.ffmpegCompose.filterComplex, contains('atrim='));
    expect(talk.ffmpegCompose.filterComplex, contains('concat='));
    expect(talk.ffmpegCompose.filterComplex, isNot(contains('overlay=')));
    expect(find.byKey(const Key('p23-switch-cuts')), findsOneWidget);
    expect(find.byKey(const Key('p23-switch-shots')), findsOneWidget);
    expect(find.byKey(const Key('p23-switch-audio')), findsOneWidget);

    await click(t, 'p23-switch-preset-interview_locked_master');
    expect(s.professional.speakerEnergyPresetId, 'interview_locked_master');
    final locked = s.professional.speakerEnergyPlan!;
    expect(
      [for (final cut in locked.cuts) '${cut.atMs}:${cut.toAngleId}'],
      ['3000:cam_b', '6000:cam_c'],
    );
    expect(locked.audioTrack.lockedMaster, isTrue);
    expect(locked.audioTrack.masterAngleId, 'cam_a');
    expect(locked.audioTrack.segments, hasLength(1));

    await click(t, 'p23-switch-preset-podcast_two_shot');
    expect(s.professional.speakerEnergyPresetId, 'podcast_two_shot');
    expect(s.professional.speakerEnergyOutcome?.isOk, isTrue);

    await click(t, 'p23-switch-preset-panel_fast');
    expect(s.professional.speakerEnergyPresetId, 'panel_fast');
    expect(s.professional.speakerEnergyPlan, isNotNull);
  });

  testWidgets('23.05 auto chapter suggestion assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p23-chapter-title')), findsOneWidget);

    await click(t, 'p23-chapter-plan');
    expect(s.professional.chapterSuggestPresetId, 'youtube_generic');
    expect(
      s.professional.chapterSuggestMissingCode,
      doc.ChapterSuggestCodes.insufficientStructureCues,
    );
    expect(s.professional.chapterSuggestPlan, isNotNull);
    final youtube = s.professional.chapterSuggestPlan!;
    expect(youtube.ok, isTrue);
    expect(youtube.presetId, doc.ChapterSuggestPresetIds.youtubeGeneric);
    expect(youtube.programDurationMs, 60000);
    expect(youtube.markers, hasLength(3));
    expect(youtube.markers.first.startMs, 0);
    expect(
      [for (final marker in youtube.markers) '${marker.startMs} ${marker.title}'],
      [
        '0 Cold Open',
        '20000 Studio Interview',
        '40000 Q&A Highlights',
      ],
    );
    expect(youtube.toFfmetadata(), contains(';FFMETADATA1'));
    expect(find.byKey(const Key('p23-chapter-missing')), findsOneWidget);
    expect(find.text(doc.ChapterSuggestCodes.insufficientStructureCues), findsWidgets);
    expect(find.byKey(const Key('p23-chapter-markers')), findsOneWidget);
    expect(find.byKey(const Key('p23-chapter-hash')), findsOneWidget);

    await click(t, 'p23-chapter-preset-highlight_derived');
    expect(s.professional.chapterSuggestPresetId, 'highlight_derived');
    final highlight = s.professional.chapterSuggestPlan!;
    expect(highlight.ok, isTrue);
    expect(highlight.canonicalHash, isNot(equals(youtube.canonicalHash)));
    expect(highlight.markers.first.startMs, 0);

    await click(t, 'p23-chapter-preset-podcast_episode');
    expect(s.professional.chapterSuggestPresetId, 'podcast_episode');
    expect(s.professional.chapterSuggestPlan, isNotNull);

    await click(t, 'p23-chapter-preset-tutorial_sections');
    expect(s.professional.chapterSuggestPresetId, 'tutorial_sections');
    expect(s.professional.chapterSuggestPlan!.ok, isTrue);
  });

  testWidgets('23.05 delivery bumper pack assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p23-bumper-title')), findsOneWidget);

    await click(t, 'p23-bumper-plan');
    expect(s.professional.deliveryBumperPresetId, 'youtube_standard');
    expect(s.professional.deliveryBumperPlan, isNotNull);
    final youtube = s.professional.deliveryBumperPlan!;
    expect(youtube.request.preset.id, 'youtube_standard');
    expect(youtube.openBumper.startMs, 0);
    expect(youtube.openBumper.endMs, 3000);
    expect(youtube.endCard.endMs, 12000);
    expect(youtube.endCard.startMs, 8000);
    expect(youtube.lowerThirds, hasLength(1));
    expect(youtube.safeZone.x, 32);
    expect(youtube.safeZone.y, 24);
    expect(youtube.safeZone.width, 256);
    expect(youtube.safeZone.height, 192);
    expect(youtube.exportPixelFormat, 'yuv420p');
    expect(youtube.previewPixelFormat, 'rgb24');
    expect(youtube.exportFilterGraph, contains('drawbox='));
    expect(youtube.exportFilterGraph, contains('drawtext='));
    expect(youtube.exportFilterGraph, contains('yuv420p'));
    expect(youtube.assDocument, contains('Studio Daily'));
    expect(find.byKey(const Key('p23-bumper-timing')), findsOneWidget);
    expect(find.byKey(const Key('p23-bumper-export')), findsOneWidget);
    expect(find.byKey(const Key('p23-bumper-ass')), findsOneWidget);

    await click(t, 'p23-bumper-preset-tiktok_short');
    expect(s.professional.deliveryBumperPresetId, 'tiktok_short');
    final tiktok = s.professional.deliveryBumperPlan!;
    expect(tiktok.openBumper.endMs, 1500);
    expect(tiktok.endCard.startMs, 10000);
    expect(tiktok.openBumper.endMs, lessThan(youtube.openBumper.endMs));

    await click(t, 'p23-bumper-preset-podcast_video');
    expect(s.professional.deliveryBumperPresetId, 'podcast_video');
    expect(s.professional.deliveryBumperPlan, isNotNull);

    await click(t, 'p23-bumper-preset-broadcast_slate');
    expect(s.professional.deliveryBumperPresetId, 'broadcast_slate');
    expect(s.professional.deliveryBumperPlan!.openBumper.endMs, 5000);
  });
}
