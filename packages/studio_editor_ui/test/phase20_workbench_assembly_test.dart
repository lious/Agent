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
  testWidgets('20.05 dialogue cleanup mastering chain assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p20-cleanup-plan');
    expect(s.professional.cleanupPresetId, 'podcast_close_mic');
    expect(s.professional.cleanupPlan, isNotNull);
    final podcast = s.professional.cleanupPlan!;
    expect(podcast.presetId, audio.DialogueCleanupPresetId.podcastCloseMic);
    expect(podcast.estimate.estimatedSnrImprovementDb, greaterThan(0));
    expect(podcast.estimate.estimatedRumbleReductionDb, greaterThan(0));
    expect(podcast.estimate.estimatedSibilanceReductionDb, greaterThan(0));
    expect(podcast.filterGraph, contains('highpass'));
    expect(podcast.filterGraph, contains('deesser'));
    expect(find.byKey(const Key('p20-cleanup-estimate')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-graph')), findsOneWidget);
    expect(find.textContaining('-af '), findsWidgets);

    await click(t, 'p20-cleanup-preset-interview_room_reverb');
    expect(s.professional.cleanupPresetId, 'interview_room_reverb');
    expect(
      s.professional.cleanupPlan!.filterGraph,
      contains('afftdn'),
    );

    await click(t, 'p20-cleanup-preset-outdoor_wind_rumble');
    expect(s.professional.cleanupPresetId, 'outdoor_wind_rumble');
    expect(
      s.professional.cleanupPlan!.estimate.estimatedRumbleReductionDb,
      greaterThan(podcast.estimate.estimatedRumbleReductionDb),
    );
    expect(s.professional.cleanupPlan!.filterGraph, contains('highpass'));

    await click(t, 'p20-cleanup-preset-broadcast_voiceover');
    expect(s.professional.cleanupPresetId, 'broadcast_voiceover');
    expect(s.professional.cleanupPlan!.filterGraph, contains('deesser'));
    expect(
      s.professional.cleanupPlan!.estimate.estimatedOutputTruePeakDbTp,
      lessThanOrEqualTo(-0.85),
    );
  });

  testWidgets('20.05 scene cut detector and shot split assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p20-cut-title')), findsOneWidget);

    await click(t, 'p20-cut-plan');
    expect(s.professional.detectorPresetId, 'standard_editorial');
    expect(s.professional.detectorPlan, isNotNull);
    final standard = s.professional.detectorPlan!;
    expect(standard, isA<nle.SceneCutDetectorPlan>());
    expect(standard.config.id, 'standard_editorial');
    expect(standard.cuts, hasLength(3));
    expect(
      [for (final cut in standard.cuts) cut.timestampMs],
      [2000, 4500, 7000],
    );
    expect(
      [for (final cut in standard.cuts) cut.kind],
      everyElement(nle.SceneCutKind.hardCut),
    );
    expect(standard.shots, hasLength(4));
    expect(
      [for (final shot in standard.shots) shot.durationMs],
      [2000, 2500, 2500, 2000],
    );
    expect(standard.ffmpegSliceCommands, hasLength(4));
    expect(find.byKey(const Key('p20-cut-cuts')), findsOneWidget);
    expect(find.byKey(const Key('p20-cut-shots')), findsOneWidget);
    expect(find.byKey(const Key('p20-cut-slices')), findsOneWidget);

    await click(t, 'p20-cut-preset-fast_cut_music_video');
    expect(s.professional.detectorPresetId, 'fast_cut_music_video');
    expect(s.professional.detectorPlan!.cuts.length, greaterThanOrEqualTo(3));

    await click(t, 'p20-cut-preset-conservative_long_take');
    expect(s.professional.detectorPresetId, 'conservative_long_take');
    expect(
      s.professional.detectorPlan!.cuts.length,
      lessThan(standard.cuts.length),
    );
  });

  testWidgets('20.05 timeline health and auto-fix preview assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('p20-health-title')), findsOneWidget);
    await click(t, 'p20-health-plan');
    expect(s.professional.healthReport, isNotNull);
    expect(s.professional.healthPreview, isNotNull);
    final report = s.professional.healthReport!;
    expect(report.healthScore, inInclusiveRange(0, 99));
    expect(report.grade, isNot(doc.TimelineHealthGrade.healthy));
    expect(report.stats.issueCount, greaterThan(0));
    expect(report.stats.warningCount, greaterThan(0));
    expect(report.stats.infoCount, greaterThan(0));
    final kinds = {for (final action in report.fixActions) action.kind};
    expect(
      kinds,
      containsAll({
        doc.TimelineFixActionKind.snapCloseMicroGap,
        doc.TimelineFixActionKind.clampKeyframeToClip,
        doc.TimelineFixActionKind.pruneOrphanKeyframe,
        doc.TimelineFixActionKind.trimCaptionToProgramEnd,
        doc.TimelineFixActionKind.removeEmptyCaption,
        doc.TimelineFixActionKind.removeEmptyTrack,
      }),
    );
    final preview = s.professional.healthPreview!;
    expect(preview.appliedActions, isNotEmpty);
    expect(
      preview.after.canonicalHash,
      isNot(preview.before.canonicalHash),
    );
    expect(preview.revert().canonicalHash, preview.before.canonicalHash);
    expect(find.byKey(const Key('p20-health-score')), findsOneWidget);
    expect(find.byKey(const Key('p20-health-issues')), findsOneWidget);
    expect(find.byKey(const Key('p20-health-fixes')), findsOneWidget);
  });

  testWidgets('20.05 deliverable matrix planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p20-matrix-title')), findsOneWidget);

    await click(t, 'p20-matrix-plan');
    expect(s.professional.matrixPresetId, 'global_social_pack');
    expect(s.professional.matrixPlan, isNotNull);
    final social = s.professional.matrixPlan!;
    expect(social.totalVariants, 12);
    expect(social.totalEstimatedSizeMb, greaterThan(0));
    expect(social.totalEstimatedRenderSeconds, greaterThan(0));
    expect(social.toMarkdown(), contains('# Deliverable Matrix Plan'));
    expect(social.toMarkdown(), contains('global_social_pack'));
    expect(find.byKey(const Key('p20-matrix-summary')), findsOneWidget);
    expect(find.byKey(const Key('p20-matrix-markdown')), findsOneWidget);

    await click(t, 'p20-matrix-preset-client_review_plus_clean');
    expect(s.professional.matrixPresetId, 'client_review_plus_clean');
    expect(s.professional.matrixPlan!.totalVariants, 2);

    await click(t, 'p20-matrix-preset-broadcast_multilang_pack');
    expect(s.professional.matrixPresetId, 'broadcast_multilang_pack');
    expect(s.professional.matrixPlan!.totalVariants, 5);
  });
}
