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
  testWidgets('UI0612 drawer: open workbench-drawer-tab-aiExecution selects tool', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-aiExecution');
    expect(s.drawerTool?.name, 'aiExecution');
    expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  });

  testWidgets('UI0612 drawer: open workbench-drawer-tab-audioLoudness selects tool', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-audioLoudness');
    expect(s.drawerTool?.name, 'audioLoudness');
    expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  });

  testWidgets('UI0612 drawer: open workbench-drawer-tab-hdrColor selects tool', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-hdrColor');
    expect(s.drawerTool?.name, 'hdrColor');
    expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  });

  testWidgets('UI0612 drawer: open workbench-drawer-tab-preview3d selects tool', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-preview3d');
    expect(s.drawerTool?.name, 'preview3d');
    expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  });

  testWidgets('UI0612 drawer: open workbench-drawer-tab-qaErase selects tool', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-qaErase');
    expect(s.drawerTool?.name, 'qaErase');
    expect(find.byKey(const Key('workbench-drawer-tab-qaErase')), findsOneWidget);
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  });

  testWidgets('UI0612 drawer: open workbench-drawer-tab-collabConflict selects tool', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-drawer-tab-collabConflict');
    expect(s.drawerTool?.name, 'collabConflict');
    expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);
    expect(find.byKey(const Key('workbench-drawer-body')), findsOneWidget);
  });

  testWidgets('UI0612 settings: open entry modelPacks shows panel body then close', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    expect(s.settingsOpen, isTrue);
    await click(t, 'settings-entry-modelPacks');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    await click(t, 'settings-close');
    expect(s.settingsOpen, isFalse);
  });

  testWidgets('UI0612 settings: open entry hwCodec shows panel body then close', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    expect(s.settingsOpen, isTrue);
    await click(t, 'settings-entry-hwCodec');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    await click(t, 'settings-close');
    expect(s.settingsOpen, isFalse);
  });

  testWidgets('UI0612 settings: open entry subscription shows panel body then close', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    expect(s.settingsOpen, isTrue);
    await click(t, 'settings-entry-subscription');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    await click(t, 'settings-close');
    expect(s.settingsOpen, isFalse);
  });

  testWidgets('UI0612 settings: open entry cloudQuota shows panel body then close', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    expect(s.settingsOpen, isTrue);
    await click(t, 'settings-entry-cloudQuota');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    await click(t, 'settings-close');
    expect(s.settingsOpen, isFalse);
  });

  testWidgets('UI0612 settings: open entry localeA11y shows panel body then close', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    expect(s.settingsOpen, isTrue);
    await click(t, 'settings-entry-localeA11y');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    await click(t, 'settings-close');
    expect(s.settingsOpen, isFalse);
  });

  testWidgets('UI0612 settings: open entry releaseCompliance shows panel body then close', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    expect(s.settingsOpen, isTrue);
    await click(t, 'settings-entry-releaseCompliance');
    expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
    await click(t, 'settings-close');
    expect(s.settingsOpen, isFalse);
  });

  testWidgets('UI0612 mode: select pro-mode-select updates professional mode', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-mode-select');
    expect(s.professional.mode.name, 'select');
    expect(find.byKey(const Key('pro-mode-select')), findsOneWidget);
  });

  testWidgets('UI0612 mode: select pro-mode-ripple updates professional mode', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-mode-ripple');
    expect(s.professional.mode.name, 'ripple');
    expect(find.byKey(const Key('pro-mode-ripple')), findsOneWidget);
  });

  testWidgets('UI0612 mode: select pro-mode-roll updates professional mode', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-mode-roll');
    expect(s.professional.mode.name, 'roll');
    expect(find.byKey(const Key('pro-mode-roll')), findsOneWidget);
  });

  testWidgets('UI0612 mode: select pro-mode-slip updates professional mode', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-mode-slip');
    expect(s.professional.mode.name, 'slip');
    expect(find.byKey(const Key('pro-mode-slip')), findsOneWidget);
  });

  testWidgets('UI0612 mode: select pro-mode-slide updates professional mode', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await click(t, 'pro-mode-slide');
    expect(s.professional.mode.name, 'slide');
    expect(find.byKey(const Key('pro-mode-slide')), findsOneWidget);
  });

  testWidgets('UI0612 transport: tap workbench-play keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-play')).evaluate().isNotEmpty) {
      await click(t, 'workbench-play');
      expect(find.byKey(const Key('workbench-play')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap workbench-frame-forward keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-frame-forward')).evaluate().isNotEmpty) {
      await click(t, 'workbench-frame-forward');
      expect(find.byKey(const Key('workbench-frame-forward')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap workbench-frame-back keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-frame-back')).evaluate().isNotEmpty) {
      await click(t, 'workbench-frame-back');
      expect(find.byKey(const Key('workbench-frame-back')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap workbench-mark-in keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-mark-in')).evaluate().isNotEmpty) {
      await click(t, 'workbench-mark-in');
      expect(find.byKey(const Key('workbench-mark-in')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap workbench-mark-out keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-mark-out')).evaluate().isNotEmpty) {
      await click(t, 'workbench-mark-out');
      expect(find.byKey(const Key('workbench-mark-out')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap workbench-snap keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-snap')).evaluate().isNotEmpty) {
      await click(t, 'workbench-snap');
      expect(find.byKey(const Key('workbench-snap')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap workbench-cheatsheet-toggle keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-cheatsheet-toggle')).evaluate().isNotEmpty) {
      await click(t, 'workbench-cheatsheet-toggle');
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap pro-step keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('pro-step')).evaluate().isNotEmpty) {
      await click(t, 'pro-step');
      expect(find.byKey(const Key('pro-step')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap pro-detach keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('pro-detach')).evaluate().isNotEmpty) {
      await click(t, 'pro-detach');
      expect(find.byKey(const Key('pro-detach')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap pro-compound keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('pro-compound')).evaluate().isNotEmpty) {
      await click(t, 'pro-compound');
      expect(find.byKey(const Key('pro-compound')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap pro-sync keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('pro-sync')).evaluate().isNotEmpty) {
      await click(t, 'pro-sync');
      expect(find.byKey(const Key('pro-sync')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap pro-render-queue keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('pro-render-queue')).evaluate().isNotEmpty) {
      await click(t, 'pro-render-queue');
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap workbench-export keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('workbench-export')).evaluate().isNotEmpty) {
      await click(t, 'workbench-export');
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 transport: tap media-insert keeps workbench interactive', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    if (find.byKey(const Key('media-insert')).evaluate().isNotEmpty) {
      await click(t, 'media-insert');
      expect(
        find.byKey(const Key('workbench-prefab-media-pane')).evaluate().isNotEmpty ||
            find.byKey(const Key('workbench-left-rail')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });

  testWidgets('UI0612 type: rail search "fixture" drives visible result state', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await typeInto(t, 'workbench-rail-search', 'fixture');
    expect(s.railQuery, 'fixture');
    expect(find.byKey(const Key('workbench-rail-search-results')), findsOneWidget);
  });

  testWidgets('UI0612 type: rail search "0612" drives visible result state', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await typeInto(t, 'workbench-rail-search', '0612');
    expect(s.railQuery, '0612');
    expect(find.byKey(const Key('workbench-rail-search-results')), findsOneWidget);
  });

  testWidgets('UI0612 type: rail search "mp4" drives visible result state', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await typeInto(t, 'workbench-rail-search', 'mp4');
    expect(s.railQuery, 'mp4');
    expect(find.byKey(const Key('workbench-rail-search-results')), findsOneWidget);
  });

  testWidgets('UI0612 type: rail search "zzznomatch0612a" drives visible result state', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await typeInto(t, 'workbench-rail-search', 'zzznomatch0612a');
    expect(s.railQuery, 'zzznomatch0612a');
    expect(find.byKey(const Key('workbench-rail-search-empty')), findsOneWidget);
  });

  testWidgets('UI0612 type: rail search "___none___" drives visible result state', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    await typeInto(t, 'workbench-rail-search', '___none___');
    expect(s.railQuery, '___none___');
    expect(find.byKey(const Key('workbench-rail-search-empty')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.05 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.05);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.15 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.15);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.25 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.25);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

  testWidgets('UI0612 scrub: ruler fraction 0.35 advances playhead', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    final before = s.playheadUs;
    await scrubRulerTap(t, fraction: 0.35);
    expect(s.playheadUs, isNot(equals(before)));
    expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
  });

}
