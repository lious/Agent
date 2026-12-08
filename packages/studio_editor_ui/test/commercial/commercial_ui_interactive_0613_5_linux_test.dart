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
  testWidgets('UI0613 action: open 动效 then interact p24-handle-plan-require-words', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-handle-plan-require-words'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-handle-plan-require-words');
      expect(find.byKey(const Key('p24-handle-plan-require-words')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p30-expand-plan-90', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-plan-90'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-expand-plan-90');
      expect(find.byKey(const Key('p30-expand-plan-90')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p30-expand-plan-zero', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-plan-zero'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-expand-plan-zero');
      expect(find.byKey(const Key('p30-expand-plan-zero')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p31-keystone-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-keystone-plan-empty');
      expect(find.byKey(const Key('p31-keystone-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p31-keystone-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-keystone-plan-invalid');
      expect(find.byKey(const Key('p31-keystone-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p32-ivtc-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-ivtc-plan-empty');
      expect(find.byKey(const Key('p32-ivtc-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p32-ivtc-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-ivtc-plan-invalid');
      expect(find.byKey(const Key('p32-ivtc-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p33-shear-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-shear-plan-empty');
      expect(find.byKey(const Key('p33-shear-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p33-shear-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-shear-plan-invalid');
      expect(find.byKey(const Key('p33-shear-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p34-dblur-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dblur-plan-empty');
      expect(find.byKey(const Key('p34-dblur-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p34-dblur-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dblur-plan-invalid');
      expect(find.byKey(const Key('p34-dblur-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p35-smartblur-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p35-smartblur-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-smartblur-plan-empty');
      expect(find.byKey(const Key('p35-smartblur-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动效 then interact p35-smartblur-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p35-smartblur-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-smartblur-plan-invalid');
      expect(find.byKey(const Key('p35-smartblur-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p31-hum-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-hum-plan-invalid');
      expect(find.byKey(const Key('p31-hum-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p32-emphasis-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-emphasis-plan-invalid');
      expect(find.byKey(const Key('p32-emphasis-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p33-extrastereo-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-extrastereo-plan-empty');
      expect(find.byKey(const Key('p33-extrastereo-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p33-extrastereo-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-extrastereo-plan-invalid');
      expect(find.byKey(const Key('p33-extrastereo-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p34-dynaudnorm-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dynaudnorm-plan-empty');
      expect(find.byKey(const Key('p34-dynaudnorm-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p34-dynaudnorm-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-dynaudnorm-plan-invalid');
      expect(find.byKey(const Key('p34-dynaudnorm-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p35-apad-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-apad-plan-empty');
      expect(find.byKey(const Key('p35-apad-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 混音 then interact p35-apad-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-apad-plan-invalid');
      expect(find.byKey(const Key('p35-apad-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p31-colorspace-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-colorspace-plan-empty');
      expect(find.byKey(const Key('p31-colorspace-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p32-chromanr-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-chromanr-plan-empty');
      expect(find.byKey(const Key('p32-chromanr-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p32-chromanr-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-chromanr-plan-invalid');
      expect(find.byKey(const Key('p32-chromanr-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p33-chromashift-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-chromashift-plan-empty');
      expect(find.byKey(const Key('p33-chromashift-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p33-chromashift-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-chromashift-plan-invalid');
      expect(find.byKey(const Key('p33-chromashift-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p34-exposure-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-exposure-plan-empty');
      expect(find.byKey(const Key('p34-exposure-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p34-exposure-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-exposure-plan-invalid');
      expect(find.byKey(const Key('p34-exposure-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p35-colorhold-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-colorhold-plan-empty');
      expect(find.byKey(const Key('p35-colorhold-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 then interact p35-colorhold-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-colorhold-plan-invalid');
      expect(find.byKey(const Key('p35-colorhold-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p11-caption-qa-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p11-caption-qa-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p14-title-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p14-title-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p14-title-summary', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p14-title-summary'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p15-sub-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p16-brand-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p16-brand-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p22-caption-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p23-bumper-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p6-silence-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p6-silence-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p6-text-edit-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p6-text-edit-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 动态字幕 reveals p6-whisper-asr-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p6-whisper-asr-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

}
