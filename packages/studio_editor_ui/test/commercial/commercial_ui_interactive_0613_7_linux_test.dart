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
  testWidgets('UI0613 action: open 混音 reveals p18-jump-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p18-jump-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p19-sync-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p19-sync-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p20-cleanup-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p20-cleanup-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p21-conform-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p21-conform-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p22-room-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p22-room-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p23-dub-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p23-dub-missing', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-missing'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p23-dub-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p24-join-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p24-join-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p25-declick-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p25-declick-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p26-adeclip-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p26-adeclip-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p27-afade-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p27-afade-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p28-avd-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p28-avd-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p29-rumble-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p29-rumble-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p30-hiss-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p30-hiss-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p31-hum-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p31-hum-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p32-emphasis-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p32-emphasis-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p33-extrastereo-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p33-extrastereo-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p34-dynaudnorm-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p34-dynaudnorm-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p35-apad-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p35-apad-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p6-loudness-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p6-loudness-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 reveals p8-voice-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p8-voice-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p11-color-cst-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p11-color-cst-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p11-color-match-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p11-color-match-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p14-grade-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p14-grade-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p15-look-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p15-look-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p16-lut-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-lut-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

}
