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
  testWidgets('29.05 deskew rotate assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p29-deskew-title')), findsOneWidget);
    expect(find.byKey(const Key('p28-hold-title')), findsOneWidget);

    await click(t, 'p29-deskew-plan');
    expect(s.professional.deskewRotatePresetId, 'deskew_ccw_1deg');
    expect(s.professional.deskewRotatePlan, isNotNull);
    final ccw1 = s.professional.deskewRotatePlan!;
    expect(ccw1.request.preset.id, 'deskew_ccw_1deg');
    expect(
      ccw1.coreFilter,
      'rotate=a=PI*-1/180:ow=iw:oh=ih:c=black:bilinear=1',
    );
    expect(ccw1.appliedAngleDegrees, 1.0);
    expect(ccw1.appliedFilter, isTrue);
    expect(ccw1.reportOnly, isFalse);
    expect(ccw1.ok, isTrue);
    expect(ccw1.filterGraph, isNot(contains('transpose')));
    expect(ccw1.filterGraph, isNot(contains('hflip')));
    expect(ccw1.filterGraph, isNot(contains('vflip')));
    expect(find.byKey(const Key('p29-deskew-core')), findsOneWidget);

    await click(t, 'p29-deskew-preset-deskew_cw_1deg');
    expect(s.professional.deskewRotatePresetId, 'deskew_cw_1deg');
    expect(
      s.professional.deskewRotatePlan!.coreFilter,
      'rotate=a=PI*1/180:ow=iw:oh=ih:c=black:bilinear=1',
    );
    expect(s.professional.deskewRotatePlan!.appliedAngleDegrees, -1.0);

    await click(t, 'p29-deskew-preset-deskew_ccw_2deg');
    expect(
      s.professional.deskewRotatePlan!.coreFilter,
      'rotate=a=PI*-2/180:ow=iw:oh=ih:c=black:bilinear=1',
    );
    expect(s.professional.deskewRotatePlan!.appliedAngleDegrees, 2.0);

    await click(t, 'p29-deskew-preset-report_only');
    expect(s.professional.deskewRotatePresetId, 'report_only');
    final report = s.professional.deskewRotatePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.coreFilter, isEmpty);
  });

  testWidgets('29.05 delivery flip assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p29-flip-title')), findsOneWidget);
    expect(find.byKey(const Key('p28-orient-title')), findsOneWidget);

    await click(t, 'p29-flip-plan');
    expect(s.professional.deliveryFlipPresetId, 'mirror_horizontal');
    expect(s.professional.deliveryFlipPlan, isNotNull);
    expect(s.professional.deliveryFlipPlan!.ok, isTrue);
    expect(s.professional.deliveryFlipMissingCode, isNull);
    final horizontal = s.professional.deliveryFlipPlan!;
    expect(horizontal.filterGraph, '[0:v]hflip,format=yuv420p[vout]');
    expect(horizontal.appliedFlip!.outputWidth, 640);
    expect(horizontal.appliedFlip!.outputHeight, 360);
    expect(horizontal.filterGraph, isNot(contains('transpose')));
    expect(horizontal.filterGraph, isNot(contains('rotate=')));
    expect(horizontal.filterGraph, isNot(contains('enable=')));
    expect(find.byKey(const Key('p29-flip-filter')), findsOneWidget);

    await click(t, 'p29-flip-preset-mirror_vertical');
    expect(s.professional.deliveryFlipPresetId, 'mirror_vertical');
    expect(
      s.professional.deliveryFlipPlan!.filterGraph,
      '[0:v]vflip,format=yuv420p[vout]',
    );

    await click(t, 'p29-flip-preset-mirror_both');
    expect(
      s.professional.deliveryFlipPlan!.filterGraph,
      '[0:v]hflip,vflip,format=yuv420p[vout]',
    );
    expect(s.professional.deliveryFlipPlan!.appliedFlip!.outputWidth, 640);
    expect(s.professional.deliveryFlipPlan!.appliedFlip!.outputHeight, 360);

    await click(t, 'p29-flip-preset-report_only');
    expect(s.professional.deliveryFlipPresetId, 'report_only');
    expect(s.professional.deliveryFlipPlan!.ok, isTrue);
    expect(s.professional.deliveryFlipPlan!.filterGraph, isEmpty);
    expect(s.professional.deliveryFlipPlan!.appliedFlip!.kind.id, 'horizontal');

    await click(t, 'p29-flip-plan-empty');
    expect(s.professional.deliveryFlipPlan!.ok, isFalse);
    expect(
      s.professional.deliveryFlipMissingCode,
      exchange.DeliveryFlipIssueCode.insufficientFlipSpec.id,
    );
    expect(s.professional.deliveryFlipPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p29-flip-missing')), findsOneWidget);
  });

  testWidgets('29.05 deband assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p29-deband-title')), findsOneWidget);
    expect(find.byKey(const Key('p28-sharpen-title')), findsOneWidget);

    await click(t, 'p29-deband-plan');
    expect(s.professional.debandPresetId, 'subtle_deband');
    expect(s.professional.debandPlan, isNotNull);
    final subtle = s.professional.debandPlan!;
    expect(subtle.ok, isTrue);
    expect(subtle.request.presetId, 'subtle_deband');
    expect(subtle.appliedFilter, isTrue);
    expect(
      subtle.filterGraph,
      'deband=1thr=0.02:2thr=0.02:3thr=0.02:4thr=0.02:range=16:blur=1:coupling=0',
    );
    expect(subtle.filterGraph, isNot(contains('hqdn3d')));
    expect(subtle.filterGraph, isNot(contains('nlmeans')));
    expect(subtle.filterGraph, isNot(contains('unsharp')));
    expect(subtle.filterGraph, isNot(contains('direction')));
    expect(subtle.canonicalHash, startsWith('sha256:'));

    await click(t, 'p29-deband-preset-medium_deband');
    expect(s.professional.debandPresetId, 'medium_deband');
    expect(
      s.professional.debandPlan!.filterGraph,
      'deband=1thr=0.04:2thr=0.04:3thr=0.04:4thr=0.04:range=24:blur=1:coupling=0',
    );

    await click(t, 'p29-deband-preset-strong_deband');
    expect(
      s.professional.debandPlan!.filterGraph,
      'deband=1thr=0.08:2thr=0.08:3thr=0.08:4thr=0.08:range=32:blur=1:coupling=0',
    );

    await click(t, 'p29-deband-preset-report_only');
    expect(s.professional.debandPresetId, 'report_only');
    final report = s.professional.debandPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
  });

  testWidgets('29.05 rumble highpass assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p28-avd-title')), findsOneWidget);
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);

    await click(t, 'p29-rumble-plan');
    expect(s.professional.rumbleHighpassPresetId, 'rumble_cut_40');
    expect(s.professional.rumbleHighpassPlan, isNotNull);
    final cut40 = s.professional.rumbleHighpassPlan!;
    expect(cut40.preset.id, audio.RumbleHighpassPresetId.rumbleCut40);
    expect(cut40.appliesHighpass, isTrue);
    expect(cut40.isReportOnly, isFalse);
    expect(cut40.expectedOutputDurationSec, closeTo(3.0, 1e-9));
    expect(cut40.filterGraph, '[0:a]highpass=f=40.0:poles=2:mix=1.0[rhp_out]');
    expect(cut40.filterGraph, isNot(contains('afftdn')));
    expect(cut40.filterGraph, isNot(contains('adeclick')));
    expect(cut40.filterGraph, isNot(contains('adeclip')));
    expect(cut40.filterGraph, isNot(contains('adelay')));
    expect(cut40.filterGraph, isNot(contains('loudnorm')));
    expect(cut40.filterGraph, isNot(contains('f=3000')));
    expect(cut40.filterGraph, isNot(contains('outdoor_wind_rumble')));

    await click(t, 'p29-rumble-preset-rumble_cut_80');
    expect(s.professional.rumbleHighpassPresetId, 'rumble_cut_80');
    expect(
      s.professional.rumbleHighpassPlan!.filterGraph,
      '[0:a]highpass=f=80.0:poles=2:mix=1.0[rhp_out]',
    );

    await click(t, 'p29-rumble-preset-rumble_cut_120');
    expect(
      s.professional.rumbleHighpassPlan!.filterGraph,
      '[0:a]highpass=f=120.0:poles=2:mix=1.0[rhp_out]',
    );

    await click(t, 'p29-rumble-preset-report_only');
    expect(s.professional.rumbleHighpassPresetId, 'report_only');
    final report = s.professional.rumbleHighpassPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesHighpass, isFalse);
    expect(report.filterGraph, isEmpty);
    expect([
      for (final w in report.warnings) w.code,
    ], contains(audio.RumbleHighpassWarning.reportOnlyNoFilterCode));
  });
}
