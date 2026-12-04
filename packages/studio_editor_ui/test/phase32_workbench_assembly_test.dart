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
];

void main() {
  testWidgets('32.05 inverse telecine assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p32-ivtc-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-keystone-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-expand-title')), findsOneWidget);

    await click(t, 'p32-ivtc-plan');
    expect(s.professional.inverseTelecinePresetId, motion.ivtc23TffId);
    expect(s.professional.inverseTelecinePlan, isNotNull);
    final tff = s.professional.inverseTelecinePlan!;
    expect(tff.request.preset.id, 'ivtc_23_tff');
    expect(tff.coreFilter, 'fieldmatch=order=tff:mode=pc,decimate=cycle=5');
    expect(
      tff.filterGraph,
      '[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]',
    );
    expect(tff.appliedFilter, isTrue);
    expect(tff.reportOnly, isFalse);
    expect(tff.ok, isTrue);
    expect(tff.outputWidth, 320);
    expect(tff.outputHeight, 180);
    expect(tff.outputFrameRate, 24);
    expect(tff.filterGraph, isNot(contains('order=auto')));
    expect(tff.filterGraph, isNot(contains('fps=')));
    expect(tff.filterGraph, isNot(contains('detelecine')));
    expect(tff.filterGraph, isNot(contains('bwdif')));
    expect(tff.filterGraph, isNot(contains('yadif')));
    expect(tff.filterGraph, isNot(contains('enable=')));
    expect(find.byKey(const Key('p32-ivtc-core')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'inverseTelecine', [
      ..._priorKeys,
      'deliveryFillborders',
      'chromaNr',
      'aemphasis',
    ]);

    await click(t, 'p32-ivtc-preset-ivtc_23_bff');
    expect(s.professional.inverseTelecinePresetId, motion.ivtc23BffId);
    expect(
      s.professional.inverseTelecinePlan!.filterGraph,
      '[0:v]fieldmatch=order=bff:mode=pc,decimate=cycle=5,format=yuv420p[vout]',
    );

    await click(t, 'p32-ivtc-preset-report_only');
    expect(
      s.professional.inverseTelecinePresetId,
      motion.inverseTelecineReportOnlyId,
    );
    final report = s.professional.inverseTelecinePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.ok, isTrue);
    expect(report.coreFilter, isEmpty);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('fieldmatch')));

    await click(t, 'p32-ivtc-preset-ivtc_23_tff');
    await click(t, 'p32-ivtc-plan-empty');
    final empty = s.professional.inverseTelecinePlan!;
    expect(empty.ok, isFalse);
    expect(empty.appliedFilter, isFalse);
    expect(empty.coreFilter, isEmpty);
    expect(empty.filterGraph, isEmpty);
    expect(
      empty.errorCode,
      motion.InverseTelecineErrorCode.insufficientIvtcSpec,
    );
    expect(find.byKey(const Key('p32-ivtc-error')), findsOneWidget);

    await click(t, 'p32-ivtc-plan-invalid');
    final invalid = s.professional.inverseTelecinePlan!;
    expect(invalid.ok, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(invalid.errorCode, motion.InverseTelecineErrorCode.invalidIvtcSpec);
    expect(invalid.filterGraph, isNot(contains('order=auto')));
  });

  testWidgets('32.05 delivery fillborders assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p32-fillborders-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-delogo-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-photosens-title')), findsOneWidget);

    await click(t, 'p32-fillborders-plan');
    expect(s.professional.deliveryFillbordersPresetId, 'fill_smear');
    expect(s.professional.deliveryFillbordersPlan, isNotNull);
    expect(s.professional.deliveryFillbordersPlan!.ok, isTrue);
    expect(s.professional.deliveryFillbordersMissingCode, isNull);
    final smear = s.professional.deliveryFillbordersPlan!;
    expect(
      smear.filterGraph,
      '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,format=yuv420p[vout]',
    );
    expect(smear.filterGraph, isNot(contains('enable=')));
    expect(smear.filterGraph, isNot(contains('crop')));
    expect(smear.filterGraph, isNot(contains('delogo')));
    expect(smear.filterGraph, isNot(contains('pad=')));
    expect(smear.filterGraph, isNot(contains('boxblur')));
    expect(smear.filterGraph, isNot(contains('cover_rect')));
    expect(find.byKey(const Key('p32-fillborders-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'deliveryFillborders', [
      ..._priorKeys,
      'inverseTelecine',
      'chromaNr',
      'aemphasis',
    ]);

    await click(t, 'p32-fillborders-preset-fill_mirror');
    expect(s.professional.deliveryFillbordersPresetId, 'fill_mirror');
    expect(
      s.professional.deliveryFillbordersPlan!.filterGraph,
      '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=mirror,format=yuv420p[vout]',
    );

    await click(t, 'p32-fillborders-preset-fill_fixed_black');
    expect(
      s.professional.deliveryFillbordersPlan!.filterGraph,
      '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=fixed:color=black,format=yuv420p[vout]',
    );

    await click(t, 'p32-fillborders-preset-report_only');
    expect(s.professional.deliveryFillbordersPresetId, 'report_only');
    expect(s.professional.deliveryFillbordersPlan!.ok, isTrue);
    expect(s.professional.deliveryFillbordersPlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryFillbordersPlan!.filterGraph,
      isNot(contains('fillborders')),
    );

    await click(t, 'p32-fillborders-plan-empty');
    expect(s.professional.deliveryFillbordersPlan!.ok, isFalse);
    expect(
      s.professional.deliveryFillbordersMissingCode,
      exchange.DeliveryFillbordersIssueCode.insufficientFillbordersSpec.id,
    );
    expect(s.professional.deliveryFillbordersPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p32-fillborders-missing')), findsOneWidget);

    await click(t, 'p32-fillborders-plan-invalid');
    expect(s.professional.deliveryFillbordersPlan!.ok, isFalse);
    expect(
      s.professional.deliveryFillbordersMissingCode,
      exchange.DeliveryFillbordersIssueCode.invalidFillbordersSpec.id,
    );
    expect(s.professional.deliveryFillbordersPlan!.filterGraph, isEmpty);
  });

  testWidgets('32.05 chromanr assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p32-chromanr-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-colorspace-title')), findsOneWidget);

    await click(t, 'p32-chromanr-plan');
    expect(s.professional.chromaNrPresetId, 'chromanr_medium');
    expect(s.professional.chromaNrPlan, isNotNull);
    final medium = s.professional.chromaNrPlan!;
    expect(medium.ok, isTrue);
    expect(medium.appliedFilter, isTrue);
    expect(medium.reportOnly, isFalse);
    expect(
      medium.filterGraph,
      'chromanr=thres=30:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan',
    );
    expect(medium.filterGraph, isNot(contains('hqdn3d')));
    expect(medium.filterGraph, isNot(contains('nlmeans')));
    expect(medium.filterGraph, isNot(contains('enable=')));
    expect(s.professional.chromaNrMissingCode, isNull);
    expect(find.byKey(const Key('p32-chromanr-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'chromaNr', [
      ..._priorKeys,
      'inverseTelecine',
      'deliveryFillborders',
      'aemphasis',
    ]);

    await click(t, 'p32-chromanr-preset-chromanr_mild');
    expect(s.professional.chromaNrPresetId, 'chromanr_mild');
    expect(
      s.professional.chromaNrPlan!.filterGraph,
      'chromanr=thres=20:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan',
    );

    await click(t, 'p32-chromanr-preset-chromanr_strong');
    expect(
      s.professional.chromaNrPlan!.filterGraph,
      'chromanr=thres=50:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan',
    );

    await click(t, 'p32-chromanr-preset-report_only');
    expect(s.professional.chromaNrPresetId, 'report_only');
    final report = s.professional.chromaNrPlan!;
    expect(report.ok, isTrue);
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('chromanr')));

    await click(t, 'p32-chromanr-plan-empty');
    expect(s.professional.chromaNrPlan!.ok, isFalse);
    expect(s.professional.chromaNrMissingCode, color.invalidChromanrSpec);
    expect(s.professional.chromaNrPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p32-chromanr-missing')), findsOneWidget);

    await click(t, 'p32-chromanr-preset-chromanr_medium');
    await click(t, 'p32-chromanr-plan-invalid');
    expect(s.professional.chromaNrPlan!.ok, isFalse);
    expect(s.professional.chromaNrPlan!.errorCode, color.invalidChromanrSpec);
    expect(s.professional.chromaNrPlan!.filterGraph, isEmpty);
  });

  testWidgets('32.05 aemphasis assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p32-emphasis-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-hum-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-hiss-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p32-emphasis-plan');
    expect(s.professional.aemphasisPresetId, 'deemph_cd');
    expect(s.professional.aemphasisPlan, isNotNull);
    final cd = s.professional.aemphasisPlan!;
    expect(cd.appliesAemphasis, isTrue);
    expect(cd.isReportOnly, isFalse);
    expect(cd.expectedOutputDurationSec, 3.0);
    expect(cd.filterGraph, '[0:a]aemphasis=mode=reproduction:type=cd[aem_out]');
    expect(cd.filterGraph, isNot(contains('highpass')));
    expect(cd.filterGraph, isNot(contains('lowpass')));
    expect(cd.filterGraph, isNot(contains('bandreject')));
    expect(cd.filterGraph, isNot(contains('[mhn_out]')));
    expect(cd.filterGraph, isNot(contains('[rhp_out]')));
    expect(cd.filterGraph, isNot(contains('[hlp_out]')));
    expect(cd.filterGraph, isNot(contains('outdoor_wind_rumble')));
    expect(cd.filterGraph, isNot(contains('enable=')));
    expect(find.byKey(const Key('p32-emphasis-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'aemphasis', [
      ..._priorKeys,
      'inverseTelecine',
      'deliveryFillborders',
      'chromaNr',
    ]);

    await click(t, 'p32-emphasis-preset-deemph_riaa');
    expect(s.professional.aemphasisPresetId, 'deemph_riaa');
    expect(
      s.professional.aemphasisPlan!.filterGraph,
      '[0:a]aemphasis=mode=reproduction:type=riaa[aem_out]',
    );

    await click(t, 'p32-emphasis-preset-deemph_75fm');
    expect(
      s.professional.aemphasisPlan!.filterGraph,
      '[0:a]aemphasis=mode=reproduction:type=75fm[aem_out]',
    );

    await click(t, 'p32-emphasis-preset-deemph_50fm');
    expect(
      s.professional.aemphasisPlan!.filterGraph,
      '[0:a]aemphasis=mode=reproduction:type=50fm[aem_out]',
    );

    await click(t, 'p32-emphasis-preset-report_only');
    expect(s.professional.aemphasisPresetId, 'report_only');
    final report = s.professional.aemphasisPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesAemphasis, isFalse);
    expect(report.filterGraph, isEmpty);
    expect([
      for (final w in report.warnings) w.code,
    ], contains(audio.AemphasisWarning.reportOnlyNoFilterCode));

    await click(t, 'p32-emphasis-preset-deemph_cd');
    await click(t, 'p32-emphasis-plan-invalid');
    final invalid = s.professional.aemphasisPlan!;
    expect(invalid.appliesAemphasis, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(
      invalid.errorCode,
      audio.AemphasisError.productionModeUnsupportedCode,
    );
    expect(find.byKey(const Key('p32-emphasis-error')), findsOneWidget);
  });
}
