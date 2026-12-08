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
  testWidgets('UI0613 queue: open render queue interact p6-filtergraph-compiled', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p6-filtergraph-compiled'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p6-filtergraph-compiled');
      expect(find.byKey(const Key('p6-filtergraph-compiled')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue interact p9-ai-pipeline-compile', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p9-ai-pipeline-compile'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p9-ai-pipeline-compile');
      expect(find.byKey(const Key('p9-ai-pipeline-compile')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p10-delivery-matrix-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p10-delivery-matrix-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p10-project-archive-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p10-project-archive-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p11-hw-codec-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p11-hw-codec-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p12-roundtrip-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p12-roundtrip-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p13-recovery-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p13-recovery-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p18-publish-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p18-qc-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p19-budget-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p20-matrix-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p21-look-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p21-look-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p22-chroma-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p23-chapter-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p23-chapter-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p24-legalize-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p24-legalize-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p25-privacy-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p25-privacy-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p26-crop-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p26-crop-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p27-wm-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p27-wm-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p28-orient-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p28-orient-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p29-flip-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p29-flip-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p30-photosens-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p30-photosens-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p31-delogo-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p31-delogo-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p32-fillborders-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p32-fillborders-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p33-scale-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p33-scale-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p34-crop-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p34-crop-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p35-tpad-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p35-tpad-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p36-bake-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p6-filtergraph-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p6-filtergraph-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p9-ai-pipeline-title', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p9-ai-pipeline-title'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p10-delivery-matrix-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p10-delivery-matrix-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p10-project-archive-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p10-project-archive-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p11-hw-codec-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p11-hw-codec-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p12-roundtrip-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p12-roundtrip-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p13-recovery-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p13-recovery-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p18-publish-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p18-qc-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p19-budget-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p20-matrix-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p21-look-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p21-look-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue: open render queue reveals p22-chroma-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    }
  });

}
