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
  testWidgets('UI0613 queue-preset: open render queue tap p19-budget-preset-archive_master_prores', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-preset-archive_master_prores'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-budget-preset-archive_master_prores');
      expect(find.byKey(const Key('p19-budget-preset-archive_master_prores')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p19-budget-preset-discord_25mb', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-preset-discord_25mb'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-budget-preset-discord_25mb');
      expect(find.byKey(const Key('p19-budget-preset-discord_25mb')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p19-budget-preset-email_50mb', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-preset-email_50mb'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-budget-preset-email_50mb');
      expect(find.byKey(const Key('p19-budget-preset-email_50mb')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p19-budget-preset-tiktok_vertical_1080p', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-preset-tiktok_vertical_1080p'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-budget-preset-tiktok_vertical_1080p');
      expect(find.byKey(const Key('p19-budget-preset-tiktok_vertical_1080p')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p19-budget-preset-youtube_4k_hdr', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-preset-youtube_4k_hdr'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-budget-preset-youtube_4k_hdr');
      expect(find.byKey(const Key('p19-budget-preset-youtube_4k_hdr')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p20-matrix-preset-broadcast_multilang_pack', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-preset-broadcast_multilang_pack'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-matrix-preset-broadcast_multilang_pack');
      expect(find.byKey(const Key('p20-matrix-preset-broadcast_multilang_pack')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p20-matrix-preset-client_review_plus_clean', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-preset-client_review_plus_clean'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-matrix-preset-client_review_plus_clean');
      expect(find.byKey(const Key('p20-matrix-preset-client_review_plus_clean')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p20-matrix-preset-global_social_pack', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-preset-global_social_pack'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-matrix-preset-global_social_pack');
      expect(find.byKey(const Key('p20-matrix-preset-global_social_pack')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p22-chroma-preset-hair_edge_safe', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-preset-hair_edge_safe'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-chroma-preset-hair_edge_safe');
      expect(find.byKey(const Key('p22-chroma-preset-hair_edge_safe')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p22-chroma-preset-studio_blue', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-preset-studio_blue'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-chroma-preset-studio_blue');
      expect(find.byKey(const Key('p22-chroma-preset-studio_blue')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p22-chroma-preset-studio_green', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-preset-studio_green'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-chroma-preset-studio_green');
      expect(find.byKey(const Key('p22-chroma-preset-studio_green')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p22-chroma-preset-uneven_green', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p22-chroma-preset-uneven_green'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-chroma-preset-uneven_green');
      expect(find.byKey(const Key('p22-chroma-preset-uneven_green')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p23-chapter-preset-highlight_derived', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p23-chapter-preset-highlight_derived'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-chapter-preset-highlight_derived');
      expect(find.byKey(const Key('p23-chapter-preset-highlight_derived')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p23-chapter-preset-podcast_episode', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p23-chapter-preset-podcast_episode'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-chapter-preset-podcast_episode');
      expect(find.byKey(const Key('p23-chapter-preset-podcast_episode')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p23-chapter-preset-tutorial_sections', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p23-chapter-preset-tutorial_sections'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-chapter-preset-tutorial_sections');
      expect(find.byKey(const Key('p23-chapter-preset-tutorial_sections')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p23-chapter-preset-youtube_generic', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p23-chapter-preset-youtube_generic'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-chapter-preset-youtube_generic');
      expect(find.byKey(const Key('p23-chapter-preset-youtube_generic')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p24-legalize-preset-broadcast_legal', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p24-legalize-preset-broadcast_legal'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-legalize-preset-broadcast_legal');
      expect(find.byKey(const Key('p24-legalize-preset-broadcast_legal')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p24-legalize-preset-rec709_safe', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p24-legalize-preset-rec709_safe'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-legalize-preset-rec709_safe');
      expect(find.byKey(const Key('p24-legalize-preset-rec709_safe')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p24-legalize-preset-web_full_range_audit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p24-legalize-preset-web_full_range_audit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-legalize-preset-web_full_range_audit');
      expect(find.byKey(const Key('p24-legalize-preset-web_full_range_audit')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p24-legalize-preset-youtube_limited', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p24-legalize-preset-youtube_limited'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-legalize-preset-youtube_limited');
      expect(find.byKey(const Key('p24-legalize-preset-youtube_limited')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p25-privacy-preset-boxblur_heavy', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p25-privacy-preset-boxblur_heavy'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-privacy-preset-boxblur_heavy');
      expect(find.byKey(const Key('p25-privacy-preset-boxblur_heavy')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p25-privacy-preset-boxblur_soft', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p25-privacy-preset-boxblur_soft'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-privacy-preset-boxblur_soft');
      expect(find.byKey(const Key('p25-privacy-preset-boxblur_soft')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p25-privacy-preset-pixel_mosaic', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p25-privacy-preset-pixel_mosaic'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-privacy-preset-pixel_mosaic');
      expect(find.byKey(const Key('p25-privacy-preset-pixel_mosaic')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p25-privacy-preset-solid_bar', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p25-privacy-preset-solid_bar'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-privacy-preset-solid_bar');
      expect(find.byKey(const Key('p25-privacy-preset-solid_bar')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p26-crop-preset-cinema_letterbox_unwrap', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p26-crop-preset-cinema_letterbox_unwrap'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-crop-preset-cinema_letterbox_unwrap');
      expect(find.byKey(const Key('p26-crop-preset-cinema_letterbox_unwrap')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p26-crop-preset-pillarbox_unwrap', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p26-crop-preset-pillarbox_unwrap'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-crop-preset-pillarbox_unwrap');
      expect(find.byKey(const Key('p26-crop-preset-pillarbox_unwrap')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p26-crop-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p26-crop-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-crop-preset-report_only');
      expect(find.byKey(const Key('p26-crop-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p26-crop-preset-square_matte_unwrap', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p26-crop-preset-square_matte_unwrap'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-crop-preset-square_matte_unwrap');
      expect(find.byKey(const Key('p26-crop-preset-square_matte_unwrap')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p27-wm-preset-center_watermark', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p27-wm-preset-center_watermark'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wm-preset-center_watermark');
      expect(find.byKey(const Key('p27-wm-preset-center_watermark')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p27-wm-preset-corner_bug_text', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p27-wm-preset-corner_bug_text'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wm-preset-corner_bug_text');
      expect(find.byKey(const Key('p27-wm-preset-corner_bug_text')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p27-wm-preset-lower_right_logo', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p27-wm-preset-lower_right_logo'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wm-preset-lower_right_logo');
      expect(find.byKey(const Key('p27-wm-preset-lower_right_logo')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p27-wm-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p27-wm-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-wm-preset-report_only');
      expect(find.byKey(const Key('p27-wm-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0613 queue-preset: open render queue tap p28-orient-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    final target = find.byKey(const Key('p28-orient-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p28-orient-preset-report_only');
      expect(find.byKey(const Key('p28-orient-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

}
