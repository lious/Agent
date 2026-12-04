import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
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

void main() {
  testWidgets('30.05 expand rotate assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p30-expand-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-deskew-title')), findsOneWidget);

    await click(t, 'p30-expand-plan');
    expect(s.professional.expandRotatePresetId, 'expand_ccw_30deg');
    expect(s.professional.expandRotatePlan, isNotNull);
    final ccw30 = s.professional.expandRotatePlan!;
    expect(ccw30.request.preset.id, 'expand_ccw_30deg');
    expect(
      ccw30.coreFilter,
      'rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1',
    );
    expect(ccw30.appliedAngleDegrees, 30.0);
    expect(ccw30.outputWidth, 736);
    expect(ccw30.outputHeight, 632);
    expect(ccw30.appliedFilter, isTrue);
    expect(ccw30.reportOnly, isFalse);
    expect(ccw30.ok, isTrue);
    expect(ccw30.filterGraph, isNot(contains('rotw')));
    expect(ccw30.filterGraph, isNot(contains('roth')));
    expect(ccw30.filterGraph, isNot(contains('hypot')));
    expect(ccw30.coreFilter, isNot(contains('ow=iw')));
    expect(ccw30.filterGraph, isNot(contains('transpose')));
    expect(ccw30.filterGraph, isNot(contains('hflip')));
    expect(ccw30.filterGraph, isNot(contains('vflip')));
    expect(find.byKey(const Key('p30-expand-core')), findsOneWidget);

    await click(t, 'p30-expand-preset-expand_cw_30deg');
    expect(s.professional.expandRotatePresetId, 'expand_cw_30deg');
    expect(
      s.professional.expandRotatePlan!.coreFilter,
      'rotate=a=PI*30/180:ow=736:oh=632:c=black:bilinear=1',
    );
    expect(s.professional.expandRotatePlan!.appliedAngleDegrees, -30.0);

    await click(t, 'p30-expand-preset-expand_ccw_45deg');
    expect(
      s.professional.expandRotatePlan!.coreFilter,
      'rotate=a=PI*-45/180:ow=708:oh=708:c=black:bilinear=1',
    );
    expect(s.professional.expandRotatePlan!.appliedAngleDegrees, 45.0);
    expect(s.professional.expandRotatePlan!.outputWidth, 708);
    expect(s.professional.expandRotatePlan!.outputHeight, 708);

    await click(t, 'p30-expand-preset-report_only');
    expect(
      s.professional.expandRotatePresetId,
      motion.expandRotateReportOnlyId,
    );
    final report = s.professional.expandRotatePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.coreFilter, isEmpty);
    expect(report.filterGraph, isEmpty);

    await click(t, 'p30-expand-preset-expand_ccw_30deg');
    await click(t, 'p30-expand-plan-zero');
    final zero = s.professional.expandRotatePlan!;
    expect(zero.ok, isTrue);
    expect(zero.appliedFilter, isFalse);
    expect(zero.coreFilter, isEmpty);
    expect(zero.filterGraph, isEmpty);
    expect(zero.outputWidth, 640);
    expect(zero.outputHeight, 360);
    expect(zero.appliedAngleDegrees, 0.0);
    expect([
      for (final w in zero.warnings) w.code,
    ], contains(motion.ExpandRotateWarningCode.zeroAngleEmpty));
    expect(find.byKey(const Key('p30-expand-warnings')), findsOneWidget);

    await click(t, 'p30-expand-plan-90');
    final right = s.professional.expandRotatePlan!;
    expect(right.ok, isFalse);
    expect(right.appliedFilter, isFalse);
    expect(right.coreFilter, isEmpty);
    expect(right.filterGraph, isEmpty);
    expect(right.outputWidth, 640);
    expect(right.outputHeight, 360);
    expect(
      right.errorCode,
      motion.ExpandRotateErrorCode.rightAngleUseOrientationOrFlip,
    );
    expect(find.byKey(const Key('p30-expand-error')), findsOneWidget);
  });

  testWidgets('30.05 delivery photosensitivity assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p30-photosens-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-flip-title')), findsOneWidget);

    await click(t, 'p30-photosens-plan');
    expect(
      s.professional.deliveryPhotosensitivityPresetId,
      'photosens_standard',
    );
    expect(s.professional.deliveryPhotosensitivityPlan, isNotNull);
    expect(s.professional.deliveryPhotosensitivityPlan!.ok, isTrue);
    expect(s.professional.deliveryPhotosensitivityMissingCode, isNull);
    final standard = s.professional.deliveryPhotosensitivityPlan!;
    expect(
      standard.filterGraph,
      '[0:v]photosensitivity=frames=30:threshold=1.0:skip=1,format=yuv420p[vout]',
    );
    expect(standard.filterGraph, isNot(contains('bypass=1')));
    expect(standard.filterGraph, isNot(contains('deflicker')));
    expect(standard.filterGraph, isNot(contains('tblend')));
    expect(standard.filterGraph, isNot(contains('tmix')));
    expect(standard.filterGraph, isNot(contains('hqdn3d')));
    expect(standard.filterGraph, isNot(contains('enable=')));
    expect(find.byKey(const Key('p30-photosens-filter')), findsOneWidget);

    await click(t, 'p30-photosens-preset-photosens_strict');
    expect(s.professional.deliveryPhotosensitivityPresetId, 'photosens_strict');
    expect(
      s.professional.deliveryPhotosensitivityPlan!.filterGraph,
      '[0:v]photosensitivity=frames=30:threshold=0.5:skip=1,format=yuv420p[vout]',
    );

    await click(t, 'p30-photosens-preset-photosens_mild');
    expect(
      s.professional.deliveryPhotosensitivityPlan!.filterGraph,
      '[0:v]photosensitivity=frames=30:threshold=2.0:skip=1,format=yuv420p[vout]',
    );

    await click(t, 'p30-photosens-preset-report_only');
    expect(s.professional.deliveryPhotosensitivityPresetId, 'report_only');
    expect(s.professional.deliveryPhotosensitivityPlan!.ok, isTrue);
    expect(s.professional.deliveryPhotosensitivityPlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryPhotosensitivityPlan!.filterGraph,
      isNot(contains('bypass=1')),
    );

    await click(t, 'p30-photosens-plan-empty');
    expect(s.professional.deliveryPhotosensitivityPlan!.ok, isFalse);
    expect(
      s.professional.deliveryPhotosensitivityMissingCode,
      exchange
          .DeliveryPhotosensitivityIssueCode
          .insufficientPhotosensitivitySpec
          .id,
    );
    expect(s.professional.deliveryPhotosensitivityPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p30-photosens-missing')), findsOneWidget);
  });

  testWidgets('30.05 deblock assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p30-deblock-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-deband-title')), findsOneWidget);

    await click(t, 'p30-deblock-plan');
    expect(s.professional.deblockPresetId, 'subtle_deblock');
    expect(s.professional.deblockPlan, isNotNull);
    final subtle = s.professional.deblockPlan!;
    expect(subtle.ok, isTrue);
    expect(subtle.presetId, 'subtle_deblock');
    expect(subtle.appliedFilter, isTrue);
    expect(
      subtle.filterGraph,
      'deblock=filter=weak:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05',
    );
    expect(subtle.filterGraph, isNot(contains('deband')));
    expect(subtle.filterGraph, isNot(contains('hqdn3d')));
    expect(subtle.filterGraph, isNot(contains('nlmeans')));
    expect(subtle.filterGraph, isNot(contains('unsharp')));
    expect(subtle.filterGraph, isNot(contains('eq')));
    expect(subtle.canonicalHash, startsWith('sha256:'));

    await click(t, 'p30-deblock-preset-medium_deblock');
    expect(s.professional.deblockPresetId, 'medium_deblock');
    expect(
      s.professional.deblockPlan!.filterGraph,
      'deblock=filter=strong:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05',
    );

    await click(t, 'p30-deblock-preset-strong_deblock');
    expect(
      s.professional.deblockPlan!.filterGraph,
      'deblock=filter=strong:block=8:alpha=0.15:beta=0.08:gamma=0.08:delta=0.08',
    );

    await click(t, 'p30-deblock-preset-report_only');
    expect(s.professional.deblockPresetId, 'report_only');
    final report = s.professional.deblockPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
  });

  testWidgets('30.05 hiss lowpass assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p30-hiss-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p30-hiss-plan');
    expect(s.professional.hissLowpassPresetId, 'hiss_cut_8k');
    expect(s.professional.hissLowpassPlan, isNotNull);
    final cut8k = s.professional.hissLowpassPlan!;
    expect(cut8k.preset.id, audio.HissLowpassPresetId.hissCut8k);
    expect(cut8k.appliesLowpass, isTrue);
    expect(cut8k.isReportOnly, isFalse);
    expect(cut8k.expectedOutputDurationSec, closeTo(3.0, 1e-9));
    expect(cut8k.filterGraph, '[0:a]lowpass=f=8000.0:poles=2:mix=1.0[hlp_out]');
    expect(cut8k.filterGraph, isNot(contains('f=500')));
    expect(cut8k.filterGraph, isNot(contains('highpass')));
    expect(cut8k.filterGraph, isNot(contains('afftdn')));
    expect(cut8k.filterGraph, isNot(contains('adeclick')));
    expect(cut8k.filterGraph, isNot(contains('adeclip')));
    expect(cut8k.filterGraph, isNot(contains('loudnorm')));
    expect(cut8k.filterGraph, isNot(contains('outdoor_wind_rumble')));

    await click(t, 'p30-hiss-preset-hiss_cut_10k');
    expect(s.professional.hissLowpassPresetId, 'hiss_cut_10k');
    expect(
      s.professional.hissLowpassPlan!.filterGraph,
      '[0:a]lowpass=f=10000.0:poles=2:mix=1.0[hlp_out]',
    );

    await click(t, 'p30-hiss-preset-hiss_cut_12k');
    expect(
      s.professional.hissLowpassPlan!.filterGraph,
      '[0:a]lowpass=f=12000.0:poles=2:mix=1.0[hlp_out]',
    );

    await click(t, 'p30-hiss-preset-report_only');
    expect(s.professional.hissLowpassPresetId, 'report_only');
    final report = s.professional.hissLowpassPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesLowpass, isFalse);
    expect(report.filterGraph, isEmpty);
    expect([
      for (final w in report.warnings) w.code,
    ], contains(audio.HissLowpassWarning.reportOnlyNoFilterCode));
  });
}
