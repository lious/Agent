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

const _phase9to30Keys = <String>[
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
];

void main() {
  testWidgets('31.05 keystone perspective assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p31-keystone-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-expand-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-deskew-title')), findsOneWidget);

    await click(t, 'p31-keystone-plan');
    expect(s.professional.keystonePerspectivePresetId, 'keystone_mild');
    expect(s.professional.keystonePerspectivePlan, isNotNull);
    final mild = s.professional.keystonePerspectivePlan!;
    expect(mild.request.preset.id, 'keystone_mild');
    expect(
      mild.coreFilter,
      'perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:'
      'interpolation=linear:sense=source:eval=init',
    );
    expect(mild.filterGraph, '${mild.coreFilter},format=yuv420p');
    expect(mild.appliedFilter, isTrue);
    expect(mild.reportOnly, isFalse);
    expect(mild.ok, isTrue);
    expect(mild.outputWidth, 640);
    expect(mild.outputHeight, 360);
    expect(mild.filterGraph, isNot(contains('rotate')));
    expect(mild.filterGraph, isNot(contains('transpose')));
    expect(mild.filterGraph, isNot(contains('lenscorrection')));
    expect(mild.filterGraph, isNot(contains('W-1')));
    expect(mild.coreFilter, isNot(contains('639')));
    expect(find.byKey(const Key('p31-keystone-core')), findsOneWidget);
    expectIsolatedFrom(
      s.professional.data,
      'keystonePerspective',
      _phase9to30Keys,
    );

    await click(t, 'p31-keystone-preset-keystone_medium');
    expect(s.professional.keystonePerspectivePresetId, 'keystone_medium');
    expect(
      s.professional.keystonePerspectivePlan!.coreFilter,
      'perspective=x0=0:y0=0:x1=640:y1=0:x2=40:y2=360:x3=600:y3=360:'
      'interpolation=linear:sense=source:eval=init',
    );

    await click(t, 'p31-keystone-preset-keystone_strong');
    expect(
      s.professional.keystonePerspectivePlan!.coreFilter,
      'perspective=x0=16:y0=0:x1=624:y1=0:x2=64:y2=360:x3=576:y3=360:'
      'interpolation=linear:sense=source:eval=init',
    );

    await click(t, 'p31-keystone-preset-report_only');
    expect(
      s.professional.keystonePerspectivePresetId,
      motion.keystonePerspectiveReportOnlyId,
    );
    final report = s.professional.keystonePerspectivePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.ok, isTrue);
    expect(report.coreFilter, isEmpty);
    expect(report.filterGraph, isEmpty);
    expect(report.filterGraph, isNot(contains('perspective')));

    await click(t, 'p31-keystone-preset-keystone_mild');
    await click(t, 'p31-keystone-plan-empty');
    final empty = s.professional.keystonePerspectivePlan!;
    expect(empty.ok, isFalse);
    expect(empty.appliedFilter, isFalse);
    expect(empty.coreFilter, isEmpty);
    expect(empty.filterGraph, isEmpty);
    expect(
      empty.errorCode,
      motion.KeystonePerspectiveErrorCode.insufficientKeystoneSpec,
    );
    expect(find.byKey(const Key('p31-keystone-error')), findsOneWidget);

    await click(t, 'p31-keystone-plan-invalid');
    final invalid = s.professional.keystonePerspectivePlan!;
    expect(invalid.ok, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(
      invalid.errorCode,
      motion.KeystonePerspectiveErrorCode.invalidKeystoneSpec,
    );
  });

  testWidgets('31.05 delivery delogo assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p31-delogo-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-photosens-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-flip-title')), findsOneWidget);

    await click(t, 'p31-delogo-plan');
    expect(s.professional.deliveryDelogoPresetId, 'delogo_exact');
    expect(s.professional.deliveryDelogoPlan, isNotNull);
    expect(s.professional.deliveryDelogoPlan!.ok, isTrue);
    expect(s.professional.deliveryDelogoMissingCode, isNull);
    final exact = s.professional.deliveryDelogoPlan!;
    expect(
      exact.filterGraph,
      '[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]',
    );
    expect(exact.filterGraph, isNot(contains('show=1')));
    expect(exact.filterGraph, isNot(contains('enable=')));
    expect(exact.filterGraph, isNot(contains('x=-1')));
    expect(exact.filterGraph, isNot(contains('cover_rect')));
    expect(exact.filterGraph, isNot(contains('boxblur')));
    expect(exact.filterGraph, isNot(contains('geq')));
    expect(exact.filterGraph, isNot(contains('drawbox')));
    expect(exact.filterGraph, isNot(contains('fillborders')));
    expect(find.byKey(const Key('p31-delogo-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'deliveryDelogo', [
      ..._phase9to30Keys,
      'keystonePerspective',
      'colorspaceMatrix',
      'mainsHumNotch',
    ]);

    await click(t, 'p31-delogo-preset-delogo_padded_2');
    expect(s.professional.deliveryDelogoPresetId, 'delogo_padded_2');
    expect(
      s.professional.deliveryDelogoPlan!.filterGraph,
      '[0:v]delogo=x=18:y=18:w=44:h=28,format=yuv420p[vout]',
    );

    await click(t, 'p31-delogo-preset-delogo_padded_4');
    expect(
      s.professional.deliveryDelogoPlan!.filterGraph,
      '[0:v]delogo=x=16:y=16:w=48:h=32,format=yuv420p[vout]',
    );

    await click(t, 'p31-delogo-preset-report_only');
    expect(s.professional.deliveryDelogoPresetId, 'report_only');
    expect(s.professional.deliveryDelogoPlan!.ok, isTrue);
    expect(s.professional.deliveryDelogoPlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryDelogoPlan!.filterGraph,
      isNot(contains('delogo')),
    );

    await click(t, 'p31-delogo-plan-empty');
    expect(s.professional.deliveryDelogoPlan!.ok, isFalse);
    expect(
      s.professional.deliveryDelogoMissingCode,
      exchange.DeliveryDelogoIssueCode.insufficientDelogoSpec.id,
    );
    expect(s.professional.deliveryDelogoPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p31-delogo-missing')), findsOneWidget);

    await click(t, 'p31-delogo-plan-invalid');
    expect(s.professional.deliveryDelogoPlan!.ok, isFalse);
    expect(
      s.professional.deliveryDelogoMissingCode,
      exchange.DeliveryDelogoIssueCode.insufficientDelogoSpec.id,
    );
    expect(s.professional.deliveryDelogoPlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryDelogoPlan!.filterGraph,
      isNot(contains('x=-1')),
    );
  });

  testWidgets('31.05 colorspace matrix assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p31-colorspace-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-deblock-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-deband-title')), findsOneWidget);

    await click(t, 'p31-colorspace-plan');
    expect(s.professional.colorspaceMatrixPresetId, 'matrix_601_525_to_709');
    expect(s.professional.colorspaceMatrixPlan, isNotNull);
    final to709 = s.professional.colorspaceMatrixPlan!;
    expect(to709.ok, isTrue);
    expect(to709.appliedFilter, isTrue);
    expect(to709.filterGraph, color.colorspaceMatrix601525To709Graph);
    expect(to709.filterGraph, isNot(contains('colormatrix')));
    expect(to709.filterGraph, isNot(contains('zscale')));
    expect(to709.filterGraph, isNot(contains('tonemap')));
    expect(to709.filterGraph, isNot(contains('bt470bg')));
    expect(to709.filterGraph, isNot(contains('enable=')));
    expect(find.byKey(const Key('p31-colorspace-filter')), findsOneWidget);
    expectIsolatedFrom(
      s.professional.data,
      'colorspaceMatrix',
      _phase9to30Keys,
    );

    await click(t, 'p31-colorspace-preset-matrix_601_625_to_709');
    expect(s.professional.colorspaceMatrixPresetId, 'matrix_601_625_to_709');
    expect(
      s.professional.colorspaceMatrixPlan!.filterGraph,
      color.colorspaceMatrix601625To709Graph,
    );
    expect(
      s.professional.colorspaceMatrixPlan!.filterGraph,
      isNot(contains('bt470bg')),
    );

    await click(t, 'p31-colorspace-preset-matrix_709_to_601_525');
    expect(
      s.professional.colorspaceMatrixPlan!.filterGraph,
      color.colorspaceMatrix709To601525Graph,
    );

    await click(t, 'p31-colorspace-preset-report_only');
    expect(s.professional.colorspaceMatrixPresetId, 'report_only');
    expect(s.professional.colorspaceMatrixPlan!.ok, isTrue);
    expect(s.professional.colorspaceMatrixPlan!.reportOnly, isTrue);
    expect(s.professional.colorspaceMatrixPlan!.filterGraph, isEmpty);
    expect(
      s.professional.colorspaceMatrixPlan!.filterGraph,
      isNot(contains('colorspace')),
    );

    await click(t, 'p31-colorspace-plan-empty');
    expect(s.professional.colorspaceMatrixPlan!.ok, isFalse);
    expect(
      s.professional.colorspaceMatrixMissingCode,
      color.insufficientColorspaceSpec,
    );
    expect(s.professional.colorspaceMatrixPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p31-colorspace-missing')), findsOneWidget);
  });

  testWidgets('31.05 mains hum notch assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p31-hum-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-hiss-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p31-hum-plan');
    expect(s.professional.mainsHumNotchPresetId, 'hum_notch_50');
    expect(s.professional.mainsHumNotchPlan, isNotNull);
    final notch50 = s.professional.mainsHumNotchPlan!;
    expect(notch50.preset.id, audio.MainsHumNotchPresetId.humNotch50);
    expect(notch50.appliesBandreject, isTrue);
    expect(notch50.isReportOnly, isFalse);
    expect(notch50.expectedOutputDurationSec, closeTo(3.0, 1e-9));
    expect(
      notch50.filterGraph,
      '[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
    );
    expect(notch50.filterGraph, isNot(contains('f=3000')));
    expect(notch50.filterGraph, isNot(contains('rhp_out')));
    expect(notch50.filterGraph, isNot(contains('hlp_out')));
    expect(notch50.filterGraph, isNot(contains('highpass')));
    expect(notch50.filterGraph, isNot(contains('lowpass')));
    expect(notch50.filterGraph, isNot(contains('outdoor_wind_rumble')));
    expect(find.byKey(const Key('p31-hum-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'mainsHumNotch', [
      ..._phase9to30Keys,
      'keystonePerspective',
      'deliveryDelogo',
      'colorspaceMatrix',
    ]);

    await click(t, 'p31-hum-preset-hum_notch_60');
    expect(s.professional.mainsHumNotchPresetId, 'hum_notch_60');
    expect(
      s.professional.mainsHumNotchPlan!.filterGraph,
      '[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
    );

    await click(t, 'p31-hum-preset-hum_notch_50_harmonics');
    expect(
      s.professional.mainsHumNotchPlan!.filterGraph,
      '[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0,'
      'bandreject=f=150.0:width_type=q:width=5.0:mix=1.0,'
      'bandreject=f=250.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
    );

    await click(t, 'p31-hum-preset-hum_notch_60_harmonics');
    expect(
      s.professional.mainsHumNotchPlan!.filterGraph,
      '[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0,'
      'bandreject=f=180.0:width_type=q:width=5.0:mix=1.0,'
      'bandreject=f=300.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
    );

    await click(t, 'p31-hum-preset-report_only');
    expect(s.professional.mainsHumNotchPresetId, 'report_only');
    final report = s.professional.mainsHumNotchPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesBandreject, isFalse);
    expect(report.filterGraph, isEmpty);
    expect([
      for (final w in report.warnings) w.code,
    ], contains(audio.MainsHumNotchWarning.reportOnlyNoFilterCode));

    await click(t, 'p31-hum-preset-hum_notch_50');
    await click(t, 'p31-hum-plan-invalid');
    final invalid = s.professional.mainsHumNotchPlan!;
    expect(invalid.appliesBandreject, isFalse);
    expect(invalid.filterGraph, isEmpty);
    expect(
      invalid.errorCode,
      audio.MainsHumNotchError.invalidMainsFrequencyCode,
    );
    expect(find.byKey(const Key('p31-hum-error')), findsOneWidget);
  });
}
