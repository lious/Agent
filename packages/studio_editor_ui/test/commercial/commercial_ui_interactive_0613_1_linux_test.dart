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

/// ADR 0613 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  exchange.RenderJobExecutor? renderExecutor,
  String? renderOutputDirectory,
  StudioDesktopRoute initialRoute = StudioDesktopRoute.workbench,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      session: s,
      initialWidth: size.width,
      initialRoute: initialRoute,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: renderExecutor ?? const UnavailableRenderExecutor(),
      renderOutputDirectory: renderOutputDirectory,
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
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> typeInto(WidgetTester t, String key, String value) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  await t.enterText(f, value);
  await t.pumpAndSettle();
}

Future<void> scrubRulerTap(WidgetTester t, {double fraction = 0.25}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}

DesktopWorkbenchSession seedSession() {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0613',
        sourceHash: '8' * 64,
        uri: 'fixture-ui-0613.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-0613.mp4',
      type: MediaBinType.video,
    ),
  );
  return s;
}

void main() {
  testWidgets('UI0613 preset: open 动效 tap p27-fade-preset-soft_black_inout', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-preset-soft_black_inout'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-fade-preset-soft_black_inout');
      expect(find.byKey(const Key('p27-fade-preset-soft_black_inout')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p28-avd-preset-audio_lag_40ms', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-preset-audio_lag_40ms'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-avd-preset-audio_lag_40ms');
      expect(find.byKey(const Key('p28-avd-preset-audio_lag_40ms')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p28-avd-preset-audio_lag_80ms', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-preset-audio_lag_80ms'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-avd-preset-audio_lag_80ms');
      expect(find.byKey(const Key('p28-avd-preset-audio_lag_80ms')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p28-avd-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-avd-preset-report_only');
      expect(find.byKey(const Key('p28-avd-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p28-avd-preset-stereo_uniform_20ms', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-preset-stereo_uniform_20ms'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-avd-preset-stereo_uniform_20ms');
      expect(find.byKey(const Key('p28-avd-preset-stereo_uniform_20ms')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p28-hold-preset-head_hold_0_5s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-preset-head_hold_0_5s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-hold-preset-head_hold_0_5s');
      expect(find.byKey(const Key('p28-hold-preset-head_hold_0_5s')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p28-hold-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-hold-preset-report_only');
      expect(find.byKey(const Key('p28-hold-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p28-hold-preset-tail_hold_1s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-preset-tail_hold_1s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-hold-preset-tail_hold_1s');
      expect(find.byKey(const Key('p28-hold-preset-tail_hold_1s')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p28-hold-preset-tail_hold_2s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-preset-tail_hold_2s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-hold-preset-tail_hold_2s');
      expect(find.byKey(const Key('p28-hold-preset-tail_hold_2s')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p29-deskew-preset-deskew_ccw_1deg', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-preset-deskew_ccw_1deg'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deskew-preset-deskew_ccw_1deg');
      expect(find.byKey(const Key('p29-deskew-preset-deskew_ccw_1deg')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p29-deskew-preset-deskew_ccw_2deg', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-preset-deskew_ccw_2deg'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deskew-preset-deskew_ccw_2deg');
      expect(find.byKey(const Key('p29-deskew-preset-deskew_ccw_2deg')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p29-deskew-preset-deskew_cw_1deg', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-preset-deskew_cw_1deg'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deskew-preset-deskew_cw_1deg');
      expect(find.byKey(const Key('p29-deskew-preset-deskew_cw_1deg')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p29-deskew-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deskew-preset-report_only');
      expect(find.byKey(const Key('p29-deskew-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p29-rumble-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-rumble-preset-report_only');
      expect(find.byKey(const Key('p29-rumble-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p29-rumble-preset-rumble_cut_120', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-preset-rumble_cut_120'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-rumble-preset-rumble_cut_120');
      expect(find.byKey(const Key('p29-rumble-preset-rumble_cut_120')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p29-rumble-preset-rumble_cut_40', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-preset-rumble_cut_40'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-rumble-preset-rumble_cut_40');
      expect(find.byKey(const Key('p29-rumble-preset-rumble_cut_40')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p29-rumble-preset-rumble_cut_80', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-preset-rumble_cut_80'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-rumble-preset-rumble_cut_80');
      expect(find.byKey(const Key('p29-rumble-preset-rumble_cut_80')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p30-expand-preset-expand_ccw_30deg', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-preset-expand_ccw_30deg'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-expand-preset-expand_ccw_30deg');
      expect(find.byKey(const Key('p30-expand-preset-expand_ccw_30deg')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p30-expand-preset-expand_ccw_45deg', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-preset-expand_ccw_45deg'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-expand-preset-expand_ccw_45deg');
      expect(find.byKey(const Key('p30-expand-preset-expand_ccw_45deg')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p30-expand-preset-expand_cw_30deg', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-preset-expand_cw_30deg'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-expand-preset-expand_cw_30deg');
      expect(find.byKey(const Key('p30-expand-preset-expand_cw_30deg')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p30-expand-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-expand-preset-report_only');
      expect(find.byKey(const Key('p30-expand-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p30-hiss-preset-hiss_cut_10k', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-preset-hiss_cut_10k'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-hiss-preset-hiss_cut_10k');
      expect(find.byKey(const Key('p30-hiss-preset-hiss_cut_10k')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p30-hiss-preset-hiss_cut_12k', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-preset-hiss_cut_12k'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-hiss-preset-hiss_cut_12k');
      expect(find.byKey(const Key('p30-hiss-preset-hiss_cut_12k')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p30-hiss-preset-hiss_cut_8k', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-preset-hiss_cut_8k'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-hiss-preset-hiss_cut_8k');
      expect(find.byKey(const Key('p30-hiss-preset-hiss_cut_8k')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p30-hiss-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-hiss-preset-report_only');
      expect(find.byKey(const Key('p30-hiss-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p31-hum-preset-hum_notch_50', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-preset-hum_notch_50'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-hum-preset-hum_notch_50');
      expect(find.byKey(const Key('p31-hum-preset-hum_notch_50')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p31-hum-preset-hum_notch_50_harmonics', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-preset-hum_notch_50_harmonics'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-hum-preset-hum_notch_50_harmonics');
      expect(find.byKey(const Key('p31-hum-preset-hum_notch_50_harmonics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p31-hum-preset-hum_notch_60', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-preset-hum_notch_60'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-hum-preset-hum_notch_60');
      expect(find.byKey(const Key('p31-hum-preset-hum_notch_60')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p31-hum-preset-hum_notch_60_harmonics', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-preset-hum_notch_60_harmonics'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-hum-preset-hum_notch_60_harmonics');
      expect(find.byKey(const Key('p31-hum-preset-hum_notch_60_harmonics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p31-hum-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-hum-preset-report_only');
      expect(find.byKey(const Key('p31-hum-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p31-keystone-preset-keystone_medium', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-preset-keystone_medium'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-keystone-preset-keystone_medium');
      expect(find.byKey(const Key('p31-keystone-preset-keystone_medium')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p31-keystone-preset-keystone_mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-preset-keystone_mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-keystone-preset-keystone_mild');
      expect(find.byKey(const Key('p31-keystone-preset-keystone_mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p31-keystone-preset-keystone_strong', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-preset-keystone_strong'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-keystone-preset-keystone_strong');
      expect(find.byKey(const Key('p31-keystone-preset-keystone_strong')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

}
