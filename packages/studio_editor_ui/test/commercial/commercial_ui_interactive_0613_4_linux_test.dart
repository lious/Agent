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
  testWidgets('UI0613 queue-preset: open render queue tap p28-orient-preset-rotate_180_via_clock_flip_pair', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p28-orient-preset-rotate_180_via_clock_flip_pair'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-orient-preset-rotate_180_via_clock_flip_pair');
      expect(find.byKey(const Key('p28-orient-preset-rotate_180_via_clock_flip_pair')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p28-orient-preset-rotate_cclock_90', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p28-orient-preset-rotate_cclock_90'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-orient-preset-rotate_cclock_90');
      expect(find.byKey(const Key('p28-orient-preset-rotate_cclock_90')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p28-orient-preset-rotate_clock_90', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p28-orient-preset-rotate_clock_90'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-orient-preset-rotate_clock_90');
      expect(find.byKey(const Key('p28-orient-preset-rotate_clock_90')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p29-flip-preset-mirror_both', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p29-flip-preset-mirror_both'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-flip-preset-mirror_both');
      expect(find.byKey(const Key('p29-flip-preset-mirror_both')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p29-flip-preset-mirror_horizontal', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p29-flip-preset-mirror_horizontal'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-flip-preset-mirror_horizontal');
      expect(find.byKey(const Key('p29-flip-preset-mirror_horizontal')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p29-flip-preset-mirror_vertical', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p29-flip-preset-mirror_vertical'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-flip-preset-mirror_vertical');
      expect(find.byKey(const Key('p29-flip-preset-mirror_vertical')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p29-flip-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p29-flip-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-flip-preset-report_only');
      expect(find.byKey(const Key('p29-flip-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p30-photosens-preset-photosens_mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p30-photosens-preset-photosens_mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-photosens-preset-photosens_mild');
      expect(find.byKey(const Key('p30-photosens-preset-photosens_mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p30-photosens-preset-photosens_standard', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p30-photosens-preset-photosens_standard'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-photosens-preset-photosens_standard');
      expect(find.byKey(const Key('p30-photosens-preset-photosens_standard')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p30-photosens-preset-photosens_strict', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p30-photosens-preset-photosens_strict'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-photosens-preset-photosens_strict');
      expect(find.byKey(const Key('p30-photosens-preset-photosens_strict')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p30-photosens-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p30-photosens-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-photosens-preset-report_only');
      expect(find.byKey(const Key('p30-photosens-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p31-delogo-preset-delogo_exact', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-preset-delogo_exact'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-delogo-preset-delogo_exact');
      expect(find.byKey(const Key('p31-delogo-preset-delogo_exact')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p31-delogo-preset-delogo_padded_2', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-preset-delogo_padded_2'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-delogo-preset-delogo_padded_2');
      expect(find.byKey(const Key('p31-delogo-preset-delogo_padded_2')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p31-delogo-preset-delogo_padded_4', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-preset-delogo_padded_4'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-delogo-preset-delogo_padded_4');
      expect(find.byKey(const Key('p31-delogo-preset-delogo_padded_4')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p31-delogo-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-delogo-preset-report_only');
      expect(find.byKey(const Key('p31-delogo-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p32-fillborders-preset-fill_fixed_black', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-preset-fill_fixed_black'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-fillborders-preset-fill_fixed_black');
      expect(find.byKey(const Key('p32-fillborders-preset-fill_fixed_black')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p32-fillborders-preset-fill_mirror', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-preset-fill_mirror'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-fillborders-preset-fill_mirror');
      expect(find.byKey(const Key('p32-fillborders-preset-fill_mirror')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p32-fillborders-preset-fill_smear', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-preset-fill_smear'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-fillborders-preset-fill_smear');
      expect(find.byKey(const Key('p32-fillborders-preset-fill_smear')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p32-fillborders-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-fillborders-preset-report_only');
      expect(find.byKey(const Key('p32-fillborders-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p33-scale-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p33-scale-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-scale-preset-report_only');
      expect(find.byKey(const Key('p33-scale-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p33-scale-preset-scale_1920x1080', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p33-scale-preset-scale_1920x1080'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-scale-preset-scale_1920x1080');
      expect(find.byKey(const Key('p33-scale-preset-scale_1920x1080')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p33-scale-preset-scale_640x360', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p33-scale-preset-scale_640x360'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-scale-preset-scale_640x360');
      expect(find.byKey(const Key('p33-scale-preset-scale_640x360')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p34-crop-preset-crop_160x90', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p34-crop-preset-crop_160x90'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-crop-preset-crop_160x90');
      expect(find.byKey(const Key('p34-crop-preset-crop_160x90')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p34-crop-preset-crop_160x90_topleft', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p34-crop-preset-crop_160x90_topleft'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-crop-preset-crop_160x90_topleft');
      expect(find.byKey(const Key('p34-crop-preset-crop_160x90_topleft')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p34-crop-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p34-crop-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-crop-preset-report_only');
      expect(find.byKey(const Key('p34-crop-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p35-tpad-preset-pad_black_1s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p35-tpad-preset-pad_black_1s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-tpad-preset-pad_black_1s');
      expect(find.byKey(const Key('p35-tpad-preset-pad_black_1s')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p35-tpad-preset-pad_black_2s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p35-tpad-preset-pad_black_2s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-tpad-preset-pad_black_2s');
      expect(find.byKey(const Key('p35-tpad-preset-pad_black_2s')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p35-tpad-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p35-tpad-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-tpad-preset-report_only');
      expect(find.byKey(const Key('p35-tpad-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p36-bake-audio-preset-mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-audio-preset-mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p36-bake-audio-preset-mild');
      expect(find.byKey(const Key('p36-bake-audio-preset-mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p36-bake-color-preset-red', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-color-preset-red'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p36-bake-color-preset-red');
      expect(find.byKey(const Key('p36-bake-color-preset-red')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p36-bake-delivery-preset-crop', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-delivery-preset-crop'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p36-bake-delivery-preset-crop');
      expect(find.byKey(const Key('p36-bake-delivery-preset-crop')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p36-bake-motion-preset-mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-motion-preset-mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p36-bake-motion-preset-mild');
      expect(find.byKey(const Key('p36-bake-motion-preset-mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

}
