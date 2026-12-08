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

void main() {
  testWidgets('UI0612 title: open 调色 reveals p33-chromashift-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p34-exposure-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p35-colorhold-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p6-loudness-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p6-loudness-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p8-voice-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p8-voice-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p10-beat-sync-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p10-beat-sync-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p12-loudness-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-loudness-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p13-fx-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p13-fx-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p15-duck-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p15-duck-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p16-beat-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p16-beat-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p17-stem-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p18-jump-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p18-jump-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p19-sync-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p19-sync-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p20-cleanup-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p20-cleanup-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p21-conform-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p22-room-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p22-room-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p23-dub-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p24-join-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p25-declick-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p26-adeclip-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p27-afade-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p28-avd-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p29-rumble-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p30-hiss-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p31-hum-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p32-emphasis-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p33-extrastereo-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p34-dynaudnorm-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 混音 reveals p35-apad-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p6-roughcut-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p6-roughcut-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p8-caption-ai-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p8-caption-ai-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p9-caption-translate-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p9-caption-translate-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p11-caption-qa-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p11-caption-qa-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p14-title-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p14-title-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p15-sub-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p16-brand-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p16-brand-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p22-caption-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动态字幕 reveals p23-bumper-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 品牌 reveals p6-brand-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p6-brand-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

}
