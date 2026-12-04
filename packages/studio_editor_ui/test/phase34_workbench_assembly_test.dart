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
  'frameShear',
  'deliveryScale',
  'chromaShift',
  'extraStereo',
];

void main() {
  testWidgets('34.05 keep-size directional blur assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p34-dblur-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-shear-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-ivtc-title')), findsOneWidget);

    await click(t, 'p34-dblur-plan');
    expect(s.professional.directionalBlurPresetId, motion.dblurHorizontalId);
    expect(s.professional.directionalBlurPlan, isNotNull);
    final horizontal = s.professional.directionalBlurPlan!;
    expect(horizontal.request.preset.id, 'dblur_horizontal');
    expect(horizontal.coreFilter, 'dblur=angle=0:radius=5:planes=15');
    expect(
      horizontal.filterGraph,
      '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]',
    );
    expect(horizontal.appliedFilter, isTrue);
    expect(horizontal.reportOnly, isFalse);
    expect(horizontal.ok, isTrue);
    expect(horizontal.outputWidth, 320);
    expect(horizontal.outputHeight, 180);
    expect(horizontal.filterGraph, isNot(contains('shear')));
    expect(horizontal.filterGraph, isNot(contains('gblur')));
    expect(horizontal.filterGraph, isNot(contains('enable=')));
    expect(horizontal.filterGraph, isNot(contains('[0:v]dblur[')));
    expect(find.byKey(const Key('p34-dblur-core')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'directionalBlur', [
      ..._priorKeys,
      'deliveryCrop',
      'exposureComp',
      'dynaudNorm',
    ]);

    await click(t, 'p34-dblur-preset-dblur_vertical');
    expect(s.professional.directionalBlurPresetId, motion.dblurVerticalId);
    expect(
      s.professional.directionalBlurPlan!.filterGraph,
      '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]',
    );

    await click(t, 'p34-dblur-preset-report_only');
    expect(s.professional.directionalBlurPresetId, motion.dblurReportOnlyId);
    final report = s.professional.directionalBlurPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.ok, isTrue);
    expect(report.coreFilter, isEmpty);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('dblur')));

    await click(t, 'p34-dblur-preset-dblur_horizontal');
    await click(t, 'p34-dblur-plan-empty');
    final empty = s.professional.directionalBlurPlan!;
    expect(empty.ok, isFalse);
    expect(empty.appliedFilter, isFalse);
    expect(empty.coreFilter, isEmpty);
    expect(empty.filterGraph, isEmpty);
    expect(empty.errorCode, motion.DblurErrorCode.insufficientDblurSpec);
    expect(find.byKey(const Key('p34-dblur-error')), findsOneWidget);

    await click(t, 'p34-dblur-plan-invalid');
    final invalid = s.professional.directionalBlurPlan!;
    expect(invalid.ok, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(invalid.errorCode, motion.DblurErrorCode.invalidDblurSpec);
  });

  testWidgets('34.05 delivery crop assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p34-crop-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-scale-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-fillborders-title')), findsOneWidget);

    await click(t, 'p34-crop-plan');
    expect(
      s.professional.deliveryCropPresetId,
      exchange.DeliveryCropPreset.workbenchDefault.id,
    );
    expect(s.professional.deliveryCropPlan, isNotNull);
    expect(s.professional.deliveryCropPlan!.ok, isTrue);
    expect(s.professional.deliveryCropMissingCode, isNull);
    final centered = s.professional.deliveryCropPlan!;
    expect(
      centered.filterGraph,
      '[0:v]crop=160:90:80:45,format=yuv420p[vout]',
    );
    expect(centered.filterGraph, isNot(contains('enable=')));
    expect(centered.filterGraph, isNot(contains('scale')));
    expect(centered.filterGraph, isNot(contains('pad=')));
    expect(centered.filterGraph, isNot(contains('zoompan')));
    expect(centered.filterGraph, isNot(equals('[0:v]crop[vout]')));
    expect(find.byKey(const Key('p34-crop-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'deliveryCrop', [
      ..._priorKeys,
      'directionalBlur',
      'exposureComp',
      'dynaudNorm',
    ]);

    await click(t, 'p34-crop-preset-crop_160x90_topleft');
    expect(s.professional.deliveryCropPresetId, 'crop_160x90_topleft');
    expect(
      s.professional.deliveryCropPlan!.filterGraph,
      '[0:v]crop=160:90:0:0,format=yuv420p[vout]',
    );

    await click(t, 'p34-crop-preset-report_only');
    expect(s.professional.deliveryCropPresetId, 'report_only');
    expect(s.professional.deliveryCropPlan!.ok, isTrue);
    expect(s.professional.deliveryCropPlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryCropPlan!.filterGraph,
      isNot(contains('crop')),
    );

    await click(t, 'p34-crop-plan-empty');
    expect(s.professional.deliveryCropPlan!.ok, isFalse);
    expect(
      s.professional.deliveryCropMissingCode,
      exchange.DeliveryCropIssueCode.insufficientCropSpec.id,
    );
    expect(s.professional.deliveryCropPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p34-crop-missing')), findsOneWidget);

    await click(t, 'p34-crop-plan-invalid');
    expect(s.professional.deliveryCropPlan!.ok, isFalse);
    expect(
      s.professional.deliveryCropMissingCode,
      exchange.DeliveryCropIssueCode.invalidCropSpec.id,
    );
    expect(s.professional.deliveryCropPlan!.filterGraph, isEmpty);
  });

  testWidgets('34.05 exposure compensation assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p34-exposure-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-chromashift-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-chromanr-title')), findsOneWidget);

    await click(t, 'p34-exposure-plan');
    expect(s.professional.exposureCompPresetId, 'exposure_plus_half');
    expect(s.professional.exposureCompPlan, isNotNull);
    expect(s.professional.exposureCompPlan!.ok, isTrue);
    expect(s.professional.exposureCompMissingCode, isNull);
    final plusHalf = s.professional.exposureCompPlan!;
    expect(
      plusHalf.filterGraph,
      '[0:v]exposure=exposure=0.5:black=0[vout]',
    );
    expect(plusHalf.appliedFilter, isTrue);
    expect(plusHalf.reportOnly, isFalse);
    expect(plusHalf.filterGraph, isNot(contains('format=yuv420p')));
    expect(plusHalf.filterGraph, isNot(contains('enable=')));
    expect(plusHalf.filterGraph, isNot(contains('eq=')));
    expect(plusHalf.filterGraph, isNot(contains('chromashift')));
    expect(find.byKey(const Key('p34-exposure-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'exposureComp', [
      ..._priorKeys,
      'directionalBlur',
      'deliveryCrop',
      'dynaudNorm',
    ]);

    await click(t, 'p34-exposure-preset-exposure_plus_1');
    expect(s.professional.exposureCompPresetId, 'exposure_plus_1');
    expect(
      s.professional.exposureCompPlan!.filterGraph,
      '[0:v]exposure=exposure=1:black=0[vout]',
    );

    await click(t, 'p34-exposure-preset-report_only');
    expect(s.professional.exposureCompPresetId, 'report_only');
    final report = s.professional.exposureCompPlan!;
    expect(report.ok, isTrue);
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('exposure')));

    await click(t, 'p34-exposure-preset-exposure_plus_half');
    await click(t, 'p34-exposure-plan-empty');
    expect(s.professional.exposureCompPlan!.ok, isFalse);
    expect(
      s.professional.exposureCompMissingCode,
      color.insufficientExposureSpec,
    );
    expect(s.professional.exposureCompPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p34-exposure-missing')), findsOneWidget);

    await click(t, 'p34-exposure-plan-invalid');
    expect(s.professional.exposureCompPlan!.ok, isFalse);
    expect(s.professional.exposureCompMissingCode, color.invalidExposureSpec);
    expect(s.professional.exposureCompPlan!.filterGraph, isEmpty);
  });

  testWidgets('34.05 dynaudnorm assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p34-dynaudnorm-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-extrastereo-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-emphasis-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-hum-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-hiss-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p34-dynaudnorm-plan');
    expect(s.professional.dynaudNormPresetId, 'dynaudnorm_mild');
    expect(s.professional.dynaudNormPlan, isNotNull);
    final mild = s.professional.dynaudNormPlan!;
    expect(mild.preset.id.id, 'dynaudnorm_mild');
    expect(mild.appliesDynaudnorm, isTrue);
    expect(mild.isReportOnly, isFalse);
    expect(
      mild.filterGraph,
      '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]',
    );
    expect(mild.filterGraph, isNot(contains('loudnorm')));
    expect(mild.filterGraph, isNot(contains('alimiter')));
    expect(mild.filterGraph, isNot(contains('enable=')));
    expect(mild.filterGraph, isNot(contains('[es_out]')));
    expect(mild.filterGraph, isNot(contains('[aem_out]')));
    expect(mild.filterGraph, isNot(contains('[mhn_out]')));
    expect(mild.filterGraph, isNot(equals('[0:a]dynaudnorm[dn_out]')));
    expect(find.byKey(const Key('p34-dynaudnorm-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'dynaudNorm', [
      ..._priorKeys,
      'directionalBlur',
      'deliveryCrop',
      'exposureComp',
    ]);

    await click(t, 'p34-dynaudnorm-preset-dynaudnorm_strong');
    expect(s.professional.dynaudNormPresetId, 'dynaudnorm_strong');
    expect(
      s.professional.dynaudNormPlan!.filterGraph,
      '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]',
    );

    await click(t, 'p34-dynaudnorm-preset-report_only');
    expect(s.professional.dynaudNormPresetId, 'report_only');
    final report = s.professional.dynaudNormPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesDynaudnorm, isFalse);
    expect(report.filterGraph, isEmpty);
    expect([
      for (final w in report.warnings) w.code,
    ], contains(audio.DynaudnormWarning.reportOnlyNoFilterCode));

    await click(t, 'p34-dynaudnorm-preset-dynaudnorm_mild');
    await click(t, 'p34-dynaudnorm-plan-empty');
    final missing = s.professional.dynaudNormPlan!;
    expect(missing.appliesDynaudnorm, isFalse);
    expect(missing.filterGraph, isEmpty);
    expect(
      missing.errorCode,
      audio.DynaudnormError.insufficientDynaudnormSpecCode,
    );
    expect(find.byKey(const Key('p34-dynaudnorm-error')), findsOneWidget);

    await click(t, 'p34-dynaudnorm-plan-invalid');
    final invalid = s.professional.dynaudNormPlan!;
    expect(invalid.appliesDynaudnorm, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(invalid.errorCode, audio.DynaudnormError.invalidDynaudnormSpecCode);
    expect(find.byKey(const Key('p34-dynaudnorm-error')), findsOneWidget);
  });
}
