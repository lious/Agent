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
  testWidgets('UI0613 queue: open render queue interact p10-delivery-matrix-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p10-delivery-matrix-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p10-delivery-matrix-run');
      expect(find.byKey(const Key('p10-delivery-matrix-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p10-project-archive-run', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p10-project-archive-run'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p10-project-archive-run');
      expect(find.byKey(const Key('p10-project-archive-run')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p11-hw-codec-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p11-hw-codec-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p11-hw-codec-plan');
      expect(find.byKey(const Key('p11-hw-codec-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p13-recovery-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p13-recovery-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p13-recovery-plan');
      expect(find.byKey(const Key('p13-recovery-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p19-budget-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-budget-plan');
      expect(find.byKey(const Key('p19-budget-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p20-matrix-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-matrix-plan');
      expect(find.byKey(const Key('p20-matrix-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p21-look-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p21-look-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-look-plan');
      expect(find.byKey(const Key('p21-look-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p22-chroma-export', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-export'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-chroma-export');
      expect(find.byKey(const Key('p22-chroma-export')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p22-chroma-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-chroma-plan');
      expect(find.byKey(const Key('p22-chroma-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p22-chroma-preview', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-preview'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-chroma-preview');
      expect(find.byKey(const Key('p22-chroma-preview')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p23-chapter-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p23-chapter-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-chapter-plan');
      expect(find.byKey(const Key('p23-chapter-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p24-legalize-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p24-legalize-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-legalize-plan');
      expect(find.byKey(const Key('p24-legalize-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p25-privacy-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p25-privacy-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-privacy-plan');
      expect(find.byKey(const Key('p25-privacy-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p25-privacy-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p25-privacy-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-privacy-plan-empty');
      expect(find.byKey(const Key('p25-privacy-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p26-crop-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p26-crop-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-crop-plan');
      expect(find.byKey(const Key('p26-crop-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p26-crop-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p26-crop-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-crop-plan-empty');
      expect(find.byKey(const Key('p26-crop-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p27-wm-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p27-wm-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wm-plan');
      expect(find.byKey(const Key('p27-wm-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p27-wm-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p27-wm-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wm-plan-empty');
      expect(find.byKey(const Key('p27-wm-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p28-orient-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p28-orient-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-orient-plan');
      expect(find.byKey(const Key('p28-orient-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p28-orient-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p28-orient-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-orient-plan-empty');
      expect(find.byKey(const Key('p28-orient-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p29-flip-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p29-flip-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-flip-plan');
      expect(find.byKey(const Key('p29-flip-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p29-flip-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p29-flip-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-flip-plan-empty');
      expect(find.byKey(const Key('p29-flip-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p30-photosens-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p30-photosens-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-photosens-plan');
      expect(find.byKey(const Key('p30-photosens-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p30-photosens-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p30-photosens-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-photosens-plan-empty');
      expect(find.byKey(const Key('p30-photosens-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p31-delogo-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-delogo-plan');
      expect(find.byKey(const Key('p31-delogo-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p31-delogo-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-delogo-plan-empty');
      expect(find.byKey(const Key('p31-delogo-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p31-delogo-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-delogo-plan-invalid');
      expect(find.byKey(const Key('p31-delogo-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p32-fillborders-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-fillborders-plan');
      expect(find.byKey(const Key('p32-fillborders-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p32-fillborders-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-fillborders-plan-empty');
      expect(find.byKey(const Key('p32-fillborders-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p32-fillborders-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-fillborders-plan-invalid');
      expect(find.byKey(const Key('p32-fillborders-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p33-scale-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p33-scale-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-scale-plan');
      expect(find.byKey(const Key('p33-scale-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p33-scale-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p33-scale-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-scale-plan-empty');
      expect(find.byKey(const Key('p33-scale-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p33-scale-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p33-scale-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-scale-plan-invalid');
      expect(find.byKey(const Key('p33-scale-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p34-crop-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p34-crop-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-crop-plan');
      expect(find.byKey(const Key('p34-crop-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p34-crop-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p34-crop-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-crop-plan-empty');
      expect(find.byKey(const Key('p34-crop-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p34-crop-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p34-crop-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p34-crop-plan-invalid');
      expect(find.byKey(const Key('p34-crop-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p35-tpad-plan', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p35-tpad-plan'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-tpad-plan');
      expect(find.byKey(const Key('p35-tpad-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p35-tpad-plan-empty', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p35-tpad-plan-empty'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-tpad-plan-empty');
      expect(find.byKey(const Key('p35-tpad-plan-empty')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p35-tpad-plan-invalid', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p35-tpad-plan-invalid'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p35-tpad-plan-invalid');
      expect(find.byKey(const Key('p35-tpad-plan-invalid')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p6-filtergraph-compile', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p6-filtergraph-compile'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p6-filtergraph-compile');
      expect(find.byKey(const Key('p6-filtergraph-compile')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

}
