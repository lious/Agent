import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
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
  testWidgets('24.05 editorial join crossfade assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p24-join-title')), findsOneWidget);
    expect(find.byKey(const Key('p23-dub-title')), findsOneWidget);

    await click(t, 'p24-join-plan');
    expect(s.professional.editJoinSmoothPresetId, 'jump_cut_soft');
    expect(s.professional.editJoinSmoothPlan, isNotNull);
    final soft = s.professional.editJoinSmoothPlan!;
    expect(soft.presetId, audio.EditJoinSmoothPresetId.jumpCutSoft);
    expect(soft.canSmooth, isTrue);
    expect(soft.isHardCutReport, isFalse);
    expect(soft.expectedOutputDurationSec, closeTo(1.990, 1e-9));
    expect(soft.totalAppliedCrossfadeSec, closeTo(0.01, 1e-9));
    expect(soft.filter.filterGraph, contains('acrossfade='));
    expect(soft.filter.filterGraph, contains('d=0.01'));
    expect(soft.filter.filterGraph, contains('c1=hsin'));
    expect(soft.filter.filterGraph, isNot(contains('afade=')));
    expect(soft.filter.filterGraph, isNot(contains('concat=')));
    expect(find.byKey(const Key('p24-join-timing')), findsOneWidget);
    expect(find.byKey(const Key('p24-join-filter')), findsOneWidget);

    await click(t, 'p24-join-preset-hard_cut_report');
    expect(s.professional.editJoinSmoothPresetId, 'hard_cut_report');
    final hard = s.professional.editJoinSmoothPlan!;
    expect(hard.isHardCutReport, isTrue);
    expect(hard.canSmooth, isFalse);
    expect(hard.expectedOutputDurationSec, closeTo(2.0, 1e-9));
    expect(hard.filter.filterGraph, contains('concat='));
    expect(hard.filter.filterGraph, isNot(contains('acrossfade=')));
    expect(hard.filter.filterGraph, isNot(contains('afade=')));
    expect(
      [for (final w in hard.warnings) w.code],
      contains(audio.EditJoinSmoothWarning.hardCutNoFadeCode),
    );

    await click(t, 'p24-join-preset-interview_gap');
    expect(s.professional.editJoinSmoothPresetId, 'interview_gap');
    expect(
      s.professional.editJoinSmoothPlan!.totalAppliedCrossfadeSec,
      closeTo(0.03, 1e-9),
    );
    await click(t, 'p24-join-preset-music_edit');
    expect(s.professional.editJoinSmoothPresetId, 'music_edit');
    expect(
      s.professional.editJoinSmoothPlan!.totalAppliedCrossfadeSec,
      closeTo(0.06, 1e-9),
    );
  });

  testWidgets('24.05 editorial xfade transition pack assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p24-xfade-title')), findsOneWidget);
    expect(find.byKey(const Key('p23-switch-title')), findsOneWidget);

    await click(t, 'p24-xfade-plan');
    expect(s.professional.editTransitionPresetId, 'youtube_dissolve');
    expect(s.professional.editTransitionPlan, isNotNull);
    final dissolve = s.professional.editTransitionPlan!;
    expect(dissolve.request.preset.id, 'youtube_dissolve');
    expect(dissolve.request.preset.transition, motion.EditTransitionXfade.fade);
    expect(dissolve.appliedDurationSeconds, closeTo(0.80, 1e-9));
    expect(dissolve.outputDurationSeconds, closeTo(3.2, 1e-9));
    expect(dissolve.exportPixelFormat, 'yuv420p');
    expect(dissolve.previewPixelFormat, 'rgb24');
    expect(dissolve.exportFilterGraph, contains('xfade='));
    expect(dissolve.exportFilterGraph, contains('transition=fade'));
    expect(dissolve.exportFilterGraph, isNot(contains('transition=dissolve')));
    expect(dissolve.audioFilterGraph, contains('acrossfade='));
    expect(dissolve.audioFilterGraph, contains('hsin'));
    expect(dissolve.exportFilterGraph, contains('yuv420p'));
    expect(find.byKey(const Key('p24-xfade-timing')), findsOneWidget);
    expect(find.byKey(const Key('p24-xfade-export')), findsOneWidget);

    await click(t, 'p24-xfade-preset-film_dip_black');
    expect(s.professional.editTransitionPresetId, 'film_dip_black');
    final dip = s.professional.editTransitionPlan!;
    expect(dip.request.preset.transition, motion.EditTransitionXfade.fadeblack);
    expect(dip.appliedDurationSeconds, closeTo(1.50, 1e-9));
    expect(dip.outputDurationSeconds, closeTo(2.5, 1e-9));
    expect(dip.exportFilterGraph, contains('transition=fadeblack'));

    await click(t, 'p24-xfade-preset-social_whip_cut');
    expect(s.professional.editTransitionPresetId, 'social_whip_cut');
    final whip = s.professional.editTransitionPlan!;
    expect(whip.request.preset.transition, motion.EditTransitionXfade.slideleft);
    expect(whip.appliedDurationSeconds, closeTo(0.20, 1e-9));
    expect(whip.outputDurationSeconds, closeTo(3.8, 1e-9));

    await click(t, 'p24-xfade-preset-podcast_soft_fade');
    expect(s.professional.editTransitionPresetId, 'podcast_soft_fade');
    expect(
      s.professional.editTransitionPlan!.appliedDurationSeconds,
      closeTo(0.40, 1e-9),
    );
  });

  testWidgets('24.05 dialogue-driven J/L-cut handle assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p24-handle-title')), findsOneWidget);

    await click(t, 'p24-handle-plan');
    expect(s.professional.splitEditHandlePresetId, 'interview_natural');
    expect(s.professional.splitEditHandleOutcome?.isOk, isTrue);
    expect(s.professional.splitEditHandleMissingCode, isNull);
    expect(s.professional.splitEditHandlePlan, isNotNull);
    final interview = s.professional.splitEditHandlePlan!;
    expect(interview.config.id, 'interview_natural');
    expect(interview.handles, hasLength(2));
    expect(interview.handles.first.atMs, 3000);
    expect(interview.handles.first.kind, nle.SplitEditHandleKind.jCut);
    expect(interview.handles.first.audioLeadMs, 333);
    expect(interview.handles.first.audioLagMs, 0);
    expect(interview.handles.first.fromDialogue, isFalse);
    expect(interview.handles.last.atMs, 6000);
    expect(interview.handles.last.kind, nle.SplitEditHandleKind.jCut);
    expect(interview.handles.last.audioLeadMs, 333);
    expect(
      interview.ffmpegCompose.filterComplex,
      anyOf(contains('atrim='), contains('concat=')),
    );
    expect(find.byKey(const Key('p24-handle-cuts')), findsOneWidget);
    expect(find.byKey(const Key('p24-handle-filter')), findsOneWidget);

    await click(t, 'p24-handle-preset-documentary_overlap');
    expect(s.professional.splitEditHandlePresetId, 'documentary_overlap');
    final docu = s.professional.splitEditHandlePlan!;
    expect(docu.handles.first.kind, nle.SplitEditHandleKind.overlap);
    expect(docu.handles.first.audioLeadMs, 533);
    expect(docu.handles.first.audioLagMs, 533);
    expect(docu.ffmpegCompose.filterComplex, contains('acrossfade='));

    await click(t, 'p24-handle-preset-podcast_tight_handles');
    expect(
      s.professional.splitEditHandlePlan!.handles.first.audioLeadMs,
      133,
    );
    await click(t, 'p24-handle-preset-trailer_punch');
    final trailer = s.professional.splitEditHandlePlan!;
    expect(trailer.handles.first.audioLeadMs, 200);
    expect(trailer.handles.first.audioLagMs, 67);

    await click(t, 'p24-handle-plan-require-words');
    expect(s.professional.splitEditHandleOutcome?.isOk, isFalse);
    expect(
      s.professional.splitEditHandleMissingCode,
      nle.SplitEditHandleCodes.missingWordTimestamps,
    );
    expect(find.byKey(const Key('p24-handle-missing')), findsOneWidget);
    expect(
      find.text(nle.SplitEditHandleCodes.missingWordTimestamps),
      findsWidgets,
    );
  });

  testWidgets('24.05 broadcast legalize assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p24-legalize-title')), findsOneWidget);
    expect(find.byKey(const Key('p23-chapter-title')), findsOneWidget);

    await click(t, 'p24-legalize-plan');
    expect(s.professional.broadcastLegalizePresetId, 'broadcast_legal');
    expect(s.professional.broadcastLegalizePlan, isNotNull);
    final legal = s.professional.broadcastLegalizePlan!;
    expect(legal.ok, isTrue);
    expect(legal.presetId, 'broadcast_legal');
    expect(legal.legalMinCode, 16);
    expect(legal.legalMaxCode, 235);
    expect(legal.midGrayCode, 128);
    expect(legal.midGrayPreserved, isTrue);
    expect(legal.appliedHardLimit, isTrue);
    expect(legal.filterGraph, contains('limiter=min=16:max=235'));
    expect(legal.filterGraph, contains('in_range=limited:out_range=limited'));
    expect(legal.filterGraph, isNot(contains('colorlevels')));
    expect(legal.canonicalHash, startsWith('sha256:'));
    expect(
      [for (final d in legal.diagnostics) d.code],
      contains(color.broadcastLegalizeNoScopeAudit),
    );
    expect(find.byKey(const Key('p24-legalize-range')), findsOneWidget);
    expect(find.byKey(const Key('p24-legalize-filter')), findsOneWidget);
    expect(find.byKey(const Key('p24-legalize-hash')), findsOneWidget);

    await click(t, 'p24-legalize-preset-rec709_safe');
    expect(s.professional.broadcastLegalizePresetId, 'rec709_safe');
    final safe = s.professional.broadcastLegalizePlan!;
    expect(safe.legalMinCode, 20);
    expect(safe.legalMaxCode, 230);
    expect(safe.midGrayCode, 128);
    expect(safe.midGrayPreserved, isTrue);
    expect(safe.filterGraph, contains('limiter=min=20:max=230'));
    expect(safe.canonicalHash, isNot(equals(legal.canonicalHash)));

    await click(t, 'p24-legalize-preset-youtube_limited');
    expect(s.professional.broadcastLegalizePresetId, 'youtube_limited');
    final youtube = s.professional.broadcastLegalizePlan!;
    expect(youtube.legalMinCode, 16);
    expect(youtube.legalMaxCode, 235);
    expect(youtube.midGrayPreserved, isTrue);

    await click(t, 'p24-legalize-preset-web_full_range_audit');
    expect(s.professional.broadcastLegalizePresetId, 'web_full_range_audit');
    final web = s.professional.broadcastLegalizePlan!;
    expect(web.targetRange, color.SampleRangeKind.full);
    expect(web.appliedHardLimit, isFalse);
    expect(web.midGrayCode, 128);
    expect(web.midGrayPreserved, isTrue);
    expect(web.filterGraph, isNot(contains('limiter=')));
    expect(web.legalMinCode, 0);
    expect(web.legalMaxCode, 255);
  });
}
