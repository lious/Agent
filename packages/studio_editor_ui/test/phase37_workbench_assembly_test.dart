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

/// Captures the [RenderExecutionRequest] without pretending to encode.
/// Web still uses [UnavailableRenderExecutor]; this fake is desktop-test only.
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;
  final List<exchange.RenderExecutionRequest> requests =
      <exchange.RenderExecutionRequest>[];

  @override
  String get capabilityNote => 'CapturingRenderExecutor (test)';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    lastRequest = request;
    requests.add(request);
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
  Size size = const Size(1600, 1100),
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
      kindOverride: StudioPlatformUxKind.webDesktop,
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
  await t.tap(f);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

void seedExportMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p37-media',
        sourceHash: 'a' * 64,
        uri: 'fixture-p37.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-p37.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  testWidgets(
    '37.05 default bake enqueue→execute carries non-empty bake graphs',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedExportMedia(s);
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p37-05-renders',
      );

      await click(t, 'pro-render-queue');
      expect(find.byKey(const Key('p36-bake-title')), findsOneWidget);
      await click(t, 'p36-bake-plan');

      final c = s.professional;
      expect(c.finisherBakeVideoFilterGraph, isNotEmpty);
      expect(c.finisherBakeAudioFilterGraph, isNotEmpty);
      final fpBake = c.fingerprintFor(exchange.ExportPreset.h264);

      final jobId = c.enqueue(exchange.ExportPreset.h264);
      expect(
        c.queue.job(jobId)!.pinnedParameters['finisherBakeVideo'],
        c.finisherBakeVideoFilterGraph,
      );
      expect(
        c.queue.job(jobId)!.pinnedParameters['finisherBakeAudio'],
        c.finisherBakeAudioFilterGraph,
      );

      await c.runQueuedJob(jobId);
      await t.pumpAndSettle();

      final req = capturing.lastRequest;
      expect(req, isNotNull, reason: 'fake executor must see execute');
      expect(req!.preset, exchange.ExportPreset.h264);
      expect(req.videoFilterComplex, isNotEmpty);
      expect(req.videoFilterComplex, c.finisherBakeVideoFilterGraph);
      expect(req.videoFilterComplex, contains('smartblur='));
      expect(req.videoFilterComplex, contains('colorhold=color=red'));
      expect(req.videoFilterComplex, contains('tpad=stop_mode=add'));
      expect(req.videoFilterComplex, endsWith('[vout]'));
      expect(req.audioFilterComplex, isNotEmpty);
      expect(req.audioFilterComplex, c.finisherBakeAudioFilterGraph);
      expect(req.audioFilterComplex, contains('dynaudnorm='));
      expect(req.audioFilterComplex, contains('apad=pad_dur='));
      expect(req.audioFilterComplex, endsWith('[aout]'));
      expect(req.fingerprint, fpBake);
      // Web path remains UnavailableRenderExecutor elsewhere; this fake
      // only captures — it does not local-encode.
      expect(capturing.supportsLocalEncode, isTrue);
    },
  );

  testWidgets(
    '37.05 bake off → empty request graphs and different fingerprint',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedExportMedia(s);
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p37-05-renders',
      );

      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      final c = s.professional;
      final fpOn = c.fingerprintFor(exchange.ExportPreset.h264);
      final jobOn = c.enqueue(exchange.ExportPreset.h264);
      await c.runQueuedJob(jobOn);
      await t.pumpAndSettle();
      final reqOn = capturing.lastRequest!;
      expect(reqOn.videoFilterComplex, isNotEmpty);

      // Turn every bake domain off and re-plan → empty graphs.
      c.setFinisherBakeMotionEnabled(false);
      c.setFinisherBakeColorEnabled(false);
      c.setFinisherBakeDeliveryEnabled(false);
      c.setFinisherBakeAudioEnabled(false);
      expect(c.finisherBakeVideoFilterGraph, isEmpty);
      expect(c.finisherBakeAudioFilterGraph, isEmpty);
      final fpOff = c.fingerprintFor(exchange.ExportPreset.h264);
      expect(fpOff, isNot(equals(fpOn)));

      final jobOff = c.enqueue(exchange.ExportPreset.h264);
      await c.runQueuedJob(jobOff);
      await t.pumpAndSettle();
      final reqOff = capturing.lastRequest!;
      expect(reqOff.videoFilterComplex, isEmpty);
      expect(reqOff.audioFilterComplex, isEmpty);
      expect(reqOff.fingerprint, fpOff);
      expect(reqOff.fingerprint, isNot(equals(reqOn.fingerprint)));
    },
  );

  testWidgets(
    '37.05 prefers pinned bake graphs over later inspector changes',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedExportMedia(s);
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p37-05-renders',
      );

      await click(t, 'pro-render-queue');
      await click(t, 'p36-bake-plan');
      final c = s.professional;
      final pinnedVideo = c.finisherBakeVideoFilterGraph;
      final pinnedAudio = c.finisherBakeAudioFilterGraph;
      final jobId = c.enqueue(exchange.ExportPreset.h264);

      // Mutate live session bake after enqueue; pinned must win.
      c.setFinisherBakeMotionEnabled(false);
      c.setFinisherBakeAudioEnabled(false);
      expect(c.finisherBakeVideoFilterGraph, isNot(equals(pinnedVideo)));

      await c.runQueuedJob(jobId);
      await t.pumpAndSettle();
      final req = capturing.lastRequest!;
      expect(req.videoFilterComplex, pinnedVideo);
      expect(req.audioFilterComplex, pinnedAudio);
    },
  );

  testWidgets(
    '37.05 keeps 成片精修烘焙 title and Phase 20–35 mixer titles',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);

      await click(t, 'pro-tab-混音');
      expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);
      expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
      expect(find.byKey(const Key('p35-apad-title')), findsOneWidget);

      await click(t, 'pro-tab-动效');
      expect(find.byKey(const Key('p35-smartblur-title')), findsOneWidget);

      await click(t, 'pro-tab-调色');
      expect(find.byKey(const Key('p35-colorhold-title')), findsOneWidget);

      await click(t, 'pro-render-queue');
      expect(find.byKey(const Key('p36-bake-title')), findsOneWidget);
      expect(find.byKey(const Key('p35-tpad-title')), findsOneWidget);
      expect(find.textContaining('成片精修烘焙'), findsWidgets);
    },
  );
}
