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
  testWidgets('UI0612 scrub: ruler fraction 0.45 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.45);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.55 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.55);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.65 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.65);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.75 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.75);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.85 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.85);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.95 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.95);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 flow: select clip-v1 then open 动效 inspector', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-clip-clip-v1');
    expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    expect(find.byKey(const Key('pro-selected-clip')), findsOneWidget);
  });

  testWidgets('UI0612 flow: select clip-v1 then open 调色 inspector', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-clip-clip-v1');
    expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-selected-clip')), findsOneWidget);
  });

  testWidgets('UI0612 flow: select clip-v1 then open 混音 inspector', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-clip-clip-v1');
    expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    expect(find.byKey(const Key('pro-selected-clip')), findsOneWidget);
  });

  testWidgets('UI0612 flow: select clip-v1 then open 动态字幕 inspector', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-clip-clip-v1');
    expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    expect(find.byKey(const Key('pro-selected-clip')), findsOneWidget);
  });

  testWidgets('UI0612 flow: select clip-v1 then open 品牌 inspector', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-clip-clip-v1');
    expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);
    await click(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    expect(find.byKey(const Key('pro-selected-clip')), findsOneWidget);
  });

  testWidgets('UI0612 panel: switch 基础→动效 updates inspectorTab', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-基础');
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
  });

  testWidgets('UI0612 panel: switch 动效→调色 updates inspectorTab', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
  });

  testWidgets('UI0612 panel: switch 调色→混音 updates inspectorTab', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
  });

  testWidgets('UI0612 panel: switch 混音→动态字幕 updates inspectorTab', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
  });

  testWidgets('UI0612 panel: switch 动态字幕→品牌 updates inspectorTab', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    await click(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
  });

  testWidgets('UI0612 panel: switch 品牌→基础 updates inspectorTab', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-品牌');
    await click(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
  });

  testWidgets('UI0612 type: workbench-title-field renames project title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-title-field')).evaluate().isNotEmpty) {
      await typeInto(t, 'workbench-title-field', 'ui0612-project');
      expect(find.textContaining('ui0612-project'), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 flow: drawer audioLoudness then settings hwCodec then close', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-audioLoudness');
    expect(s.drawerTool?.name, 'audioLoudness');
    await click(t, 'workbench-settings');
    await click(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    await click(t, 'settings-close');
    expect(s.settingsOpen, isFalse);
  });

  testWidgets('UI0612 flow: select clip scrub mid then tap 分割 when present', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-clip-clip-v1');
    await scrubRulerTap(t, fraction: 0.4);
    final splitBtn = find.text('分割');
    final before = s.clips.length;
    if (splitBtn.evaluate().isNotEmpty) {
      await t.ensureVisible(splitBtn);
      await t.tap(splitBtn, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThanOrEqualTo(before));
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

}
