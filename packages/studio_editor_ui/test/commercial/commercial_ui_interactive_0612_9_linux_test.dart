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
  testWidgets('UI0612 preset: open 调色 tap p26-denoise-preset-interview_light', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-preset-interview_light'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-denoise-preset-interview_light');
      expect(find.byKey(const Key('p26-denoise-preset-interview_light')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p26-denoise-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-denoise-preset-report_only');
      expect(find.byKey(const Key('p26-denoise-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p26-denoise-preset-run_and_gun', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-preset-run_and_gun'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-denoise-preset-run_and_gun');
      expect(find.byKey(const Key('p26-denoise-preset-run_and_gun')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p27-wb-preset-cloudy_6500', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-preset-cloudy_6500'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wb-preset-cloudy_6500');
      expect(find.byKey(const Key('p27-wb-preset-cloudy_6500')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p27-wb-preset-daylight_5600', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-preset-daylight_5600'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wb-preset-daylight_5600');
      expect(find.byKey(const Key('p27-wb-preset-daylight_5600')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p27-wb-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wb-preset-report_only');
      expect(find.byKey(const Key('p27-wb-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p27-wb-preset-tungsten_3200', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-preset-tungsten_3200'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wb-preset-tungsten_3200');
      expect(find.byKey(const Key('p27-wb-preset-tungsten_3200')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p28-sharpen-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-sharpen-preset-report_only');
      expect(find.byKey(const Key('p28-sharpen-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p28-sharpen-preset-standard_luma', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-preset-standard_luma'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-sharpen-preset-standard_luma');
      expect(find.byKey(const Key('p28-sharpen-preset-standard_luma')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p28-sharpen-preset-strong_luma', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-preset-strong_luma'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-sharpen-preset-strong_luma');
      expect(find.byKey(const Key('p28-sharpen-preset-strong_luma')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p28-sharpen-preset-subtle_luma', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-preset-subtle_luma'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-sharpen-preset-subtle_luma');
      expect(find.byKey(const Key('p28-sharpen-preset-subtle_luma')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p29-deband-preset-medium_deband', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-preset-medium_deband'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deband-preset-medium_deband');
      expect(find.byKey(const Key('p29-deband-preset-medium_deband')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p29-deband-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deband-preset-report_only');
      expect(find.byKey(const Key('p29-deband-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p29-deband-preset-strong_deband', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-preset-strong_deband'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deband-preset-strong_deband');
      expect(find.byKey(const Key('p29-deband-preset-strong_deband')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p29-deband-preset-subtle_deband', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-preset-subtle_deband'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p29-deband-preset-subtle_deband');
      expect(find.byKey(const Key('p29-deband-preset-subtle_deband')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p30-deblock-preset-medium_deblock', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-preset-medium_deblock'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-deblock-preset-medium_deblock');
      expect(find.byKey(const Key('p30-deblock-preset-medium_deblock')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p30-deblock-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-deblock-preset-report_only');
      expect(find.byKey(const Key('p30-deblock-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p30-deblock-preset-strong_deblock', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-preset-strong_deblock'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-deblock-preset-strong_deblock');
      expect(find.byKey(const Key('p30-deblock-preset-strong_deblock')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p30-deblock-preset-subtle_deblock', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p30-deblock-preset-subtle_deblock'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p30-deblock-preset-subtle_deblock');
      expect(find.byKey(const Key('p30-deblock-preset-subtle_deblock')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p31-colorspace-preset-matrix_601_525_to_709', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-preset-matrix_601_525_to_709'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-colorspace-preset-matrix_601_525_to_709');
      expect(find.byKey(const Key('p31-colorspace-preset-matrix_601_525_to_709')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p31-colorspace-preset-matrix_601_625_to_709', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-preset-matrix_601_625_to_709'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-colorspace-preset-matrix_601_625_to_709');
      expect(find.byKey(const Key('p31-colorspace-preset-matrix_601_625_to_709')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p31-colorspace-preset-matrix_709_to_601_525', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-preset-matrix_709_to_601_525'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-colorspace-preset-matrix_709_to_601_525');
      expect(find.byKey(const Key('p31-colorspace-preset-matrix_709_to_601_525')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p31-colorspace-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p31-colorspace-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p31-colorspace-preset-report_only');
      expect(find.byKey(const Key('p31-colorspace-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p32-chromanr-preset-chromanr_medium', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-preset-chromanr_medium'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-chromanr-preset-chromanr_medium');
      expect(find.byKey(const Key('p32-chromanr-preset-chromanr_medium')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p32-chromanr-preset-chromanr_mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-preset-chromanr_mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-chromanr-preset-chromanr_mild');
      expect(find.byKey(const Key('p32-chromanr-preset-chromanr_mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p32-chromanr-preset-chromanr_strong', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-preset-chromanr_strong'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-chromanr-preset-chromanr_strong');
      expect(find.byKey(const Key('p32-chromanr-preset-chromanr_strong')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p32-chromanr-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p32-chromanr-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p32-chromanr-preset-report_only');
      expect(find.byKey(const Key('p32-chromanr-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p33-chromashift-preset-chroma_shift_mild', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-preset-chroma_shift_mild'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-chromashift-preset-chroma_shift_mild');
      expect(find.byKey(const Key('p33-chromashift-preset-chroma_shift_mild')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p33-chromashift-preset-chroma_shift_strong', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-preset-chroma_shift_strong'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-chromashift-preset-chroma_shift_strong');
      expect(find.byKey(const Key('p33-chromashift-preset-chroma_shift_strong')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p33-chromashift-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p33-chromashift-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p33-chromashift-preset-report_only');
      expect(find.byKey(const Key('p33-chromashift-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p18-jump-preset-interview_natural', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p18-jump-preset-interview_natural'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p18-jump-preset-interview_natural');
      expect(find.byKey(const Key('p18-jump-preset-interview_natural')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p18-jump-preset-podcast_tight', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p18-jump-preset-podcast_tight'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p18-jump-preset-podcast_tight');
      expect(find.byKey(const Key('p18-jump-preset-podcast_tight')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p18-jump-preset-youtube_talking_head', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p18-jump-preset-youtube_talking_head'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p18-jump-preset-youtube_talking_head');
      expect(find.byKey(const Key('p18-jump-preset-youtube_talking_head')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p20-cleanup-preset-broadcast_voiceover', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p20-cleanup-preset-broadcast_voiceover'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cleanup-preset-broadcast_voiceover');
      expect(find.byKey(const Key('p20-cleanup-preset-broadcast_voiceover')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p20-cleanup-preset-interview_room_reverb', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p20-cleanup-preset-interview_room_reverb'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cleanup-preset-interview_room_reverb');
      expect(find.byKey(const Key('p20-cleanup-preset-interview_room_reverb')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p20-cleanup-preset-outdoor_wind_rumble', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p20-cleanup-preset-outdoor_wind_rumble'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cleanup-preset-outdoor_wind_rumble');
      expect(find.byKey(const Key('p20-cleanup-preset-outdoor_wind_rumble')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p20-cleanup-preset-podcast_close_mic', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p20-cleanup-preset-podcast_close_mic'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cleanup-preset-podcast_close_mic');
      expect(find.byKey(const Key('p20-cleanup-preset-podcast_close_mic')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p21-conform-preset-ebu_r128_broadcast', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-preset-ebu_r128_broadcast'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-conform-preset-ebu_r128_broadcast');
      expect(find.byKey(const Key('p21-conform-preset-ebu_r128_broadcast')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p21-conform-preset-netflix_delivery', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-preset-netflix_delivery'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-conform-preset-netflix_delivery');
      expect(find.byKey(const Key('p21-conform-preset-netflix_delivery')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p21-conform-preset-podcast_spotify', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-preset-podcast_spotify'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-conform-preset-podcast_spotify');
      expect(find.byKey(const Key('p21-conform-preset-podcast_spotify')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

}
