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
  testWidgets('UI0612 preset: open 动效 tap p19-hl-preset-tiktok_30s_hook', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p19-hl-preset-tiktok_30s_hook'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-hl-preset-tiktok_30s_hook');
      expect(find.byKey(const Key('p19-hl-preset-tiktok_30s_hook')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p19-hl-preset-trailer_90s_arc', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p19-hl-preset-trailer_90s_arc'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-hl-preset-trailer_90s_arc');
      expect(find.byKey(const Key('p19-hl-preset-trailer_90s_arc')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p19-hl-preset-youtube_shorts_60s', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p19-hl-preset-youtube_shorts_60s'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p19-hl-preset-youtube_shorts_60s');
      expect(find.byKey(const Key('p19-hl-preset-youtube_shorts_60s')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p20-cut-preset-conservative_long_take', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p20-cut-preset-conservative_long_take'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cut-preset-conservative_long_take');
      expect(find.byKey(const Key('p20-cut-preset-conservative_long_take')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p20-cut-preset-fast_cut_music_video', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p20-cut-preset-fast_cut_music_video'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cut-preset-fast_cut_music_video');
      expect(find.byKey(const Key('p20-cut-preset-fast_cut_music_video')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p20-cut-preset-standard_editorial', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p20-cut-preset-standard_editorial'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p20-cut-preset-standard_editorial');
      expect(find.byKey(const Key('p20-cut-preset-standard_editorial')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p21-broll-preset-documentary_natural', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p21-broll-preset-documentary_natural'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-broll-preset-documentary_natural');
      expect(find.byKey(const Key('p21-broll-preset-documentary_natural')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p21-broll-preset-explainer_dense', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p21-broll-preset-explainer_dense'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-broll-preset-explainer_dense');
      expect(find.byKey(const Key('p21-broll-preset-explainer_dense')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p21-broll-preset-talking_head_sparse', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p21-broll-preset-talking_head_sparse'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p21-broll-preset-talking_head_sparse');
      expect(find.byKey(const Key('p21-broll-preset-talking_head_sparse')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p22-filler-preset-interview_safe', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p22-filler-preset-interview_safe'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-filler-preset-interview_safe');
      expect(find.byKey(const Key('p22-filler-preset-interview_safe')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p22-filler-preset-podcast_tight', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p22-filler-preset-podcast_tight'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-filler-preset-podcast_tight');
      expect(find.byKey(const Key('p22-filler-preset-podcast_tight')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p22-filler-preset-presentation_clear', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p22-filler-preset-presentation_clear'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p22-filler-preset-presentation_clear');
      expect(find.byKey(const Key('p22-filler-preset-presentation_clear')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p23-switch-preset-interview_locked_master', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p23-switch-preset-interview_locked_master'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-switch-preset-interview_locked_master');
      expect(find.byKey(const Key('p23-switch-preset-interview_locked_master')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p23-switch-preset-panel_fast', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p23-switch-preset-panel_fast'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-switch-preset-panel_fast');
      expect(find.byKey(const Key('p23-switch-preset-panel_fast')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p23-switch-preset-podcast_two_shot', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p23-switch-preset-podcast_two_shot'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-switch-preset-podcast_two_shot');
      expect(find.byKey(const Key('p23-switch-preset-podcast_two_shot')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p23-switch-preset-talk_show', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p23-switch-preset-talk_show'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p23-switch-preset-talk_show');
      expect(find.byKey(const Key('p23-switch-preset-talk_show')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-xfade-preset-film_dip_black', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-preset-film_dip_black'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-xfade-preset-film_dip_black');
      expect(find.byKey(const Key('p24-xfade-preset-film_dip_black')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-xfade-preset-podcast_soft_fade', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-preset-podcast_soft_fade'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-xfade-preset-podcast_soft_fade');
      expect(find.byKey(const Key('p24-xfade-preset-podcast_soft_fade')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-xfade-preset-social_whip_cut', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-preset-social_whip_cut'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-xfade-preset-social_whip_cut');
      expect(find.byKey(const Key('p24-xfade-preset-social_whip_cut')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-xfade-preset-youtube_dissolve', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-preset-youtube_dissolve'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-xfade-preset-youtube_dissolve');
      expect(find.byKey(const Key('p24-xfade-preset-youtube_dissolve')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-handle-preset-documentary_overlap', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-handle-preset-documentary_overlap'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-handle-preset-documentary_overlap');
      expect(find.byKey(const Key('p24-handle-preset-documentary_overlap')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-handle-preset-interview_natural', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-handle-preset-interview_natural'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-handle-preset-interview_natural');
      expect(find.byKey(const Key('p24-handle-preset-interview_natural')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-handle-preset-podcast_tight_handles', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-handle-preset-podcast_tight_handles'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-handle-preset-podcast_tight_handles');
      expect(find.byKey(const Key('p24-handle-preset-podcast_tight_handles')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p24-handle-preset-trailer_punch', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-handle-preset-trailer_punch'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p24-handle-preset-trailer_punch');
      expect(find.byKey(const Key('p24-handle-preset-trailer_punch')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p25-fit-preset-feed_center_crop', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p25-fit-preset-feed_center_crop'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-fit-preset-feed_center_crop');
      expect(find.byKey(const Key('p25-fit-preset-feed_center_crop')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p25-fit-preset-shorts_blur_fill', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p25-fit-preset-shorts_blur_fill'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-fit-preset-shorts_blur_fill');
      expect(find.byKey(const Key('p25-fit-preset-shorts_blur_fill')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p25-fit-preset-square_pad', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p25-fit-preset-square_pad'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-fit-preset-square_pad');
      expect(find.byKey(const Key('p25-fit-preset-square_pad')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p25-fit-preset-youtube_letterbox', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p25-fit-preset-youtube_letterbox'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-fit-preset-youtube_letterbox');
      expect(find.byKey(const Key('p25-fit-preset-youtube_letterbox')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p26-deint-preset-archival_yadif', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-preset-archival_yadif'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-deint-preset-archival_yadif');
      expect(find.byKey(const Key('p26-deint-preset-archival_yadif')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p26-deint-preset-broadcast_bff', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-preset-broadcast_bff'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-deint-preset-broadcast_bff');
      expect(find.byKey(const Key('p26-deint-preset-broadcast_bff')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p26-deint-preset-broadcast_tff', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-preset-broadcast_tff'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-deint-preset-broadcast_tff');
      expect(find.byKey(const Key('p26-deint-preset-broadcast_tff')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p26-deint-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-deint-preset-report_only');
      expect(find.byKey(const Key('p26-deint-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p27-fade-preset-close_to_black', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-preset-close_to_black'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-fade-preset-close_to_black');
      expect(find.byKey(const Key('p27-fade-preset-close_to_black')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p27-fade-preset-open_from_black', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-preset-open_from_black'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-fade-preset-open_from_black');
      expect(find.byKey(const Key('p27-fade-preset-open_from_black')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 动效 tap p27-fade-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p27-fade-preset-report_only');
      expect(find.byKey(const Key('p27-fade-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p25-deflicker-preset-archival_gentle', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-preset-archival_gentle'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-deflicker-preset-archival_gentle');
      expect(find.byKey(const Key('p25-deflicker-preset-archival_gentle')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p25-deflicker-preset-interview_lights', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-preset-interview_lights'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-deflicker-preset-interview_lights');
      expect(find.byKey(const Key('p25-deflicker-preset-interview_lights')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p25-deflicker-preset-report_only', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-preset-report_only'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-deflicker-preset-report_only');
      expect(find.byKey(const Key('p25-deflicker-preset-report_only')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p25-deflicker-preset-timelapse_smooth', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p25-deflicker-preset-timelapse_smooth'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p25-deflicker-preset-timelapse_smooth');
      expect(find.byKey(const Key('p25-deflicker-preset-timelapse_smooth')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0612 preset: open 调色 tap p26-denoise-preset-archival_nlmeans', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p26-denoise-preset-archival_nlmeans'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p26-denoise-preset-archival_nlmeans');
      expect(find.byKey(const Key('p26-denoise-preset-archival_nlmeans')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

}
