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
  testWidgets('26.05 deinterlace assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p26-deint-title')), findsOneWidget);
    expect(find.byKey(const Key('p25-fit-title')), findsOneWidget);

    await click(t, 'p26-deint-plan');
    expect(s.professional.deinterlacePresetId, 'broadcast_tff');
    expect(s.professional.deinterlacePlan, isNotNull);
    final tff = s.professional.deinterlacePlan!;
    expect(tff.request.preset.id, 'broadcast_tff');
    expect(tff.coreFilter, 'bwdif=mode=send_frame:parity=tff:deint=all');
    expect(tff.appliedFilter, isTrue);
    expect(tff.reportOnly, isFalse);
    expect(tff.filterGraph, isNot(contains('hqdn3d')));
    expect(tff.filterGraph, isNot(contains('boxblur')));
    expect(find.byKey(const Key('p26-deint-core')), findsOneWidget);

    await click(t, 'p26-deint-preset-broadcast_bff');
    expect(s.professional.deinterlacePresetId, 'broadcast_bff');
    expect(
      s.professional.deinterlacePlan!.coreFilter,
      'bwdif=mode=send_frame:parity=bff:deint=all',
    );

    await click(t, 'p26-deint-preset-archival_yadif');
    expect(
      s.professional.deinterlacePlan!.coreFilter,
      'yadif=mode=send_frame:parity=auto:deint=all',
    );

    await click(t, 'p26-deint-preset-report_only');
    expect(s.professional.deinterlacePresetId, 'report_only');
    final report = s.professional.deinterlacePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.coreFilter, isEmpty);
  });

  testWidgets('26.05 letterbox crop assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p26-crop-title')), findsOneWidget);
    expect(find.byKey(const Key('p25-privacy-title')), findsOneWidget);

    await click(t, 'p26-crop-plan');
    expect(s.professional.letterboxCropPresetId, 'cinema_letterbox_unwrap');
    expect(s.professional.letterboxCropPlan, isNotNull);
    expect(s.professional.letterboxCropPlan!.ok, isTrue);
    expect(s.professional.letterboxCropMissingCode, isNull);
    final cinema = s.professional.letterboxCropPlan!;
    expect(cinema.appliedCrop!.width, 640);
    expect(cinema.appliedCrop!.height, 270);
    expect(cinema.filterGraph, contains('crop='));
    expect(cinema.filterGraph, isNot(contains('cropdetect')));
    expect(find.byKey(const Key('p26-crop-size')), findsOneWidget);

    await click(t, 'p26-crop-preset-pillarbox_unwrap');
    expect(s.professional.letterboxCropPresetId, 'pillarbox_unwrap');
    expect(s.professional.letterboxCropPlan!.appliedCrop!.width, 480);
    expect(s.professional.letterboxCropPlan!.appliedCrop!.height, 360);

    await click(t, 'p26-crop-preset-square_matte_unwrap');
    expect(s.professional.letterboxCropPlan!.appliedCrop!.width, 360);
    expect(s.professional.letterboxCropPlan!.appliedCrop!.height, 360);

    await click(t, 'p26-crop-preset-report_only');
    expect(s.professional.letterboxCropPresetId, 'report_only');
    expect(s.professional.letterboxCropPlan!.ok, isTrue);
    expect(s.professional.letterboxCropPlan!.filterGraph, isEmpty);

    await click(t, 'p26-crop-plan-empty');
    expect(s.professional.letterboxCropPlan!.ok, isFalse);
    expect(
      s.professional.letterboxCropMissingCode,
      exchange.LetterboxCropIssueCode.insufficientCropGeometry.id,
    );
    expect(s.professional.letterboxCropPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p26-crop-missing')), findsOneWidget);
  });

  testWidgets('26.05 video denoise assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p26-denoise-title')), findsOneWidget);
    expect(find.byKey(const Key('p25-deflicker-title')), findsOneWidget);

    await click(t, 'p26-denoise-plan');
    expect(s.professional.denoisePresetId, 'interview_light');
    expect(s.professional.denoisePlan, isNotNull);
    final light = s.professional.denoisePlan!;
    expect(light.ok, isTrue);
    expect(light.request.presetId, 'interview_light');
    expect(light.filterKind.id, 'hqdn3d');
    expect(light.appliedFilter, isTrue);
    expect(light.filterGraph, startsWith('hqdn3d='));
    expect(light.filterGraph, isNot(contains('deflicker')));
    expect(light.filterGraph, isNot(contains('avgblur')));
    expect(light.filterGraph, isNot(contains('boxblur')));
    expect(light.canonicalHash, startsWith('sha256:'));

    await click(t, 'p26-denoise-preset-run_and_gun');
    expect(s.professional.denoisePresetId, 'run_and_gun');
    expect(s.professional.denoisePlan!.filterGraph, contains('luma_tmp='));

    await click(t, 'p26-denoise-preset-archival_nlmeans');
    expect(s.professional.denoisePlan!.filterKind.id, 'nlmeans');
    expect(s.professional.denoisePlan!.filterGraph, startsWith('nlmeans='));

    await click(t, 'p26-denoise-preset-report_only');
    expect(s.professional.denoisePresetId, 'report_only');
    final report = s.professional.denoisePlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
  });

  testWidgets('26.05 adeclip repair assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p26-adeclip-title')), findsOneWidget);
    expect(find.byKey(const Key('p25-declick-title')), findsOneWidget);

    await click(t, 'p26-adeclip-plan');
    expect(s.professional.adeclipPresetId, 'dialogue_soft');
    expect(s.professional.adeclipPlan, isNotNull);
    final soft = s.professional.adeclipPlan!;
    expect(soft.preset.id, audio.AdeclipPresetId.dialogueSoft);
    expect(soft.appliesRepair, isTrue);
    expect(soft.isReportOnly, isFalse);
    expect(soft.expectedOutputDurationSec, closeTo(1.0, 1e-9));
    expect(soft.filterGraph, contains('adeclip='));
    expect(soft.filterGraph, contains('window=55.0'));
    expect(soft.filterGraph, isNot(contains('adeclick')));
    expect(soft.filterGraph, isNot(contains('acrossfade')));
    expect(soft.filterGraph, isNot(contains('loudnorm')));
    expect(soft.filterGraph, isNot(contains('limiter')));
    expect(
      [for (final w in soft.warnings) w.code],
      contains(audio.AdeclipWarning.clipPeakUnmeasuredCode),
    );

    await click(t, 'p26-adeclip-preset-live_peak');
    expect(s.professional.adeclipPresetId, 'live_peak');
    expect(s.professional.adeclipPlan!.filterGraph, contains('threshold=25.0'));

    await click(t, 'p26-adeclip-preset-music_transient_safe');
    expect(s.professional.adeclipPlan!.filterGraph, contains('arorder=16.0'));

    await click(t, 'p26-adeclip-preset-report_only');
    expect(s.professional.adeclipPresetId, 'report_only');
    final report = s.professional.adeclipPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesRepair, isFalse);
    expect(report.filterGraph, isEmpty);
    expect(
      [for (final w in report.warnings) w.code],
      containsAll([
        audio.AdeclipWarning.clipPeakUnmeasuredCode,
        audio.AdeclipWarning.reportOnlyNoRepairCode,
      ]),
    );
  });
}
