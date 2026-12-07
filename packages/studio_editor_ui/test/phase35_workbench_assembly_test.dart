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
  'directionalBlur',
  'deliveryCrop',
  'exposureComp',
  'dynaudNorm',
];

void main() {
  testWidgets('35.05 keep-edge smartblur assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p35-smartblur-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-dblur-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-shear-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-ivtc-title')), findsOneWidget);

    await click(t, 'p35-smartblur-plan');
    expect(s.professional.smartBlurPresetId, motion.smartblurMildId);
    expect(s.professional.smartBlurPlan, isNotNull);
    final mild = s.professional.smartBlurPlan!;
    expect(mild.request.preset.id, 'smartblur_mild');
    expect(
      mild.coreFilter,
      'smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0',
    );
    expect(
      mild.filterGraph,
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]',
    );
    expect(mild.appliedFilter, isTrue);
    expect(mild.reportOnly, isFalse);
    expect(mild.ok, isTrue);
    expect(mild.outputWidth, 320);
    expect(mild.outputHeight, 180);
    expect(mild.filterGraph, isNot(contains('dblur')));
    expect(mild.filterGraph, isNot(contains('gblur')));
    expect(mild.filterGraph, isNot(contains('enable=')));
    expect(mild.filterGraph, isNot(contains('[0:v]smartblur[')));
    expect(find.byKey(const Key('p35-smartblur-core')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'smartBlur', [
      ..._priorKeys,
      'deliveryBlackPad',
      'colorHold',
      'audioPad',
    ]);

    await click(t, 'p35-smartblur-preset-smartblur_strong');
    expect(s.professional.smartBlurPresetId, motion.smartblurStrongId);
    expect(
      s.professional.smartBlurPlan!.filterGraph,
      '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]',
    );

    await click(t, 'p35-smartblur-preset-report_only');
    expect(s.professional.smartBlurPresetId, motion.smartblurReportOnlyId);
    final report = s.professional.smartBlurPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.ok, isTrue);
    expect(report.coreFilter, isEmpty);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('smartblur')));

    await click(t, 'p35-smartblur-preset-smartblur_mild');
    await click(t, 'p35-smartblur-plan-empty');
    final empty = s.professional.smartBlurPlan!;
    expect(empty.ok, isFalse);
    expect(empty.appliedFilter, isFalse);
    expect(empty.coreFilter, isEmpty);
    expect(empty.filterGraph, isEmpty);
    expect(
      empty.errorCode,
      motion.SmartblurErrorCode.insufficientSmartblurSpec,
    );
    expect(find.byKey(const Key('p35-smartblur-error')), findsOneWidget);

    await click(t, 'p35-smartblur-plan-invalid');
    final invalid = s.professional.smartBlurPlan!;
    expect(invalid.ok, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(
      invalid.errorCode,
      motion.SmartblurErrorCode.invalidSmartblurSpec,
    );
  });

  testWidgets('35.05 delivery black pad assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p35-tpad-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-crop-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-scale-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-fillborders-title')), findsOneWidget);

    await click(t, 'p35-tpad-plan');
    expect(
      s.professional.deliveryBlackPadPresetId,
      exchange.DeliveryBlackPadPreset.workbenchDefault.id,
    );
    expect(s.professional.deliveryBlackPadPlan, isNotNull);
    expect(s.professional.deliveryBlackPadPlan!.ok, isTrue);
    expect(s.professional.deliveryBlackPadMissingCode, isNull);
    final oneSec = s.professional.deliveryBlackPadPlan!;
    expect(
      oneSec.filterGraph,
      '[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]',
    );
    expect(oneSec.filterGraph, isNot(contains('enable=')));
    expect(oneSec.filterGraph, isNot(contains('clone')));
    expect(oneSec.filterGraph, isNot(contains('freeze')));
    expect(oneSec.filterGraph, isNot(equals('[0:v]tpad[vout]')));
    expect(find.byKey(const Key('p35-tpad-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'deliveryBlackPad', [
      ..._priorKeys,
      'smartBlur',
      'colorHold',
      'audioPad',
    ]);

    await click(t, 'p35-tpad-preset-pad_black_2s');
    expect(s.professional.deliveryBlackPadPresetId, 'pad_black_2s');
    expect(
      s.professional.deliveryBlackPadPlan!.filterGraph,
      '[0:v]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]',
    );

    await click(t, 'p35-tpad-preset-report_only');
    expect(s.professional.deliveryBlackPadPresetId, 'report_only');
    expect(s.professional.deliveryBlackPadPlan!.ok, isTrue);
    expect(s.professional.deliveryBlackPadPlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryBlackPadPlan!.filterGraph,
      isNot(contains('tpad')),
    );

    await click(t, 'p35-tpad-plan-empty');
    expect(s.professional.deliveryBlackPadPlan!.ok, isFalse);
    expect(
      s.professional.deliveryBlackPadMissingCode,
      exchange.DeliveryBlackPadIssueCode.insufficientBlackPadSpec.id,
    );
    expect(s.professional.deliveryBlackPadPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p35-tpad-missing')), findsOneWidget);

    await click(t, 'p35-tpad-plan-invalid');
    expect(s.professional.deliveryBlackPadPlan!.ok, isFalse);
    expect(
      s.professional.deliveryBlackPadMissingCode,
      exchange.DeliveryBlackPadIssueCode.invalidBlackPadSpec.id,
    );
    expect(s.professional.deliveryBlackPadPlan!.filterGraph, isEmpty);
  });

  testWidgets('35.05 colorhold assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p35-colorhold-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-exposure-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-chromashift-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-chromanr-title')), findsOneWidget);

    await click(t, 'p35-colorhold-plan');
    expect(s.professional.colorHoldPresetId, 'colorhold_red');
    expect(s.professional.colorHoldPlan, isNotNull);
    expect(s.professional.colorHoldPlan!.ok, isTrue);
    expect(s.professional.colorHoldMissingCode, isNull);
    final red = s.professional.colorHoldPlan!;
    expect(
      red.filterGraph,
      '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]',
    );
    expect(red.appliedFilter, isTrue);
    expect(red.reportOnly, isFalse);
    expect(red.filterGraph, contains('format=gbrp'));
    expect(red.filterGraph, isNot(contains('enable=')));
    expect(red.filterGraph, isNot(contains('eq=')));
    expect(red.filterGraph, isNot(contains('chromashift')));
    expect(red.filterGraph, isNot(contains('selectivecolor')));
    expect(find.byKey(const Key('p35-colorhold-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'colorHold', [
      ..._priorKeys,
      'smartBlur',
      'deliveryBlackPad',
      'audioPad',
    ]);

    await click(t, 'p35-colorhold-preset-colorhold_blue');
    expect(s.professional.colorHoldPresetId, 'colorhold_blue');
    expect(
      s.professional.colorHoldPlan!.filterGraph,
      '[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]',
    );

    await click(t, 'p35-colorhold-preset-report_only');
    expect(s.professional.colorHoldPresetId, 'report_only');
    final report = s.professional.colorHoldPlan!;
    expect(report.ok, isTrue);
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('colorhold')));

    await click(t, 'p35-colorhold-plan-empty');
    expect(s.professional.colorHoldPlan!.ok, isFalse);
    expect(
      s.professional.colorHoldMissingCode,
      color.insufficientColorholdSpec,
    );
    expect(s.professional.colorHoldPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p35-colorhold-missing')), findsOneWidget);

    await click(t, 'p35-colorhold-plan-invalid');
    expect(s.professional.colorHoldPlan!.ok, isFalse);
    expect(
      s.professional.colorHoldMissingCode,
      color.invalidColorholdSpec,
    );
    expect(s.professional.colorHoldPlan!.filterGraph, isEmpty);
  });

  testWidgets('35.05 apad assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p35-apad-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-dynaudnorm-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-extrastereo-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-emphasis-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-hum-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-hiss-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p35-apad-plan');
    expect(s.professional.audioPadPresetId, 'apad_1s');
    expect(s.professional.audioPadPlan, isNotNull);
    final oneSec = s.professional.audioPadPlan!;
    expect(oneSec.preset.id.id, 'apad_1s');
    expect(oneSec.appliesApad, isTrue);
    expect(oneSec.isReportOnly, isFalse);
    expect(oneSec.filterGraph, '[0:a]apad=pad_dur=1[ap_out]');
    expect(oneSec.filterGraph, isNot(contains('loudnorm')));
    expect(oneSec.filterGraph, isNot(contains('dynaudnorm')));
    expect(oneSec.filterGraph, isNot(contains('alimiter')));
    expect(oneSec.filterGraph, isNot(contains('enable=')));
    expect(oneSec.filterGraph, isNot(contains('[dn_out]')));
    expect(oneSec.filterGraph, isNot(contains('[es_out]')));
    expect(oneSec.filterGraph, isNot(contains('[aem_out]')));
    expect(oneSec.filterGraph, isNot(equals('[0:a]apad[ap_out]')));
    expect(find.byKey(const Key('p35-apad-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'audioPad', [
      ..._priorKeys,
      'smartBlur',
      'deliveryBlackPad',
      'colorHold',
    ]);

    await click(t, 'p35-apad-preset-apad_whole_4s');
    expect(s.professional.audioPadPresetId, 'apad_whole_4s');
    expect(
      s.professional.audioPadPlan!.filterGraph,
      '[0:a]apad=whole_dur=4[ap_out]',
    );

    await click(t, 'p35-apad-preset-report_only');
    expect(s.professional.audioPadPresetId, 'report_only');
    final report = s.professional.audioPadPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesApad, isFalse);
    expect(report.filterGraph, isEmpty);
    expect([
      for (final w in report.warnings) w.code,
    ], contains(audio.ApadWarning.reportOnlyNoFilterCode));

    await click(t, 'p35-apad-preset-apad_1s');
    await click(t, 'p35-apad-plan-empty');
    final missing = s.professional.audioPadPlan!;
    expect(missing.appliesApad, isFalse);
    expect(missing.filterGraph, isEmpty);
    expect(missing.errorCode, audio.ApadError.insufficientApadSpecCode);
    expect(find.byKey(const Key('p35-apad-error')), findsOneWidget);

    await click(t, 'p35-apad-plan-invalid');
    final invalid = s.professional.audioPadPlan!;
    expect(invalid.appliesApad, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(invalid.errorCode, audio.ApadError.invalidApadSpecCode);
    expect(find.byKey(const Key('p35-apad-error')), findsOneWidget);
  });
}
