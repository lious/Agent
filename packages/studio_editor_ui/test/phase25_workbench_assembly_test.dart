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
  testWidgets('25.05 social-fit render assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p25-fit-title')), findsOneWidget);
    expect(find.byKey(const Key('p24-xfade-title')), findsOneWidget);

    await click(t, 'p25-fit-plan');
    expect(s.professional.socialFitPresetId, 'youtube_letterbox');
    expect(s.professional.socialFitPlan, isNotNull);
    final letterbox = s.professional.socialFitPlan!;
    expect(letterbox.request.preset.id, 'youtube_letterbox');
    expect(letterbox.width, 1920);
    expect(letterbox.height, 1080);
    expect(letterbox.outputDurationSeconds, closeTo(2.0, 1e-9));
    // 16:9 source to 16:9 1920x1080 is contain-scale only; no invented bars.
    expect(letterbox.exportFilterGraph, contains('scale='));
    expect(letterbox.exportFilterGraph, contains('yuv420p'));
    expect(letterbox.exportFilterGraph, isNot(contains('boxblur=')));
    expect(letterbox.exportFilterGraph, isNot(contains('avgblur=')));
    expect(find.byKey(const Key('p25-fit-size')), findsOneWidget);
    expect(find.byKey(const Key('p25-fit-export')), findsOneWidget);

    await click(t, 'p25-fit-preset-shorts_blur_fill');
    expect(s.professional.socialFitPresetId, 'shorts_blur_fill');
    final shorts = s.professional.socialFitPlan!;
    expect(shorts.width, 1080);
    expect(shorts.height, 1920);
    expect(shorts.exportFilterGraph, contains('boxblur='));
    expect(shorts.exportFilterGraph, contains('split='));
    expect(shorts.exportFilterGraph, contains('overlay='));
    expect(shorts.exportFilterGraph, isNot(contains('avgblur=')));

    await click(t, 'p25-fit-preset-feed_center_crop');
    expect(s.professional.socialFitPresetId, 'feed_center_crop');
    final crop = s.professional.socialFitPlan!;
    expect(crop.width, 1080);
    expect(crop.height, 1080);
    expect(crop.exportFilterGraph, contains('crop='));

    await click(t, 'p25-fit-preset-square_pad');
    expect(s.professional.socialFitPresetId, 'square_pad');
    final square = s.professional.socialFitPlan!;
    expect(square.width, 1080);
    expect(square.height, 1080);
    expect(square.exportFilterGraph, contains('pad='));
  });

  testWidgets('25.05 privacy blur/mosaic assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p25-privacy-title')), findsOneWidget);
    expect(find.byKey(const Key('p24-legalize-title')), findsOneWidget);

    await click(t, 'p25-privacy-plan');
    expect(s.professional.privacyBlurPresetId, 'boxblur_soft');
    expect(s.professional.privacyBlurPlan, isNotNull);
    expect(s.professional.privacyBlurPlan!.ok, isTrue);
    expect(s.professional.privacyBlurMissingCode, isNull);
    final soft = s.professional.privacyBlurPlan!;
    expect(soft.filterGraph, contains('boxblur='));
    expect(soft.filterGraph, contains('overlay='));
    expect(soft.filterGraph, contains('enable='));
    expect(soft.appliedRegions, hasLength(1));
    expect(find.byKey(const Key('p25-privacy-filter')), findsOneWidget);

    await click(t, 'p25-privacy-preset-boxblur_heavy');
    expect(s.professional.privacyBlurPresetId, 'boxblur_heavy');
    expect(s.professional.privacyBlurPlan!.ok, isTrue);
    expect(s.professional.privacyBlurPlan!.filterGraph, contains('boxblur='));

    await click(t, 'p25-privacy-preset-pixel_mosaic');
    expect(s.professional.privacyBlurPresetId, 'pixel_mosaic');
    expect(s.professional.privacyBlurPlan!.filterGraph, contains('geq='));

    await click(t, 'p25-privacy-preset-solid_bar');
    expect(s.professional.privacyBlurPresetId, 'solid_bar');
    expect(s.professional.privacyBlurPlan!.ok, isTrue);

    await click(t, 'p25-privacy-plan-empty');
    expect(s.professional.privacyBlurPlan!.ok, isFalse);
    expect(
      s.professional.privacyBlurMissingCode,
      exchange.PrivacyBlurIssueCode.insufficientPrivacyRegions.id,
    );
    expect(s.professional.privacyBlurPlan!.filterGraph, isEmpty);
    expect(find.byKey(const Key('p25-privacy-missing')), findsOneWidget);
    expect(
      find.text(exchange.PrivacyBlurIssueCode.insufficientPrivacyRegions.id),
      findsWidgets,
    );
  });

  testWidgets('25.05 temporal deflicker assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p25-deflicker-title')), findsOneWidget);

    await click(t, 'p25-deflicker-plan');
    expect(s.professional.deflickerPresetId, 'interview_lights');
    expect(s.professional.deflickerPlan, isNotNull);
    final interview = s.professional.deflickerPlan!;
    expect(interview.ok, isTrue);
    expect(interview.request.presetId, 'interview_lights');
    expect(interview.size, 5);
    expect(interview.mode.id, 'am');
    expect(interview.appliedFilter, isTrue);
    expect(interview.reportOnly, isFalse);
    expect(interview.pixelsUnchanged, isFalse);
    expect(interview.filterGraph, 'deflicker=size=5:mode=am');
    expect(interview.filterGraph, isNot(contains('hqdn3d')));
    expect(interview.filterGraph, isNot(contains('nlmeans')));
    expect(interview.canonicalHash, startsWith('sha256:'));
    expect(find.byKey(const Key('p25-deflicker-metrics')), findsOneWidget);
    expect(find.byKey(const Key('p25-deflicker-filter')), findsOneWidget);

    await click(t, 'p25-deflicker-preset-timelapse_smooth');
    expect(s.professional.deflickerPresetId, 'timelapse_smooth');
    expect(s.professional.deflickerPlan!.size, 25);
    expect(s.professional.deflickerPlan!.filterGraph, 'deflicker=size=25:mode=am');

    await click(t, 'p25-deflicker-preset-archival_gentle');
    expect(s.professional.deflickerPlan!.size, 3);

    await click(t, 'p25-deflicker-preset-report_only');
    expect(s.professional.deflickerPresetId, 'report_only');
    final report = s.professional.deflickerPlan!;
    expect(report.reportOnly, isTrue);
    expect(report.appliedFilter, isFalse);
    expect(report.pixelsUnchanged, isTrue);
    expect(report.filterGraph, isEmpty);
  });

  testWidgets('25.05 impulse declick assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p25-declick-title')), findsOneWidget);
    expect(find.byKey(const Key('p24-join-title')), findsOneWidget);

    await click(t, 'p25-declick-plan');
    expect(s.professional.declickPresetId, 'dialogue_pops');
    expect(s.professional.declickPlan, isNotNull);
    final dialogue = s.professional.declickPlan!;
    expect(dialogue.preset.id, audio.DeclickPresetId.dialoguePops);
    expect(dialogue.appliesRepair, isTrue);
    expect(dialogue.isReportOnly, isFalse);
    expect(dialogue.expectedOutputDurationSec, closeTo(1.0, 1e-9));
    expect(dialogue.filterGraph, contains('adeclick='));
    expect(dialogue.filterGraph, contains('window=40.0'));
    expect(dialogue.filterGraph, isNot(contains('adeclip')));
    expect(dialogue.filterGraph, isNot(contains('acrossfade')));
    expect(dialogue.filterGraph, isNot(contains('afade')));
    expect(
      [for (final w in dialogue.warnings) w.code],
      contains(audio.DeclickWarning.impulsePointsUnspecifiedCode),
    );
    expect(find.byKey(const Key('p25-declick-timing')), findsOneWidget);
    expect(find.byKey(const Key('p25-declick-filter')), findsOneWidget);

    await click(t, 'p25-declick-preset-jump_edit_ticks');
    expect(s.professional.declickPresetId, 'jump_edit_ticks');
    expect(s.professional.declickPlan!.filterGraph, contains('window=10.0'));

    await click(t, 'p25-declick-preset-vinyl_crackle');
    expect(s.professional.declickPlan!.filterGraph, contains('window=25.0'));

    await click(t, 'p25-declick-preset-report_only');
    expect(s.professional.declickPresetId, 'report_only');
    final report = s.professional.declickPlan!;
    expect(report.isReportOnly, isTrue);
    expect(report.appliesRepair, isFalse);
    expect(report.filterGraph, isEmpty);
    expect(
      [for (final w in report.warnings) w.code],
      containsAll([
        audio.DeclickWarning.impulsePointsUnspecifiedCode,
        audio.DeclickWarning.reportOnlyNoRepairCode,
        audio.DeclickWarning.impulsePeakUnmeasuredCode,
      ]),
    );
  });
}
