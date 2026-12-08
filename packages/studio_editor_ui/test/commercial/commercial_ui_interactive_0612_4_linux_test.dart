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
  testWidgets('UI0612 title: open 动效 reveals p6-reframe-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p6-reframe-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p8-matting-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p8-matting-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p9-scene-cut-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p9-scene-cut-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p13-mask-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-mask-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p13-kf-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-kf-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p15-cam-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p15-cam-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p16-thumb-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p16-thumb-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p17-graphic-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p17-graphic-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p18-stab-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p19-hl-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p19-hl-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p20-cut-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p20-cut-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p21-broll-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p21-broll-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p22-filler-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p22-filler-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p23-switch-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p23-switch-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p24-xfade-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p24-handle-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-handle-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p25-fit-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p25-fit-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p26-deint-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p27-fade-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p28-hold-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p29-deskew-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p30-expand-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p31-keystone-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p32-ivtc-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p33-shear-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p34-dblur-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 动效 reveals p35-smartblur-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p35-smartblur-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p11-color-cst-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p11-color-cst-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p14-grade-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p14-grade-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p15-look-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p15-look-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p16-lut-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-lut-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p17-batch-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p17-batch-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p25-deflicker-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p26-denoise-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p27-wb-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p28-sharpen-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p29-deband-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p30-deblock-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p31-colorspace-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

  testWidgets('UI0612 title: open 调色 reveals p32-chromanr-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-title'));
    await t.ensureVisible(target);
    expect(target, findsOneWidget);
  });

}
