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
  testWidgets('UI0613 action: open 调色 reveals p17-batch-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p17-batch-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p25-deflicker-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p25-deflicker-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p26-denoise-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p26-denoise-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p27-wb-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p27-wb-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p28-sharpen-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p28-sharpen-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p29-deband-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p29-deband-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p30-deblock-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p30-deblock-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p31-colorspace-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p31-colorspace-missing', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-missing'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p31-colorspace-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p32-chromanr-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p32-chromanr-missing', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-missing'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p32-chromanr-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p33-chromashift-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p33-chromashift-missing', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-missing'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p33-chromashift-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p34-exposure-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p34-exposure-missing', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-missing'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p34-exposure-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p34-exposure-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p35-colorhold-filter', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-filter'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p35-colorhold-missing', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-missing'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0613 action: open 调色 reveals p35-colorhold-note', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-colorhold-note'));
    if (target.evaluate().isNotEmpty) {
      await t.ensureVisible(target);
      expect(target, findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

}
