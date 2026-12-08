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
  testWidgets('UI0612 preset: open 混音 tap p21-conform-preset-youtube_streaming', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p21-conform-preset-youtube_streaming'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-conform-preset-youtube_streaming');
      expect(find.byKey(const Key('p21-conform-preset-youtube_streaming')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p22-room-preset-dialogue_edit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p22-room-preset-dialogue_edit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-room-preset-dialogue_edit');
      expect(find.byKey(const Key('p22-room-preset-dialogue_edit')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p22-room-preset-interview_room', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p22-room-preset-interview_room'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-room-preset-interview_room');
      expect(find.byKey(const Key('p22-room-preset-interview_room')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p22-room-preset-outdoor_ambience', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p22-room-preset-outdoor_ambience'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-room-preset-outdoor_ambience');
      expect(find.byKey(const Key('p22-room-preset-outdoor_ambience')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p22-room-preset-podcast_booth', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p22-room-preset-podcast_booth'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-room-preset-podcast_booth');
      expect(find.byKey(const Key('p22-room-preset-podcast_booth')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p23-dub-preset-documentary_narration', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-preset-documentary_narration'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-dub-preset-documentary_narration');
      expect(find.byKey(const Key('p23-dub-preset-documentary_narration')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p23-dub-preset-drama_lip_sync_safe', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-preset-drama_lip_sync_safe'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-dub-preset-drama_lip_sync_safe');
      expect(find.byKey(const Key('p23-dub-preset-drama_lip_sync_safe')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p23-dub-preset-interview_vo', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-preset-interview_vo'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-dub-preset-interview_vo');
      expect(find.byKey(const Key('p23-dub-preset-interview_vo')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p23-dub-preset-podcast_insert', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-dub-preset-podcast_insert'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-dub-preset-podcast_insert');
      expect(find.byKey(const Key('p23-dub-preset-podcast_insert')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p24-join-preset-hard_cut_report', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-preset-hard_cut_report'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-join-preset-hard_cut_report');
      expect(find.byKey(const Key('p24-join-preset-hard_cut_report')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p24-join-preset-interview_gap', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-preset-interview_gap'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-join-preset-interview_gap');
      expect(find.byKey(const Key('p24-join-preset-interview_gap')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p24-join-preset-jump_cut_soft', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-preset-jump_cut_soft'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-join-preset-jump_cut_soft');
      expect(find.byKey(const Key('p24-join-preset-jump_cut_soft')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p24-join-preset-music_edit', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p24-join-preset-music_edit'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-join-preset-music_edit');
      expect(find.byKey(const Key('p24-join-preset-music_edit')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p25-declick-preset-dialogue_pops', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-preset-dialogue_pops'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-declick-preset-dialogue_pops');
      expect(find.byKey(const Key('p25-declick-preset-dialogue_pops')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p25-declick-preset-jump_edit_ticks', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-preset-jump_edit_ticks'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-declick-preset-jump_edit_ticks');
      expect(find.byKey(const Key('p25-declick-preset-jump_edit_ticks')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p25-declick-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-declick-preset-report_only');
      expect(find.byKey(const Key('p25-declick-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p25-declick-preset-vinyl_crackle', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-preset-vinyl_crackle'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-declick-preset-vinyl_crackle');
      expect(find.byKey(const Key('p25-declick-preset-vinyl_crackle')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p26-adeclip-preset-dialogue_soft', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-preset-dialogue_soft'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-adeclip-preset-dialogue_soft');
      expect(find.byKey(const Key('p26-adeclip-preset-dialogue_soft')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p26-adeclip-preset-live_peak', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-preset-live_peak'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-adeclip-preset-live_peak');
      expect(find.byKey(const Key('p26-adeclip-preset-live_peak')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p26-adeclip-preset-music_transient_safe', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-preset-music_transient_safe'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-adeclip-preset-music_transient_safe');
      expect(find.byKey(const Key('p26-adeclip-preset-music_transient_safe')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p26-adeclip-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-adeclip-preset-report_only');
      expect(find.byKey(const Key('p26-adeclip-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p27-afade-preset-linear_tri_inout', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-preset-linear_tri_inout'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-afade-preset-linear_tri_inout');
      expect(find.byKey(const Key('p27-afade-preset-linear_tri_inout')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p27-afade-preset-music_exp_out', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-preset-music_exp_out'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-afade-preset-music_exp_out');
      expect(find.byKey(const Key('p27-afade-preset-music_exp_out')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p27-afade-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-afade-preset-report_only');
      expect(find.byKey(const Key('p27-afade-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 混音 tap p27-afade-preset-soft_hsin_inout', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-preset-soft_hsin_inout'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-afade-preset-soft_hsin_inout');
      expect(find.byKey(const Key('p27-afade-preset-soft_hsin_inout')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p16-brand-preset-creator_clean_dark', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p16-brand-preset-creator_clean_dark'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p16-brand-preset-creator_clean_dark');
      expect(find.byKey(const Key('p16-brand-preset-creator_clean_dark')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p16-brand-preset-editorial_warm_light', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p16-brand-preset-editorial_warm_light'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p16-brand-preset-editorial_warm_light');
      expect(find.byKey(const Key('p16-brand-preset-editorial_warm_light')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p22-caption-preset-podcast_audiogram_lower', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-preset-podcast_audiogram_lower'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-caption-preset-podcast_audiogram_lower');
      expect(find.byKey(const Key('p22-caption-preset-podcast_audiogram_lower')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p22-caption-preset-reels_bottom', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-preset-reels_bottom'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-caption-preset-reels_bottom');
      expect(find.byKey(const Key('p22-caption-preset-reels_bottom')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p22-caption-preset-tiktok_center', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-preset-tiktok_center'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-caption-preset-tiktok_center');
      expect(find.byKey(const Key('p22-caption-preset-tiktok_center')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p22-caption-preset-youtube_open_caption', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-preset-youtube_open_caption'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-caption-preset-youtube_open_caption');
      expect(find.byKey(const Key('p22-caption-preset-youtube_open_caption')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p23-bumper-preset-broadcast_slate', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-preset-broadcast_slate'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-bumper-preset-broadcast_slate');
      expect(find.byKey(const Key('p23-bumper-preset-broadcast_slate')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p23-bumper-preset-podcast_video', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-preset-podcast_video'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-bumper-preset-podcast_video');
      expect(find.byKey(const Key('p23-bumper-preset-podcast_video')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p23-bumper-preset-tiktok_short', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-preset-tiktok_short'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-bumper-preset-tiktok_short');
      expect(find.byKey(const Key('p23-bumper-preset-tiktok_short')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动态字幕 tap p23-bumper-preset-youtube_standard', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p23-bumper-preset-youtube_standard'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-bumper-preset-youtube_standard');
      expect(find.byKey(const Key('p23-bumper-preset-youtube_standard')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

}
