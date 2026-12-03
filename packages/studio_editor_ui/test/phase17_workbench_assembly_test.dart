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
  testWidgets('17.05 stem mastering and M&E bus assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p17-stem-title')), findsOneWidget);

    await click(t, 'p17-stem-plan');
    expect(s.professional.stemTemplateId, 'youtube_creator_mix');
    expect(s.professional.stemPlan, isNotNull);
    final youtube = s.professional.stemPlan!;
    expect(youtube.template.id, 'youtube_creator_mix');
    expect(youtube.template.nameZh, 'YouTube 创作者混音');
    expect(youtube.fullMaster.filterGraph, contains('[0:a]'));
    expect(youtube.fullMaster.filterGraph, contains('volume=1.5dB'));
    expect(youtube.fullMaster.filterGraph, contains('amix=inputs=3'));
    expect(youtube.musicAndEffects.isEmpty, isFalse);
    expect(youtube.musicAndEffects.filterGraph, isNot(contains('[0:a]')));
    expect(find.byKey(const Key('p17-stem-audit')), findsOneWidget);
    expect(find.byKey(const Key('p17-stem-me')), findsOneWidget);

    await click(t, 'p17-stem-gain-plus');
    expect(s.professional.stemDialogueGainDb, 1.5);
    expect(s.professional.stemPlan!.fullMaster.filterGraph, contains('volume=3.0dB'));

    await click(t, 'p17-stem-mute-on');
    expect(s.professional.stemDialogueMuted, isTrue);
    final muted = s.professional.stemPlan!;
    expect(muted.tracks.first.muted, isTrue);
    expect(muted.fullMaster.filterGraph, isNot(contains('[0:a]')));
    expect(muted.fullMaster.filterGraph, contains('amix=inputs=2'));

    await click(t, 'p17-stem-template-podcast_dialogue_first');
    expect(s.professional.stemTemplateId, 'podcast_dialogue_first');
    expect(s.professional.stemPlan!.template.nameZh, '播客人声优先');

    await click(t, 'p17-stem-template-cinematic_trailer_wide');
    expect(s.professional.stemTemplateId, 'cinematic_trailer_wide');
    expect(s.professional.stemPlan!.template.nameZh, '电影预告宽声场');
  });

  testWidgets('17.05 batch exposure and white-balance sync assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p17-batch-title')), findsOneWidget);

    await click(t, 'p17-batch-plan');
    expect(s.professional.batchHeroId, 'hero_neutral');
    expect(s.professional.batchReport, isNotNull);
    expect(s.professional.batchApplied, isFalse);
    final report = s.professional.batchReport!;
    expect(report.heroShotId, 'hero_neutral');
    expect(report.totalShots, 2);
    expect(report.corrections, hasLength(2));
    expect(
      report.corrections.map((item) => item.shotId).toList(),
      ['shot_plus1ev', 'shot_warm'],
    );
    final evShot = report.corrections.firstWhere(
      (item) => item.shotId == 'shot_plus1ev',
    );
    expect(evShot.exposureDeltaEv, closeTo(-1.0, 1e-6));
    final warmShot = report.corrections.firstWhere(
      (item) => item.shotId == 'shot_warm',
    );
    expect(warmShot.temperatureDeltaKelvin, isNot(closeTo(0, 1e-6)));
    expect(report.meanColorDeltaAfter, lessThan(report.meanColorDeltaBefore));
    expect(find.byKey(const Key('p17-batch-summary')), findsOneWidget);
    expect(find.byKey(const Key('p17-batch-corrections')), findsOneWidget);

    await click(t, 'p17-batch-apply');
    expect(s.professional.batchApplied, isTrue);
    expect(s.professional.batchNote, contains('已预览套用'));

    await click(t, 'p17-batch-hero-hero_warm');
    expect(s.professional.batchHeroId, 'hero_warm');
    expect(s.professional.batchApplied, isFalse);
    expect(s.professional.batchReport!.heroShotId, 'hero_warm');
    expect(
      s.professional.batchReport!.corrections.map((item) => item.shotId),
      contains('hero_neutral'),
    );
  });

  testWidgets('17.05 data-driven dynamic graphics assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p17-graphic-title')), findsOneWidget);

    await click(t, 'p17-graphic-eval');
    expect(s.professional.graphicPresetId, 'chapter_progress_bar');
    expect(s.professional.graphicAspectId, '16:9');
    expect(s.professional.graphicTimeMs, 8000);
    expect(s.professional.graphicFrame, isNotNull);
    final chapter = s.professional.graphicFrame!;
    expect(chapter.specId, 'chapter_progress_bar');
    expect(chapter.kind, motion.DataGraphicWidgetKind.chapterProgressBar);
    expect(chapter.isActive, isTrue);
    expect(chapter.opacity, closeTo(1.0, 1e-9));
    expect(chapter.normalizedProgress, closeTo(0.4, 1e-9));
    expect(chapter.activeChapterTitle, isNotNull);
    expect(chapter.canvasWidthPx, 1920);
    expect(chapter.canvasHeightPx, 1080);
    expect(find.byKey(const Key('p17-graphic-summary')), findsOneWidget);
    expect(find.byKey(const Key('p17-graphic-text')), findsOneWidget);

    await click(t, 'p17-graphic-preset-countdown_timer');
    expect(s.professional.graphicPresetId, 'countdown_timer');
    expect(s.professional.graphicFrame!.formattedCountdown, '00:07');

    await click(t, 'p17-graphic-time-0');
    expect(s.professional.graphicTimeMs, 0);
    expect(s.professional.graphicFrame!.formattedCountdown, '00:15');

    await click(t, 'p17-graphic-aspect-9-16');
    expect(s.professional.graphicAspectId, '9:16');
    expect(s.professional.graphicFrame!.canvasWidthPx, 1080);
    expect(s.professional.graphicFrame!.canvasHeightPx, 1920);

    await click(t, 'p17-graphic-aspect-1-1');
    expect(s.professional.graphicAspectId, '1:1');
    expect(s.professional.graphicFrame!.canvasWidthPx, 1080);
    expect(s.professional.graphicFrame!.canvasHeightPx, 1080);

    await click(t, 'p17-graphic-preset-lower_third_stat_card');
    expect(s.professional.graphicFrame!.kind, motion.DataGraphicWidgetKind.lowerThirdStatCard);
    await click(t, 'p17-graphic-preset-live_metric_counter');
    expect(s.professional.graphicFrame!.kind, motion.DataGraphicWidgetKind.liveMetricCounter);
    expect(s.professional.graphicFrame!.formattedMetric, isNotNull);
  });

  testWidgets('17.05 media relink and asset tag catalog assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('p17-relink-title')), findsOneWidget);
    await click(t, 'p17-relink-plan');
    expect(s.professional.relinkPlan, isNotNull);
    final plan = s.professional.relinkPlan!;
    expect(plan.summary.dependencyCount, 3);
    expect(plan.summary.matchedCount, 1);
    expect(plan.summary.ambiguousCount, 1);
    expect(plan.summary.missingCount, 1);
    expect(plan.entryFor('clip-a')!.status, doc.RelinkMatchStatus.matched);
    expect(plan.entryFor('clip-b')!.status, doc.RelinkMatchStatus.ambiguous);
    expect(plan.entryFor('clip-c')!.status, doc.RelinkMatchStatus.missing);
    expect(s.professional.relinkHits, hasLength(3));
    expect(s.professional.relinkManifest, isNotNull);
    expect(s.professional.relinkManifest!.summary.totalCount, 3);
    expect(s.professional.relinkManifest!.summary.resolvedCount, 1);
    expect(s.professional.relinkManifest!.summary.ambiguousCount, 1);
    expect(s.professional.relinkManifest!.summary.missingCount, 1);
    expect(s.professional.relinkManifest!.summary.taggedCount, 2);
    expect(find.byKey(const Key('p17-relink-summary')), findsOneWidget);
    expect(find.byKey(const Key('p17-relink-bundle')), findsOneWidget);

    await click(t, 'p17-relink-filter-interview');
    expect(s.professional.relinkFilter, 'interview');
    expect(s.professional.relinkHits, hasLength(1));
    expect(s.professional.relinkHits.single.assetId, 'clip-a');
    expect(s.professional.relinkHits.single.tags, contains('interview'));
  });
}
