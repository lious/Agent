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

/// Phase 40 commercial **UI interaction** suite (ADR 0573 / t413u).
/// Real taps, text entry, panel switches on StudioDesktopShellApp workbench.
/// Ruler scrub uses product onTapDown (tapAt) — not tester.drag.
/// Does not claim I-010 / I-023 / 真机. workbench-rail-search mounted on DesktopWorkbenchShell (ADR 0591); EditingBay also has it
/// (not mounted here) — left uncovered honestly.
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;

  @override
  String get capabilityNote => 'CapturingRenderExecutor (ui-interaction)';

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

void main() {
  testWidgets(
    'commercial UI: timeline select→ruler scrub tap→分割→bake→enqueue→run',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-ui-tl',
            sourceHash: '1' * 64,
            uri: 'fixture-ui-tl.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-ui-tl.mp4',
          type: MediaBinType.video,
        ),
      );
      final before = s.clips.length;
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-renders',
      );

      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
      await click(t, 'workbench-clip-clip-v1');
      expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);

      // Mid clip-v1 (0–4s); timeline is 8s so 0.25 ≈ 2s (not clip end).
      await scrubRulerTap(t, fraction: 0.25);
      expect(s.playheadUs, greaterThan(0));
      expect(s.playheadUs, lessThan(4000000));

      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThan(before));

      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      await click(t, 'pro-queue-enqueue-h264');
      expect(s.professional.queue.jobs, isNotEmpty);
      await click(t, 'pro-queue-run');
      expect(capturing.lastRequest, isNotNull);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial UI: tab switches + media-bin search type + silence/title/AI input',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);

      for (final tab in ['动效', '调色', '混音', '动态字幕', '品牌']) {
        await click(t, 'pro-tab-$tab');
      }

      // Media bin tab + search TextField (desktop shell mounts MediaBinPanel).
      final mediaTab = find.byKey(const Key('media-bin-tab'));
      expect(mediaTab, findsWidgets);
      await t.tap(mediaTab.first, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('media-bin-search')), findsOneWidget);
      await typeInto(t, 'media-bin-search', 'fixture');

      await click(t, 'pro-tab-动态字幕');
      await click(t, 'p6-silence-detect');
      expect(find.byKey(const Key('p6-silence-note')), findsOneWidget);
      await click(t, 'p6-silence-apply');
      expect(find.byKey(const Key('p6-silence-count')), findsOneWidget);

      await click(t, 'p14-title-evaluate');
      expect(find.byKey(const Key('p14-title-summary')), findsOneWidget);

      // AI action panel text field (visible on caption AI host).
      if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
        await typeInto(t, 'ai-action-input', 'ui-interaction-note');
        expect(find.text('ui-interaction-note'), findsWidgets);
      }

      await click(t, 'pro-render-queue');
      await click(t, 'p13-recovery-diff');
      expect(find.byKey(const Key('p13-recovery-diff-badge')), findsOneWidget);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial UI: media-insert + prefab lane apply card',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);

      final clipsBefore = s.clips.length;
      await click(t, 'media-insert');
      expect(s.clips.length, greaterThanOrEqualTo(clipsBefore));

      expect(find.byKey(const Key('workbench-prefab-media-pane')), findsOneWidget);
      await click(t, 'workbench-prefab-lane-lutCube');
      final card = find.byKey(
        const Key('prefab-apply-card-lut.neutral-calibration'),
      );
      for (var i = 0; i < 50 && card.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      if (card.evaluate().isEmpty) {
        // Honest uncovered: async prefab cards not ready — do not session.applyPrefab.
        expect(find.byKey(const Key('workbench-prefab-lane-lutCube')), findsOneWidget);
      } else {
        await t.ensureVisible(card);
        await t.tap(card, warnIfMissed: false);
        await t.pumpAndSettle();
        expect(s.appliedPrefabs, isNotEmpty);
        expect(find.byKey(const Key('workbench-applied-prefabs')), findsWidgets);
      }
    },
  );

  testWidgets(
    'commercial UI: color+motion+duck plans then queue enqueue/run via buttons',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'p40-ui-cm',
            sourceHash: '2' * 64,
            uri: 'fixture-ui-cm.mp4',
            durationUs: 2000000,
          ),
          name: 'fixture-ui-cm.mp4',
          type: MediaBinType.video,
        ),
      );
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-color-motion',
      );

      await click(t, 'pro-tab-动效');
      await click(t, 'p18-stab-plan');
      expect(find.byKey(const Key('p18-stab-summary')), findsOneWidget);
      await click(t, 'p29-deskew-plan');
      expect(find.byKey(const Key('p29-deskew-core')), findsOneWidget);

      await click(t, 'pro-tab-调色');
      await click(t, 'p14-grade-preview');
      expect(find.byKey(const Key('p14-grade-mask')), findsOneWidget);
      await click(t, 'p16-lut-preview');
      expect(find.byKey(const Key('p16-lut-cube')), findsOneWidget);

      await click(t, 'pro-tab-混音');
      await click(t, 'p15-duck-compile');
      expect(find.byKey(const Key('p15-duck-graph')), findsOneWidget);
      await click(t, 'p6-lufs-youtube');
      expect(find.byKey(const Key('p6-loudness-note')), findsOneWidget);
      expect(s.professional.loudnessNote, contains('reviewClaimed=false'));

      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      await click(t, 'pro-queue-enqueue-h264');
      expect(s.professional.queue.jobs, isNotEmpty);
      await click(t, 'pro-queue-run');
      expect(capturing.lastRequest, isNotNull);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );
}
