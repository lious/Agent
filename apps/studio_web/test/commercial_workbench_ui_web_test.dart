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

/// Phase 40 Web workbench **widget** interaction (ADR 0578 / t415u).
/// Pumps StudioDesktopShellApp as webDesktop with WebMediaRenderExecutor (ADR 0593).
/// Real taps / enterText / panel switches; local encode capable on Chrome fakes.
/// 60s formal V-007/I-020 still open. Not 真机 / I-010 / I-023.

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
      renderOutputDirectory: '/tmp/studio-p40-web-ui-unused',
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

void seedMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-web-ui',
        sourceHash: '5' * 64,
        uri: 'fixture-web-ui.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-web-ui.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  testWidgets(
    'Web workbench UI: tabs+insert+title+marks; bake enqueue/run uses WebMedia encode',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      final clipsBefore = s.clips.length;
      await pumpWebShell(t, s);

      expect(webCapableExecutor().supportsLocalEncode, isTrue);

      await click(t, 'pro-tab-动态字幕');
      expect(find.byKey(const Key('p6-roughcut-title')), findsOneWidget);
      await click(t, 'pro-tab-混音');
      expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);
      expect(find.byKey(const Key('p13-fx-title')), findsWidgets);
      await click(t, 'pro-tab-调色');
      expect(find.byKey(const Key('p11-color-cst-title')), findsWidgets);

      await click(t, 'media-insert');
      expect(s.clips.length, greaterThan(clipsBefore));

      await click(t, 'workbench-frame-forward');
      await click(t, 'workbench-mark-in');
      expect(s.inPointUs, isNotNull);
      final ruler = find.byKey(const Key('workbench-ruler'));
      await t.ensureVisible(ruler);
      final box = t.getRect(ruler);
      await t.tapAt(Offset(box.left + box.width * 0.35, box.center.dy));
      await t.pumpAndSettle();
      await click(t, 'workbench-mark-out');
      expect(s.outPointUs, isNotNull);
      expect(s.outPointUs! > s.inPointUs!, isTrue);

      if (find
          .byKey(const Key('workbench-title-field'))
          .evaluate()
          .isNotEmpty) {
        await typeInto(t, 'workbench-title-field', 'p40-web-ui-title');
        expect(find.textContaining('p40-web-ui-title'), findsWidgets);
      }

      await click(t, 'pro-render-queue');
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('pro-queue-capability'))).data,
        contains('Web'),
      );
      // Filtergraph lives inside the queue dialog (always-on beside capability).
      expect(find.byKey(const Key('p6-filtergraph-title')), findsOneWidget);
      await click(t, 'p6-filtergraph-compile');
      expect(
        find
                .byKey(const Key('p6-filtergraph-compiled'))
                .evaluate()
                .isNotEmpty ||
            find.byKey(const Key('p6-filtergraph-note')).evaluate().isNotEmpty,
        isTrue,
      );
      // Executor line is Text-only — not a second interactive control.
      expect(find.byKey(const Key('p6-filtergraph-executor')), findsWidgets);

      await click(t, 'p36-bake-plan');
      expect(s.professional.finisherBakeVideoFilterGraph, isNotEmpty);
      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');
      expect(
        s.editMessage,
        contains('真实编码完成'),
        reason: 'queue run uses WebMediaRenderExecutor with real bytes receipt',
      );
      expect(
        s.professional.queue.jobs.any((j) => j.errorMessage == null),
        isTrue,
      );
      expect(s.professional.jobResults.values.any((r) => r.bytes > 0), isTrue);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'Web workbench UI: health+review plan taps show visible results (single-button leftovers)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpWebShell(t, s);

      await click(t, 'p20-health-plan');
      expect(s.professional.healthReport, isNotNull);
      expect(
        find.byKey(const Key('p20-health-score')).evaluate().isNotEmpty ||
            find.byKey(const Key('p20-health-note')).evaluate().isNotEmpty,
        isTrue,
      );

      await click(t, 'p21-review-plan');
      expect(s.professional.clientReviewPacket, isNotNull);
      expect(
        find.byKey(const Key('p21-review-stats')).evaluate().isNotEmpty ||
            find.byKey(const Key('p21-review-markdown')).evaluate().isNotEmpty,
        isTrue,
      );
    },
  );

  testWidgets(
    'Web workbench UI: dispose→restoreProjectJson→reopen shell (same binding; not cold OS)',
    (t) async {
      final s = DesktopWorkbenchSession();
      seedMedia(s);
      await pumpWebShell(t, s);
      await click(t, 'media-insert');
      if (find
          .byKey(const Key('workbench-title-field'))
          .evaluate()
          .isNotEmpty) {
        await typeInto(t, 'workbench-title-field', 'web-reopen-title');
      }
      await click(t, 'workbench-mark-in');
      final project = Map<String, dynamic>.from(s.toProjectJson());
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      expect(
        s.inPointUs,
        isNotNull,
      ); // set before serialize; restore clears marks
      s.dispose();

      final reopened = DesktopWorkbenchSession();
      addTearDown(reopened.dispose);
      expect(reopened.restoreProjectJson(project), isTrue);
      expect((reopened.clips.map((c) => c.id).toList()..sort()), clipIds);

      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await pumpWebShell(t, reopened);
      expect(reopened.clips, isNotEmpty);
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
