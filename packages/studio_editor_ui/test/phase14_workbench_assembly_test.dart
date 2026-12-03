import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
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
  testWidgets('14.05 speed ramp and optical-flow planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p14-retime-title')), findsOneWidget);
    expect(find.byKey(const Key('p14-review-title')), findsOneWidget);

    await click(t, 'p14-retime-compile');
    expect(s.professional.retimePresetId, 'slow-optical');
    expect(s.professional.retimePlan, isNotNull);
    final slow = s.professional.retimePlan!;
    expect(slow.spec.interpMode, nle.RetimeFrameInterpMode.opticalFlow);
    expect(slow.outputDurationSec, closeTo(4.0, 1e-9));
    expect(slow.videoFilterGraph, contains('minterpolate'));
    expect(slow.videoFilterGraph, contains('mi_mode=mci'));
    expect(slow.audioFilterGraph, contains('atempo=0.5'));
    expect(find.byKey(const Key('p14-retime-duration')), findsOneWidget);
    expect(find.byKey(const Key('p14-retime-vf')), findsOneWidget);
    expect(s.professional.retimeNote, contains('preset=slow-optical'));
    expect(s.professional.retimeNote, contains('interp=opticalFlow'));

    await click(t, 'p14-retime-preset-fast-nearest');
    expect(s.professional.retimePresetId, 'fast-nearest');
    final fast = s.professional.retimePlan!;
    expect(fast.spec.interpMode, nle.RetimeFrameInterpMode.nearest);
    expect(fast.outputDurationSec, closeTo(1.0, 1e-9));
    expect(fast.videoFilterGraph, contains('fps=30'));
    expect(fast.audioFilterGraph, contains('atempo=2.0'));

    await click(t, 'p14-retime-preset-freeze');
    expect(s.professional.retimePlan!.outputDurationSec, closeTo(2.5, 1e-9));
    expect(s.professional.retimePlan!.spec.freezeSegments, isNotEmpty);
    expect(
      s.professional.retimePlan!.videoFilterGraph,
      anyOf(contains('tpad'), contains('filter_complex'), contains('split')),
    );

    await click(t, 'p14-retime-preset-reverse');
    expect(s.professional.retimePlan!.spec.reverseSegments, isNotEmpty);
    expect(
      s.professional.retimePlan!.videoFilterGraph.toLowerCase(),
      contains('reverse'),
    );
    expect(
      s.professional.retimePlan!.audioFilterGraph.toLowerCase(),
      contains('areverse'),
    );
  });

  testWidgets('14.05 secondary HSL qualifier and Power Window assembly', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p14-grade-title')), findsOneWidget);

    await click(t, 'p14-grade-preview');
    expect(s.professional.secondaryQualifierId, 'skin');
    expect(s.professional.powerWindowTypeId, 'circle');
    expect(s.professional.secondaryCombineId, 'and');
    expect(s.professional.secondaryGradeNode, isNotNull);
    expect(s.professional.secondaryGradeSample, isNotNull);
    expect(s.professional.secondaryMaskAlpha, greaterThan(0.5));
    expect(find.byKey(const Key('p14-grade-mask')), findsOneWidget);
    expect(s.professional.secondaryGradeNote, contains('qualifier=skin'));
    expect(s.professional.secondaryGradeNote, contains('window=circle'));
    expect(s.professional.secondaryGradeNote, contains('invert=false'));

    final skinMask = s.professional.secondaryMaskAlpha!;
    await click(t, 'p14-grade-qualifier-sky');
    expect(s.professional.secondaryQualifierId, 'sky');
    // A mid-skin sample should drop out of a sky qualifier.
    expect(s.professional.secondaryMaskAlpha, lessThan(skinMask));

    await click(t, 'p14-grade-window-linear');
    expect(s.professional.powerWindowTypeId, 'linear');
    expect(
      s.professional.secondaryGradeNode!.window!.type,
      color.PowerWindowType.linearGradient,
    );
    await click(t, 'p14-grade-window-polygon');
    expect(
      s.professional.secondaryGradeNode!.window!.type,
      color.PowerWindowType.polygon,
    );

    await click(t, 'p14-grade-combine-or');
    expect(s.professional.secondaryCombineId, 'or');
    await click(t, 'p14-grade-invert-on');
    expect(s.professional.secondaryInvert, isTrue);
    expect(s.professional.secondaryGradeNode!.qualifier!.invert, isTrue);
    expect(s.professional.secondaryGradeNote, contains('invert=true'));
  });

  testWidgets('14.05 kinetic title and 3D text evaluator assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p14-title-title')), findsOneWidget);

    await click(t, 'p14-title-evaluate');
    expect(s.professional.kineticTitleTemplateId, 'lower_third_broadcast');
    expect(s.professional.kineticTitleFrame, isNotNull);
    final frame = s.professional.kineticTitleFrame!;
    expect(frame.templateId, 'lower_third_broadcast');
    expect(frame.units, isNotEmpty);
    expect(frame.staggerUnit, motion.TitleStaggerUnit.glyph);
    expect(frame.aspectRatio, motion.TitleAspectRatioPreset.landscape16x9);
    expect(find.byKey(const Key('p14-title-summary')), findsOneWidget);
    expect(
      s.professional.kineticTitleNote,
      contains('template=lower_third_broadcast'),
    );
    expect(s.professional.kineticTitleNote, contains('progress=0.5'));

    await click(t, 'p14-title-template-3d_flip_reveal');
    expect(s.professional.kineticTitleTemplateId, '3d_flip_reveal');
    expect(s.professional.kineticTitleFrame!.templateId, '3d_flip_reveal');
    expect(s.professional.kineticTitleNote, contains('3D 翻转显现'));

    await click(t, 'p14-title-stagger-word');
    expect(s.professional.kineticTitleStaggerId, 'word');
    expect(
      s.professional.kineticTitleFrame!.staggerUnit,
      motion.TitleStaggerUnit.word,
    );

    await click(t, 'p14-title-template-lower_third_broadcast');
    await click(t, 'p14-title-aspect-9x16');
    expect(
      s.professional.kineticTitleFrame!.aspectRatio,
      motion.TitleAspectRatioPreset.portrait9x16,
    );
    expect(s.professional.kineticTitleTemplateId, 'lower_third_broadcast');
    // The lower-third default anchor is clamped on 9:16 but not 16:9.
    expect(
      s.professional.kineticTitleFrame!.wasAnchorClampedToSafeArea,
      isTrue,
    );

    await click(t, 'p14-title-progress-0');
    expect(s.professional.kineticTitleProgress, 0);
    expect(
      s.professional.kineticTitleFrame!.phase,
      anyOf(
        motion.TitlePlaybackPhase.beforeEnter,
        motion.TitlePlaybackPhase.entering,
      ),
    );
    await click(t, 'p14-title-progress-100');
    expect(s.professional.kineticTitleProgress, 1);
    expect(
      s.professional.kineticTitleFrame!.phase,
      anyOf(
        motion.TitlePlaybackPhase.exiting,
        motion.TitlePlaybackPhase.afterExit,
      ),
    );
  });

  testWidgets('14.05 review comments and timecode checklist assembly', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    await click(t, 'p14-review-seed');
    expect(s.professional.reviewChecklist, isNotNull);
    expect(s.professional.reviewChecklist!.stats().total, 2);
    expect(s.professional.reviewChecklist!.stats().unresolvedCount, 2);
    expect(s.professional.reviewFilteredThreads, hasLength(2));
    expect(find.byKey(const Key('p14-review-badge')), findsOneWidget);
    expect(s.professional.reviewNote, contains('action=seed'));
    expect(s.professional.reviewChecklist!.canonicalHash, isNotEmpty);

    await click(t, 'p14-review-add');
    expect(s.professional.reviewChecklist!.stats().total, 3);
    expect(
      s.professional.reviewChecklist!.threadById('thread-added'),
      isNotNull,
    );
    expect(s.professional.reviewNote, contains('action=add'));

    await click(t, 'p14-review-resolve');
    expect(
      s.professional.reviewChecklist!.requireThread('thread-logo').status,
      doc.ReviewCommentStatus.resolved,
    );
    expect(s.professional.reviewChecklist!.stats().unresolvedCount, 2);
    expect(s.professional.reviewChecklist!.stats().resolvedCount, 1);

    await click(t, 'p14-review-filter-resolved');
    expect(s.professional.reviewFilterStatusId, 'resolved');
    expect(s.professional.reviewFilteredThreads, hasLength(1));
    expect(s.professional.reviewFilteredThreads.single.threadId, 'thread-logo');
    await click(t, 'p14-review-filter-unresolved');
    expect(s.professional.reviewFilteredThreads, hasLength(2));
    expect(
      s.professional.reviewFilteredThreads.every(
        (thread) => thread.status.isUnresolved,
      ),
      isTrue,
    );

    await click(t, 'p14-review-export-markdown');
    expect(s.professional.reviewExportKind, 'markdown');
    expect(s.professional.reviewChecklistExportPreview, contains('请检查 Logo。'));
    expect(s.professional.reviewChecklistExportPreview, contains('**resolved**'));
    expect(find.byKey(const Key('p14-review-export')), findsOneWidget);

    await click(t, 'p14-review-export-csv');
    expect(s.professional.reviewExportKind, 'csv');
    expect(
      s.professional.reviewChecklistExportPreview,
      contains('thread-logo'),
    );

    await click(t, 'p14-review-export-edl');
    expect(s.professional.reviewExportKind, 'edl');
    expect(s.professional.reviewChecklistExportPreview, contains('TITLE:'));
    expect(
      s.professional.reviewChecklistExportPreview,
      contains('FCM: NON-DROP FRAME'),
    );
  });
}
