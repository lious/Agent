import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import '../support/fake_program_yuv420.dart';

/// Program audio must read the same media-bin original file that picture
/// sampling uses (studio_desktop_shell_app.dart onPreviewAssetUriResolverBound),
/// not the proxy playback source that session.mediaSources returns.
const _originalUri = 'file:///media/original/clip.mp4';
const _proxyUri = 'file:///media/proxies/clip-half.mp4';
const _sourceHash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

final class _RecordingEvaluator implements ProductShellProgramAudioEvaluator {
  final List<Map<String, dynamic>> prepared = <Map<String, dynamic>>[];

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    prepared.add(projectDocument);
    return ProductShellProgramAudioEvaluation(
      path: '$directory/mix.f32',
      sampleCount: 48000,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.25,
    );
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {}

  @override
  void seekProgramAudio({required int sample}) {}

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {}

  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

final class _LocalEncodeOk implements RenderJobExecutor {
  @override
  String get capabilityNote => 'test local encode ok';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    throw StateError('S1 path must not fall through to trim/concat executor');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

S1ProgramCompositor _compositor() => S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) => ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: input.deliveryFrameIndex,
          effectEvaluationId: 'orig-uri-${input.deliveryFrameIndex}',
        ),
        width: 16,
        height: 8,
        rgba: Uint8List(16 * 8 * 4),
      ),
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

DesktopWorkbenchSession _sessionWithProxyPlayback() {
  final session = DesktopWorkbenchSession();
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'clip-1',
        sourceHash: _sourceHash,
        uri: _originalUri,
        durationUs: 1000000,
      ),
      name: 'clip',
      type: MediaBinType.video,
      proxies: const [
        ProxyArtifact(
          uri: _proxyUri,
          sourceHash: _sourceHash,
          hash: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          mode: ProxyMode.half,
          width: 64,
          height: 36,
        ),
      ],
    ),
  );
  session.insertClip(
    label: 'clip',
    assetId: 'clip-1',
    trackId: 'V1',
    durationUs: 1000000,
  );
  session.setProxyMode(ProxyMode.half);
  return session;
}

String? _patchedLocator(Map<String, dynamic> project) {
  final assets = project['assets'] as List;
  for (final a in assets) {
    if (a is Map && (a['id'] == 'asset-clip-1' || a['id'] == 'clip-1')) {
      return a['externalLocator'] as String?;
    }
  }
  return null;
}

void main() {
  testWidgets(
    'monitor program audio patches the media-bin original URI, not the proxy',
    (tester) async {
      final session = _sessionWithProxyPlayback();
      addTearDown(session.dispose);
      expect(session.mediaSources['clip-1']!.uri, _proxyUri,
          reason: 'precondition: proxy mode makes mediaSources return proxy');

      final fake = _RecordingEvaluator();
      tester.view.physicalSize = const Size(1600, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        StudioDesktopShellApp(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
          interactionOverride: DesktopInteractionPlatform.linux,
          session: session,
          initialWidth: 1600,
          initialRoute: StudioDesktopRoute.workbench,
          renderExecutor: const UnavailableRenderExecutor(
            reason: 'program-audio original uri test',
          ),
          programCompositor: _compositor(),
          programAudioEvaluator: fake,
          programAudioScratchDirectory: '/tmp/studio-program-audio-orig-test',
        ),
      );
      await tester.pumpAndSettle();

      session.isPlaying = true;
      session.notifyListeners();
      await tester.pumpAndSettle();
      for (var i = 0; i < 40 && fake.prepared.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(fake.prepared, isNotEmpty);
      expect(_patchedLocator(fake.prepared.last), '/media/original/clip.mp4');
    },
  );

  test(
    'S1 export program audio patches the media-bin original URI, not the proxy',
    () async {
      final root = Directory.systemTemp.createTempSync('s3-orig-uri-export-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final session = _sessionWithProxyPlayback();
      addTearDown(session.dispose);
      expect(session.mediaSources['clip-1']!.uri, _proxyUri,
          reason: 'precondition: proxy mode makes mediaSources return proxy');

      final fake = _RecordingEvaluator();
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.programAudioEvaluator = fake;
      session.professional.programAudioScratchDirectory = root.path;
      session.professional.programCompositor = _compositor();

      final id = session.professional.enqueue(ExportPreset.h264);
      await session.professional.runQueuedJob(id);

      expect(fake.prepared, isNotEmpty);
      expect(_patchedLocator(fake.prepared.last), '/media/original/clip.mp4');
    },
  );
}
