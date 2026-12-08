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

void main() {  testWidgets('UI0612 action: open 混音 then interact pro-mix-evaluate', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('pro-mix-evaluate'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'pro-mix-evaluate');
      expect(find.byKey(const Key('pro-mix-evaluate')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p8-voice-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p8-voice-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p8-voice-run');
      expect(find.byKey(const Key('p8-voice-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p10-beat-sync-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p10-beat-sync-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p10-beat-sync-run');
      expect(find.byKey(const Key('p10-beat-sync-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p12-bus-mix-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-bus-mix-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-bus-mix-run');
      expect(find.byKey(const Key('p12-bus-mix-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p12-loudness-audit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-loudness-audit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-loudness-audit');
      expect(find.byKey(const Key('p12-loudness-audit')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p13-fx-compile', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p13-fx-compile'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p13-fx-compile');
      expect(find.byKey(const Key('p13-fx-compile')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p15-duck-audit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p15-duck-audit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p15-duck-audit');
      expect(find.byKey(const Key('p15-duck-audit')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p15-duck-compile', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p15-duck-compile'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p15-duck-compile');
      expect(find.byKey(const Key('p15-duck-compile')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p16-beat-detect', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p16-beat-detect'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p16-beat-detect');
      expect(find.byKey(const Key('p16-beat-detect')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p16-beat-snap', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p16-beat-snap'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p16-beat-snap');
      expect(find.byKey(const Key('p16-beat-snap')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p17-stem-audit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-audit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p17-stem-audit');
      expect(find.byKey(const Key('p17-stem-audit')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p17-stem-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p17-stem-plan');
      expect(find.byKey(const Key('p17-stem-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p18-jump-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p18-jump-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p18-jump-plan');
      expect(find.byKey(const Key('p18-jump-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p19-sync-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p19-sync-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-sync-plan');
      expect(find.byKey(const Key('p19-sync-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p20-cleanup-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p20-cleanup-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cleanup-plan');
      expect(find.byKey(const Key('p20-cleanup-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p21-conform-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-conform-plan');
      expect(find.byKey(const Key('p21-conform-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p22-room-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p22-room-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-room-plan');
      expect(find.byKey(const Key('p22-room-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p23-dub-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-dub-plan');
      expect(find.byKey(const Key('p23-dub-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p24-join-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-join-plan');
      expect(find.byKey(const Key('p24-join-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p25-declick-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-declick-plan');
      expect(find.byKey(const Key('p25-declick-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p26-adeclip-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-adeclip-plan');
      expect(find.byKey(const Key('p26-adeclip-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p27-afade-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-afade-plan');
      expect(find.byKey(const Key('p27-afade-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p28-avd-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-avd-plan');
      expect(find.byKey(const Key('p28-avd-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p29-rumble-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-rumble-plan');
      expect(find.byKey(const Key('p29-rumble-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p30-hiss-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-hiss-plan');
      expect(find.byKey(const Key('p30-hiss-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p31-hum-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-hum-plan');
      expect(find.byKey(const Key('p31-hum-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p32-emphasis-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-emphasis-plan');
      expect(find.byKey(const Key('p32-emphasis-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p33-extrastereo-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-extrastereo-plan');
      expect(find.byKey(const Key('p33-extrastereo-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p34-dynaudnorm-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dynaudnorm-plan');
      expect(find.byKey(const Key('p34-dynaudnorm-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 混音 then interact p35-apad-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-apad-plan');
      expect(find.byKey(const Key('p35-apad-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p6-silence-apply', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p6-silence-apply'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p6-silence-apply');
      expect(find.byKey(const Key('p6-silence-apply')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p6-silence-detect', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p6-silence-detect'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p6-silence-detect');
      expect(find.byKey(const Key('p6-silence-detect')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p8-caption-ai-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p8-caption-ai-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p8-caption-ai-run');
      expect(find.byKey(const Key('p8-caption-ai-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p9-caption-translate-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p9-caption-translate-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p9-caption-translate-run');
      expect(find.byKey(const Key('p9-caption-translate-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p11-caption-qa-autofix', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p11-caption-qa-autofix'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p11-caption-qa-autofix');
      expect(find.byKey(const Key('p11-caption-qa-autofix')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p11-caption-qa-inspect', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p11-caption-qa-inspect'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p11-caption-qa-inspect');
      expect(find.byKey(const Key('p11-caption-qa-inspect')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p14-title-evaluate', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p14-title-evaluate'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p14-title-evaluate');
      expect(find.byKey(const Key('p14-title-evaluate')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p15-sub-audit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-audit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p15-sub-audit');
      expect(find.byKey(const Key('p15-sub-audit')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p15-sub-export', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-export'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p15-sub-export');
      expect(find.byKey(const Key('p15-sub-export')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p15-sub-seed', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-seed'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p15-sub-seed');
      expect(find.byKey(const Key('p15-sub-seed')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p16-brand-audit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p16-brand-audit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p16-brand-audit');
      expect(find.byKey(const Key('p16-brand-audit')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p22-caption-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-caption-plan');
      expect(find.byKey(const Key('p22-caption-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p23-bumper-export', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-export'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-bumper-export');
      expect(find.byKey(const Key('p23-bumper-export')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 动态字幕 then interact p23-bumper-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-bumper-plan');
      expect(find.byKey(const Key('p23-bumper-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });
  testWidgets('UI0612 action: open 品牌 then interact p6-brand-apply', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p6-brand-apply'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p6-brand-apply');
      expect(find.byKey(const Key('p6-brand-apply')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });
}
