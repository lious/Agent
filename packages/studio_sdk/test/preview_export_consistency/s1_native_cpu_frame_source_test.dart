import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback = '/workspace/agent-media-native-peer/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

NormalizedTimelineSnapshot _emptyCapsSnapshot(ProjectDocument doc) {
  final clips = (doc.toJson()['sequences'] as List).first['tracks'] as List;
  final items = <Map<String, dynamic>>[];
  for (final t in clips) {
    if (t['kind'] == 'video') {
      items.addAll((t['items'] as List).cast<Map<String, dynamic>>());
    }
  }
  return NormalizedTimelineSnapshot(
    mediaVersionsByClipId: {
      for (final c in items)
        if (c['source'] != null)
          c['id'] as String: c['source']['version'] as String,
    },
    captionEntries: const [],
    captionFonts: const [],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
  );
}

void main() {
  final lib = _mediaLibrary();

  test(
    'S1 native CPU frame source uses TimelineVideoGraph + sm_preview real media',
    () async {
      if (lib == null) {
        fail(
          'STUDIO_MEDIA_LIBRARY missing and fallback '
          '/workspace/agent-media-native-peer/libstudio_media.so not found',
        );
      }
      final root = Directory.systemTemp.createTempSync('s1-native-cpu-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=128x72:r=30:d=1',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-an',
        clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-native',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);

      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      );

      final input = ProgramCompositorInput(
        snapshot: _emptyCapsSnapshot(w.current),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );

      final pixels = await compositor.composePixels(input);
      expect(pixels.width, 128);
      expect(pixels.height, 72);
      expect(pixels.frame.deliveryFrameIndex, 0);
      expect(pixels.rgba.length, 128 * 72 * 4);
      // Red fixture: R channel should dominate (BT.709 limited → not pure 255).
      expect(pixels.rgba[0], greaterThan(pixels.rgba[1]));
      expect(pixels.rgba[0], greaterThan(pixels.rgba[2]));

      // Offline outlet role: encode compositor output only (async for native).
      final encoded = await compositor.composeAsync(input);
      expect(encoded.frame.deliveryFrameIndex, 0);
      expect(
        encoded.frame.effectEvaluationId,
        pixels.frame.effectEvaluationId,
      );
      // Contract outlet still forwards compose for sync doubles; native uses composeAsync.
      final offline = OfflineRenderOutlet(compositor);
      expect(
        () => offline.encode(input),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S1_USE_COMPOSE_ASYNC',
          ),
        ),
      );
    },
  );

  test('S1NativeCpuFrameSource is not a solid-color invent path', () async {
    if (lib == null) {
      fail('native library unavailable');
    }
    // Without a workspace document, construction must not invent pixels.
    expect(
      () => S1NativeCpuFrameSource(
        liveDocument: () => throw const StudioException('S1_NATIVE_DOCUMENT_UNAVAILABLE'),
        previewDocumentAt: (_, __) async => throw const StudioException('unreachable'),
      ),
      returnsNormally,
    );
    final source = S1NativeCpuFrameSource(
      liveDocument: () => throw const StudioException('S1_NATIVE_DOCUMENT_UNAVAILABLE'),
      previewDocumentAt: (_, __) async =>
          throw const StudioException('unreachable'),
    );
    await expectLater(
      source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S1_NATIVE_DOCUMENT_UNAVAILABLE',
        ),
      ),
    );
  });
}
