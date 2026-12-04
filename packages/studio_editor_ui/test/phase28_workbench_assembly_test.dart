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
  testWidgets('28.05 freeze hold assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p28-hold-title')), findsOneWidget);
    expect(find.byKey(const Key('p27-fade-title')), findsOneWidget);

    await click(t, 'p28-hold-plan');
    expect(s.professional.freezeHoldPresetId, 'tail_hold_1s');
    expect(s.professional.freezeHoldPlan, isNotNull);
    final tail1 = s.professional.freezeHoldPlan!;
    expect(tail1.request.preset.id, 'tail_hold_1s');
    expect(tail1.coreFilter, 'tpad=stop_mode=clone:stop_duration=1');
    expect(tail1.appliedFilter, isTrue);
    expect(tail1.reportOnly, isFalse);
    expect(tail1.ok, isTrue);
    expect(tail1.outputDurationSeconds, closeTo(3.0, 1e-9));
    expect(tail1.filterGraph, isNot(contains('setpts')));
    expect(tail1.filterGraph, isNot(contains('atempo')));
    expect(tail1.filterGraph, isNot(contains('xfade')));
    expect(tail1.filterGraph, isNot(contains('loop')));
    expect(find.byKey(const Key('p28-hold-core')), findsOneWidget);

    await click(t, 'p28-hold-preset-head_hold_0_5s');
    expect(s.professional.freezeHoldPresetId, 'head_hold_0_5s');
    expect(
      s.professional.freezeHoldPlan!.coreFilter,
      'tpad=start_mode=clone:start_duration=0.5',
    );
    expect(
      s.professional.freezeHoldPlan!.outputDurationSeconds,
      closeTo(2.5, 1e-9),
    );

    await click(t, 'p28-hold-preset-tail_hold_2s');
    expect(
      s.professional.freezeHoldPlan!.coreFilter,
      'tpad=stop_mode=clone:stop_duration=2',
    );
    expect(
      s.professional.freezeHoldPlan!.outputDurationSeconds,
      closeTo(4.0, 1e-9),
    );

    await click(t, 'p28-hold-preset-report_only');
    expect(s.professional.freezeHoldPresetId, 'report_only');
    final report = s.professional.freezeHoldPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.coreFilter, isEmpty);
    expect(report.outputDurationSeconds, closeTo(2.0, 1e-9));
  });

  testWidgets('28.05 delivery orientation assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p28-orient-title')), findsOneWidget);
    expect(find.byKey(const Key('p27-wm-title')), findsOneWidget);

    await click(t, 'p28-orient-plan');
    expect(s.professional.deliveryOrientationPresetId, 'rotate_clock_90');
    expect(s.professional.deliveryOrientationPlan, isNotNull);
    expect(s.professional.deliveryOrientationPlan!.ok, isTrue);
    expect(s.professional.deliveryOrientationMissingCode, isNull);
    final clock = s.professional.deliveryOrientationPlan!;
    expect(
      clock.filterGraph,
      '[0:v]transpose=dir=clock,format=yuv420p[vout]',
    );
    expect(clock.appliedOrientation!.outputWidth, 360);
    expect(clock.appliedOrientation!.outputHeight, 640);
    expect(clock.filterGraph, isNot(contains('rotate=')));
    expect(clock.filterGraph, isNot(contains('passthrough=none')));
    expect(find.byKey(const Key('p28-orient-filter')), findsOneWidget);

    await click(t, 'p28-orient-preset-rotate_cclock_90');
    expect(s.professional.deliveryOrientationPresetId, 'rotate_cclock_90');
    expect(
      s.professional.deliveryOrientationPlan!.filterGraph,
      '[0:v]transpose=dir=cclock,format=yuv420p[vout]',
    );

    await click(t, 'p28-orient-preset-rotate_180_via_clock_flip_pair');
    expect(
      s.professional.deliveryOrientationPlan!.filterGraph,
      '[0:v]transpose=dir=clock,transpose=dir=clock,format=yuv420p[vout]',
    );
    expect(
      s.professional.deliveryOrientationPlan!.appliedOrientation!.outputWidth,
      640,
    );
    expect(
      s.professional.deliveryOrientationPlan!.appliedOrientation!.outputHeight,
      360,
    );

    await click(t, 'p28-orient-preset-report_only');
    expect(s.professional.deliveryOrientationPresetId, 'report_only');
    expect(s.professional.deliveryOrientationPlan!.ok, isTrue);
    expect(s.professional.deliveryOrientationPlan!.filterGraph, isEmpty);
    expect(
      s.professional.deliveryOrientationPlan!.appliedOrientation!.kind.id,
      'clock',
    );

    await click(t, 'p28-orient-plan-empty');
    expect(s.professional.deliveryOrientationPlan!.ok, isFalse);
    expect(
      s.professional.deliveryOrientationMissingCode,
      exchange.DeliveryOrientationIssueCode.insufficientOrientationSpec.id,
    );
    expect(s.professional.deliveryOrientationPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p28-orient-missing')), findsOneWidget);
  });

  testWidgets('28.05 sharpen assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p28-sharpen-title')), findsOneWidget);
    expect(find.byKey(const Key('p27-wb-title')), findsOneWidget);

    await click(t, 'p28-sharpen-plan');
    expect(s.professional.sharpenPresetId, 'subtle_luma');
    expect(s.professional.sharpenPlan, isNotNull);
    final subtle = s.professional.sharpenPlan!;
    expect(subtle.ok, isTrue);
    expect(subtle.request.presetId, 'subtle_luma');
    expect(subtle.appliedFilter, isTrue);
    expect(
      subtle.filterGraph,
      'unsharp=lx=5:ly=5:la=0.5:cx=5:cy=5:ca=0.0',
    );
    expect(subtle.filterGraph, isNot(contains('hqdn3d')));
    expect(subtle.filterGraph, isNot(contains('nlmeans')));
    expect(subtle.filterGraph, isNot(contains('eq=')));
    expect(subtle.filterGraph, isNot(contains('colortemperature')));
    expect(subtle.canonicalHash, startsWith('sha256:'));

    await click(t, 'p28-sharpen-preset-standard_luma');
    expect(s.professional.sharpenPresetId, 'standard_luma');
    expect(
      s.professional.sharpenPlan!.filterGraph,
      'unsharp=lx=5:ly=5:la=1.0:cx=5:cy=5:ca=0.0',
    );

    await click(t, 'p28-sharpen-preset-strong_luma');
    expect(
      s.professional.sharpenPlan!.filterGraph,
      'unsharp=lx=5:ly=5:la=1.5:cx=5:cy=5:ca=0.0',
    );

    await click(t, 'p28-sharpen-preset-report_only');
    expect(s.professional.sharpenPresetId, 'report_only');
    final report = s.professional.sharpenPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
  });

  testWidgets('28.05 av delay assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p28-avd-title')), findsOneWidget);
    expect(find.byKey(const Key('p27-afade-title')), findsOneWidget);

    await click(t, 'p28-avd-plan');
    expect(s.professional.avDelayPresetId, 'audio_lag_40ms');
    expect(s.professional.avDelayPlan, isNotNull);
    final lag40 = s.professional.avDelayPlan!;
    expect(lag40.preset.id, audio.AvDelayPresetId.audioLag40ms);
    expect(lag40.appliesDelay, isTrue);
    expect(lag40.isReportOnly, isFalse);
    expect(lag40.expectedOutputDurationSec, closeTo(1.04, 1e-9));
    expect(
      lag40.filterGraph,
      '[0:a]adelay=delays=40.0ms:all=1[avd_out]',
    );
    expect(lag40.filterGraph, isNot(contains('acrossfade')));
    expect(lag40.filterGraph, isNot(contains('afade')));
    expect(lag40.filterGraph, isNot(contains('adeclick')));
    expect(lag40.filterGraph, isNot(contains('adeclip')));
    expect(lag40.filterGraph, isNot(contains('loudnorm')));
    expect(lag40.filterGraph, isNot(contains('highpass')));

    await click(t, 'p28-avd-preset-audio_lag_80ms');
    expect(s.professional.avDelayPresetId, 'audio_lag_80ms');
    expect(
      s.professional.avDelayPlan!.filterGraph,
      '[0:a]adelay=delays=80.0ms:all=1[avd_out]',
    );
    expect(
      s.professional.avDelayPlan!.expectedOutputDurationSec,
      closeTo(1.08, 1e-9),
    );

    await click(t, 'p28-avd-preset-stereo_uniform_20ms');
    expect(
      s.professional.avDelayPlan!.filterGraph,
      '[0:a]adelay=delays=20.0ms:all=1[avd_out]',
    );

    await click(t, 'p28-avd-preset-report_only');
    expect(s.professional.avDelayPresetId, 'report_only');
    final report = s.professional.avDelayPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesDelay, isFalse);
    expect(report.filterGraph, isEmpty);
    expect(
      [for (final w in report.warnings) w.code],
      contains(audio.AvDelayWarning.reportOnlyNoDelayCode),
    );
  });
}
