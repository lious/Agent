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
  testWidgets('21.05 program loudness conformity assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p21-conform-title')), findsOneWidget);

    await click(t, 'p21-conform-plan');
    expect(s.professional.conformPresetId, 'ebu_r128_broadcast');
    expect(s.professional.conformPlan, isNotNull);
    final ebu = s.professional.conformPlan!;
    expect(ebu.preset.id, audio.LoudnessConformPresetId.ebuR128Broadcast);
    expect(ebu.requiredGainDb, closeTo(-13.5, 1e-6));
    expect(ebu.estimate.estimatedIntegratedLufs, closeTo(-23.0, 1e-6));
    expect(ebu.recommendTwoPass, isTrue);
    expect(ebu.secondPassFilter, contains('loudnorm='));
    expect(ebu.secondPassFilter, contains('I=-23.0'));
    expect(ebu.secondPassFilter, contains('linear=true'));
    expect(find.byKey(const Key('p21-conform-estimate')), findsOneWidget);
    expect(find.byKey(const Key('p21-conform-filter')), findsOneWidget);
    expect(find.textContaining('-af '), findsWidgets);

    await click(t, 'p21-conform-preset-youtube_streaming');
    expect(s.professional.conformPresetId, 'youtube_streaming');
    expect(s.professional.conformPlan!.requiredGainDb, closeTo(-4.5, 1e-6));
    expect(s.professional.conformPlan!.secondPassFilter, contains('I=-14.0'));

    await click(t, 'p21-conform-preset-podcast_spotify');
    expect(s.professional.conformPresetId, 'podcast_spotify');
    expect(s.professional.conformPlan!.requiredGainDb, closeTo(-6.5, 1e-6));

    await click(t, 'p21-conform-preset-netflix_delivery');
    expect(s.professional.conformPresetId, 'netflix_delivery');
    expect(s.professional.conformPlan!.requiredGainDb, closeTo(-17.5, 1e-6));
    expect(s.professional.conformPlan!.secondPassFilter, contains('TP=-2.0'));
  });

  testWidgets('21.05 dialogue-driven B-roll insert assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p21-broll-title')), findsOneWidget);

    await click(t, 'p21-broll-plan');
    expect(s.professional.brollPresetId, 'explainer_dense');
    expect(s.professional.brollPlan, isNotNull);
    final dense = s.professional.brollPlan!;
    expect(dense, isA<nle.BrollInsertPlan>());
    expect(dense.config.id, 'explainer_dense');
    expect(dense.inserts, hasLength(2));
    expect(
      [
        for (final insert in dense.inserts)
          '${insert.clipId} ${insert.videoStartMs}-${insert.videoEndMs}',
      ],
      ['broll_red 3000-5000', 'broll_blue 5600-7500'],
    );
    expect(dense.ffmpegOverlay.filterComplex, contains('overlay='));
    expect(find.byKey(const Key('p21-broll-inserts')), findsOneWidget);
    expect(find.byKey(const Key('p21-broll-coverage')), findsOneWidget);
    expect(find.byKey(const Key('p21-broll-graph')), findsOneWidget);

    await click(t, 'p21-broll-preset-talking_head_sparse');
    expect(s.professional.brollPresetId, 'talking_head_sparse');
    expect(
      s.professional.brollPlan!.inserts.length,
      lessThan(dense.inserts.length),
    );

    await click(t, 'p21-broll-preset-documentary_natural');
    expect(s.professional.brollPresetId, 'documentary_natural');
    expect(s.professional.brollPlan, isNotNull);
  });

  testWidgets('21.05 client review comments and packet assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('p21-review-title')), findsOneWidget);
    await click(t, 'p21-review-plan');
    expect(s.professional.clientReviewStore, isNotNull);
    expect(s.professional.clientReviewPacket, isNotNull);
    expect(s.professional.clientReviewMarkdown, isNotNull);
    final packet = s.professional.clientReviewPacket!;
    expect(packet.comments, hasLength(4));
    expect(packet.stats.openCount, 3);
    expect(packet.stats.blockerOpenCount, 1);
    expect(packet.stats.resolvedCount, 1);
    expect(packet.stats.unresolvedCount, 3);
    expect(packet.conflicts, isNotEmpty);
    expect(
      s.professional.clientReviewStore!.requireComment('c-praise').status,
      doc.ReviewStatus.resolved,
    );
    expect(
      s.professional.clientReviewMarkdown,
      contains('Phase 21 Client Review'),
    );
    expect(find.byKey(const Key('p21-review-stats')), findsOneWidget);
    expect(find.byKey(const Key('p21-review-conflicts')), findsOneWidget);
    expect(find.byKey(const Key('p21-review-markdown')), findsOneWidget);
  });

  testWidgets('21.05 shot look-match grade transfer assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p21-look-title')), findsOneWidget);

    await click(t, 'p21-look-plan');
    expect(s.professional.lookMatchStrength, 1.0);
    expect(s.professional.lookMatchPlan, isNotNull);
    final full = s.professional.lookMatchPlan!;
    expect(full.totalShots, 2);
    expect(full.transferStrength, closeTo(1.0, 1e-9));
    expect(full.transfers, hasLength(2));
    expect(
      full.transfers.map((item) => item.shotId).toList(),
      ['shot_a', 'shot_b'],
    );
    expect(full.transfers.first.transferredRecipe.exposureEv, closeTo(0.8, 1e-6));
    expect(full.toMarkdown(), contains('hero'));
    expect(find.byKey(const Key('p21-look-summary')), findsOneWidget);
    expect(find.byKey(const Key('p21-look-markdown')), findsOneWidget);

    await click(t, 'p21-look-strength-50');
    expect(s.professional.lookMatchStrength, 0.5);
    final half = s.professional.lookMatchPlan!;
    expect(half.transferStrength, closeTo(0.5, 1e-9));
    expect(
      half.transfers.first.transferredRecipe.exposureEv,
      closeTo(0.4, 1e-6),
    );
    expect(half.meanAbsExposureDelta, lessThan(full.meanAbsExposureDelta));
  });
}
