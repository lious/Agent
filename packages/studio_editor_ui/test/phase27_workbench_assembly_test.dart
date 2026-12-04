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
  testWidgets('27.05 bookend fade assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p27-fade-title')), findsOneWidget);
    expect(find.byKey(const Key('p26-deint-title')), findsOneWidget);

    await click(t, 'p27-fade-plan');
    expect(s.professional.bookendFadePresetId, 'soft_black_inout');
    expect(s.professional.bookendFadePlan, isNotNull);
    final soft = s.professional.bookendFadePlan!;
    expect(soft.request.preset.id, 'soft_black_inout');
    expect(
      soft.coreFilter,
      'fade=t=in:st=0:d=0.5:c=black,fade=t=out:st=1.5:d=0.5:c=black',
    );
    expect(soft.appliedFilter, isTrue);
    expect(soft.reportOnly, isFalse);
    expect(soft.filterGraph, isNot(contains('xfade')));
    expect(soft.filterGraph, isNot(contains('fadeblack')));
    expect(find.byKey(const Key('p27-fade-core')), findsOneWidget);

    await click(t, 'p27-fade-preset-open_from_black');
    expect(s.professional.bookendFadePresetId, 'open_from_black');
    expect(
      s.professional.bookendFadePlan!.coreFilter,
      'fade=t=in:st=0:d=0.5:c=black',
    );

    await click(t, 'p27-fade-preset-close_to_black');
    expect(
      s.professional.bookendFadePlan!.coreFilter,
      'fade=t=out:st=1.5:d=0.5:c=black',
    );

    await click(t, 'p27-fade-preset-report_only');
    expect(s.professional.bookendFadePresetId, 'report_only');
    final report = s.professional.bookendFadePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.coreFilter, isEmpty);
  });

  testWidgets('27.05 delivery watermark assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p27-wm-title')), findsOneWidget);
    expect(find.byKey(const Key('p26-crop-title')), findsOneWidget);

    await click(t, 'p27-wm-plan');
    expect(s.professional.deliveryWatermarkPresetId, 'corner_bug_text');
    expect(s.professional.deliveryWatermarkPlan, isNotNull);
    expect(s.professional.deliveryWatermarkPlan!.ok, isTrue);
    expect(s.professional.deliveryWatermarkMissingCode, isNull);
    final corner = s.professional.deliveryWatermarkPlan!;
    expect(corner.filterGraph, contains('drawtext='));
    expect(corner.filterGraph, isNot(contains('cropdetect')));
    expect(find.byKey(const Key('p27-wm-filter')), findsOneWidget);

    await click(t, 'p27-wm-preset-center_watermark');
    expect(s.professional.deliveryWatermarkPresetId, 'center_watermark');
    expect(
      s.professional.deliveryWatermarkPlan!.filterGraph,
      contains('drawtext='),
    );

    await click(t, 'p27-wm-preset-lower_right_logo');
    expect(s.professional.deliveryWatermarkPresetId, 'lower_right_logo');
    expect(
      s.professional.deliveryWatermarkPlan!.filterGraph,
      contains('overlay='),
    );
    expect(
      s.professional.deliveryWatermarkPlan!.filterGraph,
      contains('wm_logo'),
    );

    await click(t, 'p27-wm-preset-report_only');
    expect(s.professional.deliveryWatermarkPresetId, 'report_only');
    expect(s.professional.deliveryWatermarkPlan!.ok, isTrue);
    expect(s.professional.deliveryWatermarkPlan!.filterGraph, isEmpty);

    await click(t, 'p27-wm-plan-empty');
    expect(s.professional.deliveryWatermarkPlan!.ok, isFalse);
    expect(
      s.professional.deliveryWatermarkMissingCode,
      exchange.DeliveryWatermarkIssueCode.insufficientWatermarkPayload.id,
    );
    expect(s.professional.deliveryWatermarkPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p27-wm-missing')), findsOneWidget);
  });

  testWidgets('27.05 white balance assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p27-wb-title')), findsOneWidget);
    expect(find.byKey(const Key('p26-denoise-title')), findsOneWidget);

    await click(t, 'p27-wb-plan');
    expect(s.professional.whiteBalancePresetId, 'daylight_5600');
    expect(s.professional.whiteBalancePlan, isNotNull);
    final daylight = s.professional.whiteBalancePlan!;
    expect(daylight.ok, isTrue);
    expect(daylight.request.presetId, 'daylight_5600');
    expect(daylight.temperatureKelvin, 5600);
    expect(daylight.appliedFilter, isTrue);
    expect(
      daylight.filterGraph,
      'colortemperature=temperature=5600.0:mix=1.0:pl=0.0',
    );
    expect(daylight.filterGraph, isNot(contains('colorbalance')));
    expect(daylight.filterGraph, isNot(contains('hqdn3d')));
    expect(daylight.canonicalHash, startsWith('sha256:'));

    await click(t, 'p27-wb-preset-tungsten_3200');
    expect(s.professional.whiteBalancePresetId, 'tungsten_3200');
    expect(
      s.professional.whiteBalancePlan!.filterGraph,
      contains('temperature=3200.0'),
    );

    await click(t, 'p27-wb-preset-cloudy_6500');
    expect(
      s.professional.whiteBalancePlan!.filterGraph,
      contains('temperature=6500.0'),
    );

    await click(t, 'p27-wb-preset-report_only');
    expect(s.professional.whiteBalancePresetId, 'report_only');
    final report = s.professional.whiteBalancePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
  });

  testWidgets('27.05 bookend afade assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p27-afade-title')), findsOneWidget);
    expect(find.byKey(const Key('p26-adeclip-title')), findsOneWidget);

    await click(t, 'p27-afade-plan');
    expect(s.professional.bookendAfadePresetId, 'soft_hsin_inout');
    expect(s.professional.bookendAfadePlan, isNotNull);
    final soft = s.professional.bookendAfadePlan!;
    expect(soft.preset.id, audio.BookendAfadePresetId.softHsinInout);
    expect(soft.appliesFade, isTrue);
    expect(soft.isReportOnly, isFalse);
    expect(soft.expectedOutputDurationSec, closeTo(3.0, 1e-9));
    expect(soft.filterGraph, contains('afade='));
    expect(soft.filterGraph, contains('curve=hsin'));
    expect(soft.filterGraph, isNot(contains('acrossfade')));
    expect(soft.filterGraph, isNot(contains('adeclip')));
    expect(soft.filterGraph, isNot(contains('adeclick')));
    expect(soft.filterGraph, isNot(contains('loudnorm')));
    expect(soft.filterGraph, isNot(contains('limiter')));
    expect(soft.filterGraph, isNot(contains('adelay')));

    await click(t, 'p27-afade-preset-linear_tri_inout');
    expect(s.professional.bookendAfadePresetId, 'linear_tri_inout');
    expect(s.professional.bookendAfadePlan!.filterGraph, contains('curve=tri'));

    await click(t, 'p27-afade-preset-music_exp_out');
    expect(s.professional.bookendAfadePlan!.filterGraph, contains('curve=exp'));
    expect(
      s.professional.bookendAfadePlan!.filterGraph,
      isNot(contains('type=in')),
    );

    await click(t, 'p27-afade-preset-report_only');
    expect(s.professional.bookendAfadePresetId, 'report_only');
    final report = s.professional.bookendAfadePlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesFade, isFalse);
    expect(report.filterGraph, isEmpty);
    expect(
      [for (final w in report.warnings) w.code],
      contains(audio.BookendAfadeWarning.reportOnlyNoFadeCode),
    );
  });
}
