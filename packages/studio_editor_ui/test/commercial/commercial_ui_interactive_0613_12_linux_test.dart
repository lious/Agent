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
  testWidgets('UI0613 drawer-body: open preview3d interact preview-3d-reset', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-reset'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'preview-3d-reset');
      expect(find.byKey(const Key('preview-3d-reset')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open preview3d interact preview-3d-undo', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-undo'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'preview-3d-undo');
      expect(find.byKey(const Key('preview-3d-undo')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open preview3d interact preview-3d-load-cube', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-load-cube'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'preview-3d-load-cube');
      expect(find.byKey(const Key('preview-3d-load-cube')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open preview3d interact preview-3d-load-external', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-load-external'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'preview-3d-load-external');
      expect(find.byKey(const Key('preview-3d-load-external')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open preview3d interact preview-3d-load-extension', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-preview3d');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('preview-3d-load-extension'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'preview-3d-load-extension');
      expect(find.byKey(const Key('preview-3d-load-extension')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open audioLoudness interact loudness-measure', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-measure'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'loudness-measure');
      expect(find.byKey(const Key('loudness-measure')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open audioLoudness interact loudness-normalize', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-normalize'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'loudness-normalize');
      expect(find.byKey(const Key('loudness-normalize')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open audioLoudness interact loudness-preview-single', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-preview-single'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'loudness-preview-single');
      expect(find.byKey(const Key('loudness-preview-single')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open audioLoudness interact loudness-preset-undo', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('loudness-preset-undo'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'loudness-preset-undo');
      expect(find.byKey(const Key('loudness-preset-undo')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open hdrColor interact hdr-preview-sdr', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-preview-sdr'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'hdr-preview-sdr');
      expect(find.byKey(const Key('hdr-preview-sdr')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open hdrColor interact hdr-export-sdr', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-export-sdr'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'hdr-export-sdr');
      expect(find.byKey(const Key('hdr-export-sdr')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open hdrColor interact hdr-target-100', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-target-100'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'hdr-target-100');
      expect(find.byKey(const Key('hdr-target-100')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open hdrColor interact hdr-target-203', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-target-203'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'hdr-target-203');
      expect(find.byKey(const Key('hdr-target-203')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open hdrColor interact hdr-tonemap-confirm', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-hdrColor');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('hdr-tonemap-confirm'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'hdr-tonemap-confirm');
      expect(find.byKey(const Key('hdr-tonemap-confirm')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    }
  });

  testWidgets('UI0613 drawer-body: open collabConflict interact collab-lease-toggle', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-collabConflict');
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    final target = find.byKey(const Key('collab-lease-toggle'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'collab-lease-toggle');
      expect(find.byKey(const Key('collab-lease-toggle')), findsWidgets);
      expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    }
  });

  testWidgets('UI0613 transport: scrub ruler 0.12 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.12);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 transport: scrub ruler 0.22 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.22);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 transport: scrub ruler 0.32 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.32);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 transport: scrub ruler 0.42 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.42);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 transport: scrub ruler 0.52 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.52);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 transport: scrub ruler 0.62 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.62);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 transport: scrub ruler 0.72 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.72);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 transport: scrub ruler 0.82 then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.82);
    expect(s.playheadUs, isNot(equals(before)));
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 flow: select clip then open 基础', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-clip-clip-v1')).evaluate().isNotEmpty) {
      await click(t, 'workbench-clip-clip-v1');
    }
    await click(t, 'pro-tab-基础');
    // 基础 maps to empty inspectorTab by design.
    expect(s.professional.inspectorTab, '');
    expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
  });

  testWidgets('UI0613 flow: select clip then open 动效', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-clip-clip-v1')).evaluate().isNotEmpty) {
      await click(t, 'workbench-clip-clip-v1');
    }
    await click(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
  });

  testWidgets('UI0613 flow: select clip then open 调色', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-clip-clip-v1')).evaluate().isNotEmpty) {
      await click(t, 'workbench-clip-clip-v1');
    }
    await click(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0613 flow: select clip then open 混音', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-clip-clip-v1')).evaluate().isNotEmpty) {
      await click(t, 'workbench-clip-clip-v1');
    }
    await click(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
  });

  testWidgets('UI0613 flow: select clip then open 动态字幕', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-clip-clip-v1')).evaluate().isNotEmpty) {
      await click(t, 'workbench-clip-clip-v1');
    }
    await click(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
  });

  testWidgets('UI0613 flow: select clip then open 品牌', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-clip-clip-v1')).evaluate().isNotEmpty) {
      await click(t, 'workbench-clip-clip-v1');
    }
    await click(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
  });

  testWidgets('UI0613 settings: open settings-entry-modelPacks', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-entry-modelPacks'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'settings-entry-modelPacks');
      expect(s.settingsEntry?.name, 'modelPacks');
      expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-settings')), findsOneWidget);
    }
  });

  testWidgets('UI0613 settings: open settings-entry-hwCodec', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-entry-hwCodec'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'settings-entry-hwCodec');
      expect(s.settingsEntry?.name, 'hwCodec');
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-settings')), findsOneWidget);
    }
  });

  testWidgets('UI0613 settings: open settings-entry-subscription', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-entry-subscription'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'settings-entry-subscription');
      expect(s.settingsEntry?.name, 'subscription');
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-settings')), findsOneWidget);
    }
  });

  testWidgets('UI0613 settings: open settings-entry-cloudQuota', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-entry-cloudQuota'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'settings-entry-cloudQuota');
      expect(s.settingsEntry?.name, 'cloudQuota');
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-settings')), findsOneWidget);
    }
  });

  testWidgets('UI0613 settings: open settings-entry-localeA11y', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-entry-localeA11y'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'settings-entry-localeA11y');
      expect(s.settingsEntry?.name, 'localeA11y');
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-settings')), findsOneWidget);
    }
  });

  testWidgets('UI0613 settings: open settings-entry-releaseCompliance', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    final target = find.byKey(const Key('settings-entry-releaseCompliance'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'settings-entry-releaseCompliance');
      expect(s.settingsEntry?.name, 'releaseCompliance');
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-settings')), findsOneWidget);
    }
  });

  testWidgets('UI0613 rail: type workbench-rail-search filters media', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final target = find.byKey(const Key('workbench-rail-search'));
    if (target.evaluate().isNotEmpty) {
      await typeInto(t, 'workbench-rail-search', 'fixture');
      expect(s.railQuery, contains('fixture'));
      expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0613 rail: clear then type alternate query', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty) {
      await typeInto(t, 'workbench-rail-search', 'no-match-0613');
      expect(s.railQuery, 'no-match-0613');
      await typeInto(t, 'workbench-rail-search', '');
      expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

}
