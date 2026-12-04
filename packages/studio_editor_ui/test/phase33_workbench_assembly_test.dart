import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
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

void expectIsolatedFrom(
  Map<String, dynamic> data,
  String owned,
  List<String> others,
) {
  expect(data.containsKey(owned), isTrue, reason: 'missing $owned');
  for (final key in others) {
    expect(data.containsKey(key), isFalse, reason: 'leaked $key');
  }
}

const _priorKeys = <String>[
  'expandRotate',
  'deliveryPhotosensitivity',
  'deblock',
  'hissLowpass',
  'deskewRotate',
  'deliveryFlip',
  'deband',
  'rumbleHighpass',
  'cleanup',
  'dialogueCleanup',
  'captionBurnin',
  'phase27',
  'phase28',
  'phase29',
  'phase30',
  'phase31',
  'phase32',
  'socialFit',
  'deinterlace',
  'editTransition',
  'deliveryBumper',
  'chromaKey',
  'bookendFade',
  'freezeHold',
  'splitEditHandle',
  'fillerCut',
  'speakerEnergy',
  'letterboxCrop',
  'privacyBlur',
  'deliveryWatermark',
  'deliveryOrientation',
  'broadcastLegalize',
  'chapterSuggest',
  'denoise',
  'deflicker',
  'whiteBalance',
  'sharpen',
  'adeclip',
  'declick',
  'editJoinSmooth',
  'roomTone',
  'dubConform',
  'bookendAfade',
  'avDelay',
  'keystonePerspective',
  'deliveryDelogo',
  'colorspaceMatrix',
  'mainsHumNotch',
  'inverseTelecine',
  'deliveryFillborders',
  'chromaNr',
  'aemphasis',
];

void main() {
  testWidgets('33.05 keep-size shear assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p33-shear-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-ivtc-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-keystone-title')), findsOneWidget);

    await click(t, 'p33-shear-plan');
    expect(s.professional.frameShearPresetId, motion.shearHorizontalId);
    expect(s.professional.frameShearPlan, isNotNull);
    final horizontal = s.professional.frameShearPlan!;
    expect(horizontal.request.preset.id, 'shear_horizontal');
    expect(
      horizontal.coreFilter,
      'shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear',
    );
    expect(
      horizontal.filterGraph,
      '[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]',
    );
    expect(horizontal.appliedFilter, isTrue);
    expect(horizontal.reportOnly, isFalse);
    expect(horizontal.ok, isTrue);
    expect(horizontal.outputWidth, 320);
    expect(horizontal.outputHeight, 180);
    expect(horizontal.filterGraph, isNot(contains('rotate')));
    expect(horizontal.filterGraph, isNot(contains('perspective')));
    expect(horizontal.filterGraph, isNot(contains('enable=')));
    expect(horizontal.filterGraph, isNot(contains('[0:v]shear[')));
    expect(find.byKey(const Key('p33-shear-core')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'frameShear', [
      ..._priorKeys,
      'deliveryScale',
      'chromaShift',
      'extraStereo',
    ]);

    await click(t, 'p33-shear-preset-shear_vertical');
    expect(s.professional.frameShearPresetId, motion.shearVerticalId);
    expect(
      s.professional.frameShearPlan!.filterGraph,
      '[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]',
    );

    await click(t, 'p33-shear-preset-report_only');
    expect(s.professional.frameShearPresetId, motion.shearReportOnlyId);
    final report = s.professional.frameShearPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.ok, isTrue);
    expect(report.coreFilter, isEmpty);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('shear')));

    await click(t, 'p33-shear-preset-shear_horizontal');
    await click(t, 'p33-shear-plan-empty');
    final empty = s.professional.frameShearPlan!;
    expect(empty.ok, isFalse);
    expect(empty.appliedFilter, isFalse);
    expect(empty.coreFilter, isEmpty);
    expect(empty.filterGraph, isEmpty);
    expect(empty.errorCode, motion.ShearErrorCode.insufficientShearSpec);
    expect(find.byKey(const Key('p33-shear-error')), findsOneWidget);

    await click(t, 'p33-shear-plan-invalid');
    final invalid = s.professional.frameShearPlan!;
    expect(invalid.ok, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(invalid.errorCode, motion.ShearErrorCode.invalidShearSpec);
  });

  testWidgets('33.05 delivery scale assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p33-scale-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-fillborders-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-delogo-title')), findsOneWidget);

    await click(t, 'p33-scale-plan');
    expect(
      s.professional.deliveryScalePresetId,
      exchange.DeliveryScalePreset.workbenchDefault.id,
    );
    expect(s.professional.deliveryScalePlan, isNotNull);
    expect(s.professional.deliveryScalePlan!.ok, isTrue);
    expect(s.professional.deliveryScaleMissingCode, isNull);
    final fullHd = s.professional.deliveryScalePlan!;
    expect(
      fullHd.filterGraph,
      '[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]',
    );
    expect(fullHd.filterGraph, isNot(contains('enable=')));
    expect(fullHd.filterGraph, isNot(contains('crop')));
    expect(fullHd.filterGraph, isNot(contains('pad=')));
    expect(fullHd.filterGraph, isNot(contains('zoompan')));
    expect(fullHd.filterGraph, isNot(equals('[0:v]scale[vout]')));
    expect(find.byKey(const Key('p33-scale-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'deliveryScale', [
      ..._priorKeys,
      'frameShear',
      'chromaShift',
      'extraStereo',
    ]);

    await click(t, 'p33-scale-preset-scale_640x360');
    expect(s.professional.deliveryScalePresetId, 'scale_640x360');
    expect(
      s.professional.deliveryScalePlan!.filterGraph,
      '[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]',
    );

    await click(t, 'p33-scale-preset-report_only');
    expect(s.professional.deliveryScalePresetId, 'report_only');
    expect(s.professional.deliveryScalePlan!.ok, isTrue);
    expect(s.professional.deliveryScalePlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryScalePlan!.filterGraph,
      isNot(contains('scale')),
    );

    await click(t, 'p33-scale-plan-empty');
    expect(s.professional.deliveryScalePlan!.ok, isFalse);
    expect(
      s.professional.deliveryScaleMissingCode,
      exchange.DeliveryScaleIssueCode.insufficientScaleSpec.id,
    );
    expect(s.professional.deliveryScalePlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p33-scale-missing')), findsOneWidget);

    await click(t, 'p33-scale-plan-invalid');
    expect(s.professional.deliveryScalePlan!.ok, isFalse);
    expect(
      s.professional.deliveryScaleMissingCode,
      exchange.DeliveryScaleIssueCode.invalidScaleSpec.id,
    );
    expect(s.professional.deliveryScalePlan!.filterGraph, isEmpty);
  });

  testWidgets('33.05 chromashift assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p33-chromashift-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-chromanr-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-colorspace-title')), findsOneWidget);

    await click(t, 'p33-chromashift-plan');
    expect(s.professional.chromaShiftPresetId, 'chroma_shift_mild');
    expect(s.professional.chromaShiftPlan, isNotNull);
    expect(s.professional.chromaShiftPlan!.ok, isTrue);
    expect(s.professional.chromaShiftMissingCode, isNull);
    final mild = s.professional.chromaShiftPlan!;
    expect(
      mild.filterGraph,
      '[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]',
    );
    expect(mild.appliedFilter, isTrue);
    expect(mild.reportOnly, isFalse);
    expect(mild.filterGraph, isNot(contains('format=yuv420p')));
    expect(mild.filterGraph, isNot(contains('enable=')));
    expect(mild.filterGraph, isNot(contains('rgbashift')));
    expect(mild.filterGraph, isNot(contains('chromanr')));
    expect(mild.filterGraph, isNot(contains('hqdn3d')));
    expect(find.byKey(const Key('p33-chromashift-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'chromaShift', [
      ..._priorKeys,
      'frameShear',
      'deliveryScale',
      'extraStereo',
    ]);

    await click(t, 'p33-chromashift-preset-chroma_shift_strong');
    expect(s.professional.chromaShiftPresetId, 'chroma_shift_strong');
    expect(
      s.professional.chromaShiftPlan!.filterGraph,
      '[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]',
    );

    await click(t, 'p33-chromashift-preset-report_only');
    expect(s.professional.chromaShiftPresetId, 'report_only');
    final report = s.professional.chromaShiftPlan!;
    expect(report.ok, isTrue);
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('chromashift')));

    await click(t, 'p33-chromashift-preset-chroma_shift_mild');
    await click(t, 'p33-chromashift-plan-empty');
    expect(s.professional.chromaShiftPlan!.ok, isFalse);
    expect(
      s.professional.chromaShiftMissingCode,
      color.insufficientChromashiftSpec,
    );
    expect(s.professional.chromaShiftPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p33-chromashift-missing')), findsOneWidget);

    await click(t, 'p33-chromashift-plan-invalid');
    expect(s.professional.chromaShiftPlan!.ok, isFalse);
    expect(s.professional.chromaShiftMissingCode, color.invalidChromashiftSpec);
    expect(s.professional.chromaShiftPlan!.filterGraph, isEmpty);
  });

  testWidgets('33.05 extrastereo assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p33-extrastereo-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-emphasis-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-hum-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-hiss-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p33-extrastereo-plan');
    expect(s.professional.extraStereoPresetId, 'stereo_widen_mild');
    expect(s.professional.extraStereoPlan, isNotNull);
    final mild = s.professional.extraStereoPlan!;
    expect(mild.preset.id.id, 'stereo_widen_mild');
    expect(mild.appliesExtrastereo, isTrue);
    expect(mild.isReportOnly, isFalse);
    expect(mild.filterGraph, '[0:a]extrastereo=m=1.5:c=1[es_out]');
    expect(mild.filterGraph, isNot(contains('dialoguenhance')));
    expect(mild.filterGraph, isNot(contains('stereowiden')));
    expect(mild.filterGraph, isNot(contains('enable=')));
    expect(mild.filterGraph, isNot(contains('[aem_out]')));
    expect(mild.filterGraph, isNot(contains('[mhn_out]')));
    expect(mild.filterGraph, isNot(contains('[rhp_out]')));
    expect(mild.filterGraph, isNot(contains('[hlp_out]')));
    expect(mild.filterGraph, isNot(equals('[0:a]extrastereo[es_out]')));
    expect(find.byKey(const Key('p33-extrastereo-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'extraStereo', [
      ..._priorKeys,
      'frameShear',
      'deliveryScale',
      'chromaShift',
    ]);

    await click(t, 'p33-extrastereo-preset-stereo_widen_strong');
    expect(s.professional.extraStereoPresetId, 'stereo_widen_strong');
    expect(
      s.professional.extraStereoPlan!.filterGraph,
      '[0:a]extrastereo=m=2.5:c=1[es_out]',
    );

    await click(t, 'p33-extrastereo-preset-report_only');
    expect(s.professional.extraStereoPresetId, 'report_only');
    final report = s.professional.extraStereoPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesExtrastereo, isFalse);
    expect(report.filterGraph, isEmpty);
    expect([
      for (final w in report.warnings) w.code,
    ], contains(audio.ExtrastereoWarning.reportOnlyNoFilterCode));

    await click(t, 'p33-extrastereo-preset-stereo_widen_mild');
    await click(t, 'p33-extrastereo-plan-empty');
    final identity = s.professional.extraStereoPlan!;
    expect(identity.appliesExtrastereo, isFalse);
    expect(identity.filterGraph, isEmpty);
    expect(
      identity.errorCode,
      audio.ExtrastereoError.insufficientExtrastereoSpecCode,
    );
    expect(find.byKey(const Key('p33-extrastereo-error')), findsOneWidget);

    await click(t, 'p33-extrastereo-plan-invalid');
    final mono = s.professional.extraStereoPlan!;
    expect(mono.appliesExtrastereo, isFalse);
    expect(mono.filterGraph, isEmpty);
    expect(mono.errorCode, audio.ExtrastereoError.unsupportedChannelLayoutCode);
    expect(find.byKey(const Key('p33-extrastereo-error')), findsOneWidget);
  });
}
