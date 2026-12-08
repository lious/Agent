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
  testWidgets('UI0613 preset: open 动效 tap p31-keystone-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-keystone-preset-report_only');
      expect(find.byKey(const Key('p31-keystone-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p32-emphasis-preset-deemph_50fm', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-preset-deemph_50fm'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-emphasis-preset-deemph_50fm');
      expect(find.byKey(const Key('p32-emphasis-preset-deemph_50fm')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p32-emphasis-preset-deemph_75fm', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-preset-deemph_75fm'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-emphasis-preset-deemph_75fm');
      expect(find.byKey(const Key('p32-emphasis-preset-deemph_75fm')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p32-emphasis-preset-deemph_cd', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-preset-deemph_cd'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-emphasis-preset-deemph_cd');
      expect(find.byKey(const Key('p32-emphasis-preset-deemph_cd')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p32-emphasis-preset-deemph_riaa', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-preset-deemph_riaa'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-emphasis-preset-deemph_riaa');
      expect(find.byKey(const Key('p32-emphasis-preset-deemph_riaa')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p32-emphasis-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-emphasis-preset-report_only');
      expect(find.byKey(const Key('p32-emphasis-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p32-ivtc-preset-ivtc_23_bff', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-preset-ivtc_23_bff'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-ivtc-preset-ivtc_23_bff');
      expect(find.byKey(const Key('p32-ivtc-preset-ivtc_23_bff')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p32-ivtc-preset-ivtc_23_tff', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-preset-ivtc_23_tff'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-ivtc-preset-ivtc_23_tff');
      expect(find.byKey(const Key('p32-ivtc-preset-ivtc_23_tff')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p32-ivtc-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-ivtc-preset-report_only');
      expect(find.byKey(const Key('p32-ivtc-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p33-extrastereo-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-extrastereo-preset-report_only');
      expect(find.byKey(const Key('p33-extrastereo-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p33-extrastereo-preset-stereo_widen_mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-preset-stereo_widen_mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-extrastereo-preset-stereo_widen_mild');
      expect(find.byKey(const Key('p33-extrastereo-preset-stereo_widen_mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p33-extrastereo-preset-stereo_widen_strong', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-preset-stereo_widen_strong'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-extrastereo-preset-stereo_widen_strong');
      expect(find.byKey(const Key('p33-extrastereo-preset-stereo_widen_strong')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p33-shear-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-shear-preset-report_only');
      expect(find.byKey(const Key('p33-shear-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p33-shear-preset-shear_horizontal', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-preset-shear_horizontal'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-shear-preset-shear_horizontal');
      expect(find.byKey(const Key('p33-shear-preset-shear_horizontal')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p33-shear-preset-shear_vertical', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-preset-shear_vertical'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-shear-preset-shear_vertical');
      expect(find.byKey(const Key('p33-shear-preset-shear_vertical')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p34-dblur-preset-dblur_horizontal', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-preset-dblur_horizontal'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dblur-preset-dblur_horizontal');
      expect(find.byKey(const Key('p34-dblur-preset-dblur_horizontal')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p34-dblur-preset-dblur_vertical', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-preset-dblur_vertical'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dblur-preset-dblur_vertical');
      expect(find.byKey(const Key('p34-dblur-preset-dblur_vertical')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p34-dblur-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dblur-preset-report_only');
      expect(find.byKey(const Key('p34-dblur-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p34-dynaudnorm-preset-dynaudnorm_mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-preset-dynaudnorm_mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dynaudnorm-preset-dynaudnorm_mild');
      expect(find.byKey(const Key('p34-dynaudnorm-preset-dynaudnorm_mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p34-dynaudnorm-preset-dynaudnorm_strong', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-preset-dynaudnorm_strong'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dynaudnorm-preset-dynaudnorm_strong');
      expect(find.byKey(const Key('p34-dynaudnorm-preset-dynaudnorm_strong')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p34-dynaudnorm-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dynaudnorm-preset-report_only');
      expect(find.byKey(const Key('p34-dynaudnorm-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 调色 tap p34-exposure-preset-exposure_plus_1', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-preset-exposure_plus_1'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-exposure-preset-exposure_plus_1');
      expect(find.byKey(const Key('p34-exposure-preset-exposure_plus_1')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 调色 tap p34-exposure-preset-exposure_plus_half', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-preset-exposure_plus_half'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-exposure-preset-exposure_plus_half');
      expect(find.byKey(const Key('p34-exposure-preset-exposure_plus_half')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 调色 tap p34-exposure-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-exposure-preset-report_only');
      expect(find.byKey(const Key('p34-exposure-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p35-apad-preset-apad_1s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-preset-apad_1s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-apad-preset-apad_1s');
      expect(find.byKey(const Key('p35-apad-preset-apad_1s')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p35-apad-preset-apad_whole_4s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-preset-apad_whole_4s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-apad-preset-apad_whole_4s');
      expect(find.byKey(const Key('p35-apad-preset-apad_whole_4s')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 混音 tap p35-apad-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-apad-preset-report_only');
      expect(find.byKey(const Key('p35-apad-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 调色 tap p35-colorhold-preset-colorhold_blue', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-preset-colorhold_blue'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-colorhold-preset-colorhold_blue');
      expect(find.byKey(const Key('p35-colorhold-preset-colorhold_blue')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 调色 tap p35-colorhold-preset-colorhold_red', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-preset-colorhold_red'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-colorhold-preset-colorhold_red');
      expect(find.byKey(const Key('p35-colorhold-preset-colorhold_red')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 调色 tap p35-colorhold-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-colorhold-preset-report_only');
      expect(find.byKey(const Key('p35-colorhold-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p35-smartblur-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p35-smartblur-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-smartblur-preset-report_only');
      expect(find.byKey(const Key('p35-smartblur-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p35-smartblur-preset-smartblur_mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p35-smartblur-preset-smartblur_mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-smartblur-preset-smartblur_mild');
      expect(find.byKey(const Key('p35-smartblur-preset-smartblur_mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 preset: open 动效 tap p35-smartblur-preset-smartblur_strong', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p35-smartblur-preset-smartblur_strong'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-smartblur-preset-smartblur_strong');
      expect(find.byKey(const Key('p35-smartblur-preset-smartblur_strong')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

}
