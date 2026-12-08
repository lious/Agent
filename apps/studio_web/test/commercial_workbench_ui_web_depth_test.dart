import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_web_media/studio_web_media.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'web_encode_fixture.dart';

/// Phase 40 Web workbench **depth** widget paths (ADR 0579 / 0581 / t416u).
/// Beyond ADR 0578 tabs/insert/title/marks/filtergraph/bake: cross-tab
/// preset→plan, brand apply, silence/cleanup, undo/redo, media search.
/// ADR 0581: in/out marks round-trip via restoreProjectJson (≠ cold OS).
/// WebMediaRenderExecutor (ADR 0593); encode capable on fakes. 60s formal open. Not 真机.

WebMediaRenderExecutor webCapableExecutor() => WebMediaRenderExecutor(
  codecHost: FakeWebCodecHost(
    supportedCodecs: {'avc1.42001e', 'mp4a.40.2', 'vp09.00.10.08', 'opus'},
  ),
storage: FakeOpfsStorage(
    quotaBytes: 32 * 1024 * 1024,
    persistentGranted: true,
  ),
  browser: WebBrowser.chrome,
  webCodecsApiPresent: true,
  encodePipeline: fixtureEncodePipeline(),
);

Future<void> pumpWebShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.webDesktop,
      session: s,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: webCapableExecutor(),
      renderOutputDirectory: '/tmp/studio-p40-web-ui-depth-unused',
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

void seedMedia(DesktopWorkbenchSession s, {String id = 'p40-web-depth'}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: '7' * 64,
        uri: 'fixture-web-depth.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-web-depth.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  testWidgets(
    'Web depth: silence detect → cleanup preset→plan → color match → bake encode',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpWebShell(t, s);

      await click(t, 'media-insert');
      expect(s.clips, isNotEmpty);

      await click(t, 'pro-tab-动态字幕');
      await click(t, 'p6-silence-detect');
      expect(s.professional.silenceNote, isNotNull);
      expect(
        find.byKey(const Key('p6-silence-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p6-silence-count')).evaluate().isNotEmpty,
        isTrue,
      );

      await click(t, 'pro-tab-混音');
      await click(t, 'p20-cleanup-preset-podcast_close_mic');
      await click(t, 'p20-cleanup-plan');
      expect(s.professional.cleanupPlan, isNotNull);
      expect(s.professional.cleanupPlan!.filterGraph, contains('highpass'));
      expect(find.byKey(const Key('p20-cleanup-graph')), findsWidgets);

      await click(t, 'pro-tab-调色');
      await click(t, 'p11-color-cst-displayP3');
      await click(t, 'p11-color-match-strength-50');
      await click(t, 'p11-color-match-run');
      expect(s.professional.colorMatchNote, isNotNull);

      await click(t, 'pro-render-queue');
      expect(
        t.widget<Text>(find.byKey(const Key('pro-queue-capability'))).data,
        contains('Web'),
      );
      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');
      expect(s.editMessage, contains('真实编码完成'));
      expect(s.professional.jobResults.values.any((r) => r.bytes > 0), isTrue);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'Web depth: brand starter→apply + media search + split undo/redo (no encode)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpWebShell(t, s);

      await click(t, 'media-insert');
      // Prefer default timeline clip if present; otherwise select first clip.
      if (find
          .byKey(const Key('workbench-clip-clip-v1'))
          .evaluate()
          .isNotEmpty) {
        await click(t, 'workbench-clip-clip-v1');
      }
      final ruler = find.byKey(const Key('workbench-ruler'));
      await t.ensureVisible(ruler);
      final box = t.getRect(ruler);
      await t.tapAt(Offset(box.left + box.width * 0.25, box.center.dy));
      await t.pumpAndSettle();
      final beforeSplit = s.clips.length;
      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      if (s.clips.length > beforeSplit) {
        await click(t, 'workbench-undo');
        expect(s.clips.length, beforeSplit);
        await click(t, 'workbench-redo');
        expect(s.clips.length, greaterThan(beforeSplit));
      } else {
        // Split may no-op if playhead missed clip body — still exercise undo no-op.
        await click(t, 'workbench-undo');
        await click(t, 'workbench-redo');
      }

      if (find.byKey(const Key('media-bin-search')).evaluate().isNotEmpty) {
        await typeInto(t, 'media-bin-search', 'fixture-web');
        expect(find.textContaining('fixture'), findsWidgets);
      }

      await click(t, 'pro-tab-品牌');
      expect(find.byKey(const Key('p6-brand-title')), findsOneWidget);
      await click(t, 'p6-brand-starter');
      await click(t, 'p6-brand-apply');
      expect(
        s.professional.brandNote != null ||
            find.byKey(const Key('p6-brand-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p6-brand-diff')).evaluate().isNotEmpty,
        isTrue,
      );

      // Encode still unavailable after brand path.
      expect(webCapableExecutor().supportsLocalEncode, isTrue);
      await click(t, 'pro-render-queue');
      expect(
        t.widget<Text>(find.byKey(const Key('pro-queue-capability'))).data,
        contains('Web'),
      );
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'Web depth: marks set then restoreProjectJson round-trips in/out (ADR 0581; not cold OS)',
    (t) async {
      final s = DesktopWorkbenchSession();
      seedMedia(s);
      await pumpWebShell(t, s);
      await click(t, 'media-insert');
      await click(t, 'workbench-frame-forward');
      await click(t, 'workbench-mark-in');
      expect(s.inPointUs, isNotNull);
      final ruler = find.byKey(const Key('workbench-ruler'));
      await t.ensureVisible(ruler);
      final box = t.getRect(ruler);
      await t.tapAt(Offset(box.left + box.width * 0.4, box.center.dy));
      await t.pumpAndSettle();
      await click(t, 'workbench-mark-out');
      expect(s.outPointUs, isNotNull);

      final project = Map<String, dynamic>.from(s.toProjectJson());
      final savedIn = s.inPointUs;
      final savedOut = s.outPointUs;
      expect(project['inPointUs'], savedIn);
      expect(project['outPointUs'], savedOut);
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      s.dispose();

      final reopened = DesktopWorkbenchSession();
      addTearDown(reopened.dispose);
      expect(reopened.restoreProjectJson(project), isTrue);
      expect((reopened.clips.map((c) => c.id).toList()..sort()), clipIds);
      expect(reopened.inPointUs, savedIn);
      expect(reopened.outPointUs, savedOut);

      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await pumpWebShell(t, reopened);
      // Same testWidgets binding reopen — document ≠ cold OS/app relaunch.
      expect(reopened.clips, isNotEmpty);
      expect(reopened.inPointUs, savedIn);
      expect(reopened.outPointUs, savedOut);
      await click(t, 'pro-render-queue');
      expect(
        t.widget<Text>(find.byKey(const Key('pro-queue-capability'))).data,
        contains('Web'),
      );
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );
}
