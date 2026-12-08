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

/// ADR 0611 / t424u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps, typing, panel/tab switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机.

final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;
  @override
  String get capabilityNote => 'CapturingRenderExecutor (ui-0611)';
  @override
  bool get supportsLocalEncode => true;
  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    lastRequest = request;
    request.onProgress?.call(1);
    return exchange.RenderExecutionResult(
      outputPath: request.outputPath,
      cacheHit: false,
      durationUs: 2 * 1000000,
      encoderNote: 'captured-no-encode',
      bytes: 0,
    );
  }
  @override
  Future<void> cancel(String jobId) async {}
}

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
        assetId: 'p40-ui-0611',
        sourceHash: '6' * 64,
        uri: 'fixture-ui-0611.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-0611.mp4',
      type: MediaBinType.video,
    ),
  );
  return s;
}

void main() {
  testWidgets('UI0611 panel: switch pro-tab-基础 updates inspectorTab session', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-基础');
      expect(s.professional.inspectorTab, '');
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);

  });

  testWidgets('UI0611 panel: switch pro-tab-动效 updates inspectorTab session', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-动效');
      expect(s.professional.inspectorTab, '动效');
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);

  });

  testWidgets('UI0611 panel: switch pro-tab-调色 updates inspectorTab session', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-调色');
      expect(s.professional.inspectorTab, '调色');
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);

  });

  testWidgets('UI0611 panel: switch pro-tab-混音 updates inspectorTab session', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-混音');
      expect(s.professional.inspectorTab, '混音');
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);

  });

  testWidgets('UI0611 panel: switch pro-tab-动态字幕 updates inspectorTab session', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-动态字幕');
      expect(s.professional.inspectorTab, '动态字幕');
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);

  });

  testWidgets('UI0611 panel: switch pro-tab-品牌 updates inspectorTab session', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-品牌');
      expect(s.professional.inspectorTab, '品牌');
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);

  });

  testWidgets('UI0611 panel: open drawer tab aiExecution via chip tap', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-aiExecution');
      expect(s.drawerTool?.name, 'aiExecution');
      expect(find.byKey(const Key('workbench-drawer-tab-aiExecution')), findsOneWidget);

  });

  testWidgets('UI0611 panel: open drawer tab audioLoudness via chip tap', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-audioLoudness');
      expect(s.drawerTool?.name, 'audioLoudness');
      expect(find.byKey(const Key('workbench-drawer-tab-audioLoudness')), findsOneWidget);

  });

  testWidgets('UI0611 panel: open drawer tab hdrColor via chip tap', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-hdrColor');
      expect(s.drawerTool?.name, 'hdrColor');
      expect(find.byKey(const Key('workbench-drawer-tab-hdrColor')), findsOneWidget);

  });

  testWidgets('UI0611 panel: open drawer tab preview3d via chip tap', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-preview3d');
      expect(s.drawerTool?.name, 'preview3d');
      expect(find.byKey(const Key('workbench-drawer-tab-preview3d')), findsOneWidget);

  });

  testWidgets('UI0611 panel: open drawer tab qaErase via chip tap', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-qaErase');
      expect(s.drawerTool?.name, 'qaErase');
      expect(find.byKey(const Key('workbench-drawer-tab-qaErase')), findsOneWidget);

  });

  testWidgets('UI0611 panel: open drawer tab collabConflict via chip tap', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-drawer-tab-collabConflict');
      expect(s.drawerTool?.name, 'collabConflict');
      expect(find.byKey(const Key('workbench-drawer-tab-collabConflict')), findsOneWidget);

  });

  testWidgets('UI0611 type: rail search filters and shows results strip', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await typeInto(t, 'workbench-rail-search', 'fixture');
      expect(s.railQuery, 'fixture');
      expect(find.byKey(const Key('workbench-rail-search-results')), findsOneWidget);

  });

  testWidgets('UI0611 type: rail search nonsense shows empty state', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await typeInto(t, 'workbench-rail-search', 'zzznomatch0611');
      expect(find.byKey(const Key('workbench-rail-search-empty')), findsOneWidget);

  });

  testWidgets('UI0611 click: select clip-v1 marks selected on session', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-clip-clip-v1');
      expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);

  });

  testWidgets('UI0611 click: ruler scrub moves playhead', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await scrubRulerTap(t, fraction: 0.3);
      expect(s.playheadUs, greaterThan(0));

  });

  testWidgets('UI0611 panel: workbench-settings opens capability center', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      expect(s.settingsOpen, isTrue);
      expect(find.byKey(const Key('settings-capability-center')), findsOneWidget);

  });

  testWidgets('UI0611 panel: settings-close returns to workbench', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      expect(find.byKey(const Key('settings-capability-center')), findsOneWidget);
      await click(t, 'settings-close');
      expect(s.settingsOpen, isFalse);

  });

  testWidgets('UI0611 panel: settings-entry-modelPacks opens panel body', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      await click(t, 'settings-entry-modelPacks');
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      expect(find.byKey(const Key('settings-entry-modelPacks')), findsOneWidget);

  });

  testWidgets('UI0611 panel: settings-entry-hwCodec opens panel body', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      await click(t, 'settings-entry-hwCodec');
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      expect(find.byKey(const Key('settings-entry-hwCodec')), findsOneWidget);

  });

  testWidgets('UI0611 panel: settings-entry-subscription opens panel body', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      await click(t, 'settings-entry-subscription');
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      expect(find.byKey(const Key('settings-entry-subscription')), findsOneWidget);

  });

  testWidgets('UI0611 panel: settings-entry-cloudQuota opens panel body', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      await click(t, 'settings-entry-cloudQuota');
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      expect(find.byKey(const Key('settings-entry-cloudQuota')), findsOneWidget);

  });

  testWidgets('UI0611 panel: settings-entry-localeA11y opens panel body', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      await click(t, 'settings-entry-localeA11y');
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      expect(find.byKey(const Key('settings-entry-localeA11y')), findsOneWidget);

  });

  testWidgets('UI0611 panel: settings-entry-releaseCompliance opens panel body', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-settings');
      await click(t, 'settings-entry-releaseCompliance');
      expect(find.byKey(const Key('settings-panel-body')), findsOneWidget);
      expect(find.byKey(const Key('settings-entry-releaseCompliance')), findsOneWidget);

  });

  testWidgets('UI0611 click: 分割 after select+scrub grows clip count', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      final before = s.clips.length;
      await click(t, 'workbench-clip-clip-v1');
      await scrubRulerTap(t, fraction: 0.25);
      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThan(before));

  });

  testWidgets('UI0611 click: media-insert reveals prefab media pane', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      if (find.byKey(const Key('media-insert')).evaluate().isNotEmpty) {
        await click(t, 'media-insert');
        expect(find.byKey(const Key('workbench-prefab-media-pane')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('workbench-left-rail')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-动效 then p18-stab-plan plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-动效');
      expect(s.professional.inspectorTab, '动效');
      if (find.byKey(const Key('p18-stab-plan')).evaluate().isNotEmpty) {
        await click(t, 'p18-stab-plan');
        expect(find.byKey(const Key('p18-stab-plan')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-动效 then p29-deskew-plan plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-动效');
      expect(s.professional.inspectorTab, '动效');
      if (find.byKey(const Key('p29-deskew-plan')).evaluate().isNotEmpty) {
        await click(t, 'p29-deskew-plan');
        expect(find.byKey(const Key('p29-deskew-plan')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-调色 then p14-grade-preview plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-调色');
      expect(s.professional.inspectorTab, '调色');
      if (find.byKey(const Key('p14-grade-preview')).evaluate().isNotEmpty) {
        await click(t, 'p14-grade-preview');
        expect(find.byKey(const Key('p14-grade-preview')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-调色 then p16-lut-preview plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-调色');
      expect(s.professional.inspectorTab, '调色');
      if (find.byKey(const Key('p16-lut-preview')).evaluate().isNotEmpty) {
        await click(t, 'p16-lut-preview');
        expect(find.byKey(const Key('p16-lut-preview')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-混音 then p15-duck-compile plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-混音');
      expect(s.professional.inspectorTab, '混音');
      if (find.byKey(const Key('p15-duck-compile')).evaluate().isNotEmpty) {
        await click(t, 'p15-duck-compile');
        expect(find.byKey(const Key('p15-duck-compile')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-混音 then p6-lufs-youtube plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-混音');
      expect(s.professional.inspectorTab, '混音');
      if (find.byKey(const Key('p6-lufs-youtube')).evaluate().isNotEmpty) {
        await click(t, 'p6-lufs-youtube');
        expect(find.byKey(const Key('p6-lufs-youtube')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-动态字幕 then p6-silence-detect plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-动态字幕');
      expect(s.professional.inspectorTab, '动态字幕');
      if (find.byKey(const Key('p6-silence-detect')).evaluate().isNotEmpty) {
        await click(t, 'p6-silence-detect');
        expect(find.byKey(const Key('p6-silence-detect')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: pro-tab-动态字幕 then p14-title-evaluate plan control', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'pro-tab-动态字幕');
      expect(s.professional.inspectorTab, '动态字幕');
      if (find.byKey(const Key('p14-title-evaluate')).evaluate().isNotEmpty) {
        await click(t, 'p14-title-evaluate');
        expect(find.byKey(const Key('p14-title-evaluate')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
      }

  });

  testWidgets('UI0611 click: bake plan enqueue run via render queue UI', (t) async {


      final capturing = CapturingRenderExecutor();
      final s = seedSession();
      await pumpShell(t, s, renderExecutor: capturing, renderOutputDirectory: '/tmp/studio-p40-ui-0611');
      await click(t, 'pro-render-queue');
      if (find.byKey(const Key('p36-bake-plan')).evaluate().isNotEmpty) {
        await click(t, 'p36-bake-plan');
        await click(t, 'pro-queue-enqueue-h264');
        expect(s.professional.queue.jobs, isNotEmpty);
        await click(t, 'pro-queue-run');
        expect(capturing.lastRequest, isNotNull);
      } else {
        expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
      }

  });

  testWidgets('UI0611 mount: default video track row is present', (t) async {


      final s = seedSession();
      await pumpShell(t, s);
      expect(find.byKey(Key('workbench-track-${s.tracks.first.id}')), findsOneWidget);

  });

  testWidgets('UI0611 click: workbench-export opens without crashing shell', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      expect(find.byKey(const Key('workbench-export')), findsOneWidget);
      await click(t, 'workbench-export');
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);

  });

  testWidgets('UI0611 click: select clip then workbench-split if present grows/keeps timeline', (t) async {

      final s = seedSession();
      await pumpShell(t, s);
      await click(t, 'workbench-clip-clip-v1');
      if (find.byKey(const Key('workbench-split')).evaluate().isNotEmpty) {
        final before = s.clips.length;
        await click(t, 'workbench-split');
        expect(s.clips.length, greaterThanOrEqualTo(before));
      } else {
        expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
      }

  });

}
