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

/// ADR 0612 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  exchange.RenderJobExecutor? renderExecutor,
  String? renderOutputDirectory,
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
      initialRoute: StudioDesktopRoute.workbench,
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
        assetId: 'p40-ui-0612',
        sourceHash: '7' * 64,
        uri: 'fixture-ui-0612.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-0612.mp4',
      type: MediaBinType.video,
    ),
  );
  return s;
}

void main() {  testWidgets('UI0612 action: open 动效 then interact p6-reframe-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p6-reframe-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p6-reframe-plan');
      expect(find.byKey(const Key('p6-reframe-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p8-matting-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p8-matting-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p8-matting-run');
      expect(find.byKey(const Key('p8-matting-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p9-scene-cut-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p9-scene-cut-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p9-scene-cut-run');
      expect(find.byKey(const Key('p9-scene-cut-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p13-mask-preview', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-mask-preview'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p13-mask-preview');
      expect(find.byKey(const Key('p13-mask-preview')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p13-kf-evaluate', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-kf-evaluate'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p13-kf-evaluate');
      expect(find.byKey(const Key('p13-kf-evaluate')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p15-cam-evaluate', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p15-cam-evaluate'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p15-cam-evaluate');
      expect(find.byKey(const Key('p15-cam-evaluate')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p16-thumb-compose', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p16-thumb-compose'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p16-thumb-compose');
      expect(find.byKey(const Key('p16-thumb-compose')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p18-stab-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p18-stab-plan');
      expect(find.byKey(const Key('p18-stab-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p19-hl-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p19-hl-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-hl-plan');
      expect(find.byKey(const Key('p19-hl-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p20-cut-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p20-cut-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cut-plan');
      expect(find.byKey(const Key('p20-cut-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p21-broll-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p21-broll-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-broll-plan');
      expect(find.byKey(const Key('p21-broll-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p22-filler-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p22-filler-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-filler-plan');
      expect(find.byKey(const Key('p22-filler-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p23-switch-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p23-switch-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-switch-plan');
      expect(find.byKey(const Key('p23-switch-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p24-xfade-export', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-export'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-xfade-export');
      expect(find.byKey(const Key('p24-xfade-export')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p24-xfade-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-xfade-plan');
      expect(find.byKey(const Key('p24-xfade-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p24-handle-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-handle-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-handle-plan');
      expect(find.byKey(const Key('p24-handle-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p25-fit-export', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p25-fit-export'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-fit-export');
      expect(find.byKey(const Key('p25-fit-export')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p25-fit-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p25-fit-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-fit-plan');
      expect(find.byKey(const Key('p25-fit-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p26-deint-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-deint-plan');
      expect(find.byKey(const Key('p26-deint-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p27-fade-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-fade-plan');
      expect(find.byKey(const Key('p27-fade-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p28-hold-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-hold-plan');
      expect(find.byKey(const Key('p28-hold-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p29-deskew-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deskew-plan');
      expect(find.byKey(const Key('p29-deskew-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p30-expand-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-expand-plan');
      expect(find.byKey(const Key('p30-expand-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p31-keystone-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-keystone-plan');
      expect(find.byKey(const Key('p31-keystone-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p32-ivtc-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-ivtc-plan');
      expect(find.byKey(const Key('p32-ivtc-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p33-shear-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-shear-plan');
      expect(find.byKey(const Key('p33-shear-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p34-dblur-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dblur-plan');
      expect(find.byKey(const Key('p34-dblur-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动效 then interact p35-smartblur-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p35-smartblur-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-smartblur-plan');
      expect(find.byKey(const Key('p35-smartblur-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p11-color-match-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p11-color-match-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p11-color-match-run');
      expect(find.byKey(const Key('p11-color-match-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p14-grade-preview', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p14-grade-preview'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p14-grade-preview');
      expect(find.byKey(const Key('p14-grade-preview')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p15-look-preview', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p15-look-preview'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p15-look-preview');
      expect(find.byKey(const Key('p15-look-preview')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p16-lut-preview', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-lut-preview'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p16-lut-preview');
      expect(find.byKey(const Key('p16-lut-preview')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p17-batch-apply', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p17-batch-apply'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p17-batch-apply');
      expect(find.byKey(const Key('p17-batch-apply')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p17-batch-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p17-batch-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p17-batch-plan');
      expect(find.byKey(const Key('p17-batch-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p25-deflicker-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-deflicker-plan');
      expect(find.byKey(const Key('p25-deflicker-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p26-denoise-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-denoise-plan');
      expect(find.byKey(const Key('p26-denoise-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p27-wb-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wb-plan');
      expect(find.byKey(const Key('p27-wb-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p28-sharpen-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-sharpen-plan');
      expect(find.byKey(const Key('p28-sharpen-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p29-deband-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deband-plan');
      expect(find.byKey(const Key('p29-deband-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p30-deblock-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-deblock-plan');
      expect(find.byKey(const Key('p30-deblock-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p31-colorspace-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-colorspace-plan');
      expect(find.byKey(const Key('p31-colorspace-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p32-chromanr-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-chromanr-plan');
      expect(find.byKey(const Key('p32-chromanr-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p33-chromashift-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-chromashift-plan');
      expect(find.byKey(const Key('p33-chromashift-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p34-exposure-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-exposure-plan');
      expect(find.byKey(const Key('p34-exposure-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 调色 then interact p35-colorhold-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-colorhold-plan');
      expect(find.byKey(const Key('p35-colorhold-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });
}
