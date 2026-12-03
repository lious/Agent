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
  testWidgets('18.05 silence jump-cut planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p18-jump-title')), findsOneWidget);

    await click(t, 'p18-jump-plan');
    expect(s.professional.jumpCutPresetId, 'podcast_tight');
    expect(s.professional.jumpCutPlan, isNotNull);
    final podcast = s.professional.jumpCutPlan!;
    expect(podcast.config.preset?.id, 'podcast_tight');
    expect(podcast.sourceDurationMs, 8000);
    expect(podcast.retainedSegments, hasLength(3));
    expect(podcast.outputDurationMs, closeTo(4120.0, 1e-6));
    expect(podcast.savedDurationMs, closeTo(3880.0, 1e-6));
    expect(podcast.filterGraph, contains('trim='));
    expect(podcast.filterGraph, contains('atrim='));
    expect(podcast.filterGraph, contains('concat=n=3:v=1:a=1'));
    expect(find.byKey(const Key('p18-jump-summary')), findsOneWidget);
    expect(find.byKey(const Key('p18-jump-graph')), findsOneWidget);

    await click(t, 'p18-jump-preset-youtube_talking_head');
    expect(s.professional.jumpCutPresetId, 'youtube_talking_head');
    expect(
      s.professional.jumpCutPlan!.outputDurationMs,
      greaterThan(podcast.outputDurationMs),
    );

    await click(t, 'p18-jump-preset-interview_natural');
    expect(s.professional.jumpCutPresetId, 'interview_natural');
    expect(
      s.professional.jumpCutPlan!.outputDurationMs,
      greaterThan(s.professional.jumpCutPlan!.sourceDurationMs * 0.5),
    );
    expect(s.professional.jumpCutPlan!.filterGraph, contains('trim='));
  });

  testWidgets('18.05 master QC report assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p18-qc-title')), findsOneWidget);

    await click(t, 'p18-qc-analyze');
    expect(s.professional.qcProfileId, 'youtube_4k_web');
    expect(s.professional.qcReport, isNotNull);
    final youtube = s.professional.qcReport!;
    expect(youtube.profile.profileId, 'youtube_4k_web');
    expect(youtube.verdict, MasterQcVerdict.fail);
    expect(
      youtube.categorySummaries.map((item) => item.category).toList(),
      [
        MasterQcIssueCategory.blackFrame,
        MasterQcIssueCategory.freezeFrame,
        MasterQcIssueCategory.avSyncDrift,
        MasterQcIssueCategory.audioClippingLoudness,
        MasterQcIssueCategory.subtitleBounds,
      ],
    );
    expect(
      youtube.issues.any(
        (issue) => issue.category == MasterQcIssueCategory.avSyncDrift &&
            issue.severity == MasterQcSeverity.warning,
      ),
      isTrue,
    );
    expect(s.professional.qcMarkdown, contains('# Master QC Report'));
    expect(s.professional.qcMarkdown, contains('FAIL'));
    expect(find.byKey(const Key('p18-qc-verdict')), findsOneWidget);
    expect(find.byKey(const Key('p18-qc-markdown')), findsOneWidget);

    await click(t, 'p18-qc-profile-broadcast_ebu_r128');
    expect(s.professional.qcProfileId, 'broadcast_ebu_r128');
    final broadcast = s.professional.qcReport!;
    expect(broadcast.verdict, MasterQcVerdict.fail);
    expect(
      broadcast.issues.any(
        (issue) => issue.category == MasterQcIssueCategory.avSyncDrift &&
            issue.severity == MasterQcSeverity.blocker,
      ),
      isTrue,
    );

    await click(t, 'p18-qc-profile-short_vertical_social');
    expect(s.professional.qcProfileId, 'short_vertical_social');
    expect(s.professional.qcReport!.verdict, MasterQcVerdict.fail);
  });

  testWidgets('18.05 stabilization crop-budget planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p18-stab-title')), findsOneWidget);

    await click(t, 'p18-stab-plan');
    expect(s.professional.stabProfileId, 'handheld_natural');
    expect(s.professional.stabPlan, isNotNull);
    final handheld = s.professional.stabPlan!;
    expect(handheld.profile.id, 'handheld_natural');
    expect(handheld.profile.maxCropScale, 1.10);
    expect(handheld.jitterRmsReductionPercent, greaterThan(50));
    expect(handheld.requiredMinZoom, greaterThanOrEqualTo(1.0));
    expect(handheld.appliedGlobalZoom, lessThanOrEqualTo(1.10));
    expect(handheld.tradeoffCurve, isNotEmpty);
    expect(find.byKey(const Key('p18-stab-summary')), findsOneWidget);
    expect(find.byKey(const Key('p18-stab-tradeoff')), findsOneWidget);

    await click(t, 'p18-stab-profile-action_fast');
    expect(s.professional.stabProfileId, 'action_fast');
    final action = s.professional.stabPlan!;
    expect(action.profile.maxCropScale, 1.05);
    expect(action.appliedGlobalZoom, lessThanOrEqualTo(1.05));
    expect(action.budgetAlertFrames.length, greaterThan(0));

    await click(t, 'p18-stab-profile-gimbal_smooth');
    expect(s.professional.stabPlan!.profile.id, 'gimbal_smooth');
    await click(t, 'p18-stab-profile-locked_tripod');
    expect(s.professional.stabPlan!.profile.id, 'locked_tripod');
    expect(s.professional.stabPlan!.profile.maxCropScale, 1.25);
  });

  testWidgets('18.05 creator publish metadata assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p18-publish-title')), findsOneWidget);

    await click(t, 'p18-publish-build');
    expect(s.professional.publishPlatformId, 'youtube_long');
    expect(s.professional.publishChapters, isNotNull);
    expect(s.professional.publishChapters!.isValid, isTrue);
    expect(s.professional.publishChapters!.chapterBlock, startsWith('00:00 '));
    expect(s.professional.publishChapters!.chapters, hasLength(4));
    expect(s.professional.publishPlatform, isNotNull);
    expect(s.professional.publishPlatform!.isValid, isTrue);
    expect(s.professional.publishPlatform!.platformId, 'youtube_long');
    expect(s.professional.publishMusic, isNotNull);
    expect(s.professional.publishMusic!.tracks, hasLength(2));
    expect(s.professional.publishMusic!.creditBlock, contains('CC-BY'));
    expect(s.professional.publishMusic!.creditBlock, contains('Royalty-Free'));
    expect(s.professional.publishBundle, isNotNull);
    expect(s.professional.publishBundle!.canonicalHash, startsWith('sha256:'));
    expect(find.byKey(const Key('p18-publish-chapters')), findsOneWidget);
    expect(find.byKey(const Key('p18-publish-credits')), findsOneWidget);

    await click(t, 'p18-publish-platform-bilibili_video');
    expect(s.professional.publishPlatformId, 'bilibili_video');
    expect(s.professional.publishPlatform!.isValid, isTrue);
    expect(s.professional.publishPlatform!.spec.maxTitleChars, 80);

    await click(t, 'p18-publish-platform-tiktok_short');
    expect(s.professional.publishPlatformId, 'tiktok_short');
    await click(t, 'p18-publish-platform-instagram_reels');
    expect(s.professional.publishPlatformId, 'instagram_reels');
    expect(s.professional.publishChapters!.isValid, isTrue);
  });
}
