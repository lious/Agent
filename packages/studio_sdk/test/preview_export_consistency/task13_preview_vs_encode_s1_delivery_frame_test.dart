import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  const peer = '/workspace/agent-media-native-peer/libstudio_media.so';
  if (File(peer).existsSync()) return peer;
  return null;
}

NormalizedTimelineSnapshot _snapshot(ProjectDocument doc) {
  final seq = (doc.toJson()['sequences'] as List).first as Map;
  final tracks = seq['tracks'] as List;
  final items = <Map<String, dynamic>>[];
  for (final t in tracks) {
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
    fixedProjectJson: Map<String, dynamic>.from(doc.toJson()),
  );
}

void main() {
  final lib = _mediaLibrary();

  test(
    'Task13: same compositor preview program frame matches encodeS1 program frame at deliveryFrameIndex',
    () async {
      if (lib == null) {
        fail(
          'Media fixture / native library missing: set STUDIO_MEDIA_LIBRARY '
          'or provide libstudio_media.so. Cannot run product delivery-frame '
          'compare without native sm_preview.',
        );
      }

      final root = Directory.systemTemp.createTempSync('task13-delivery-');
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
        workspaceId: 'task13',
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

      final snapshot = _snapshot(w.current);
      const deliveryFrameIndex = 0;
      final previewInput = ProgramCompositorInput(
        snapshot: snapshot,
        deliveryFrameIndex: deliveryFrameIndex,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );

      // Preview outlet: program frame from the shared compositor.
      final preview = await compositor.composePixels(previewInput);
      expect(preview.frame.deliveryFrameIndex, deliveryFrameIndex);
      expect(preview.rgba.length, greaterThan(0));
      // Real media — not a hand-written solid buffer.
      expect(preview.rgba[0], greaterThan(preview.rgba[1]));

      final out = File('${root.path}/task13.mp4');
      final encoded = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: snapshot,
        frameCount: 3,
        outputPath: out.path,
        fpsNum: 30,
        fpsDen: 1,
        includeProgramFramesForCompare: true,
      );

      expect(out.existsSync(), isTrue);
      expect(encoded['includeProgramFramesForCompare'], isTrue);
      final programFrames = encoded['programFrames'];
      expect(programFrames, isA<List>());
      expect((programFrames as List), isNotEmpty);

      final exportSampleRaw = programFrames[deliveryFrameIndex] as Map;
      final exportSample = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: exportSampleRaw['deliveryFrameIndex'] as int,
          effectEvaluationId: 'encodeS1-program-frame',
        ),
        width: exportSampleRaw['width'] as int,
        height: exportSampleRaw['height'] as int,
        rgba: Uint8List.fromList(
          (exportSampleRaw['rgba'] as Uint8List),
        ),
      );

      expect(
        sameDeliveryFramePixels(
          preview: preview,
          exportSample: exportSample,
        ),
        isTrue,
        reason:
            'Preview composePixels and encodeS1 OfflineRenderOutlet program '
            'frames at the same deliveryFrameIndex must match before encode. '
            'This is not product preview↔成片 consistency (H.264 quantization '
            'still differs); do not claim 预览与导出已经一致.',
      );

      // Decode first MP4 frame to document encoder quantization ≠ byte match.
      final decoded = File('${root.path}/decoded0.rgba');
      final decode = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        out.path,
        '-vf',
        'select=eq(n\\,0)',
        '-vframes',
        '1',
        '-pix_fmt',
        'rgba',
        '-f',
        'rawvideo',
        '-y',
        decoded.path,
      ]);
      expect(decode.exitCode, 0, reason: '${decode.stderr}');
      final decodedBytes = decoded.readAsBytesSync();
      expect(decodedBytes.length, preview.rgba.length);
      var identicalToPreview = true;
      for (var i = 0; i < preview.rgba.length; i++) {
        if (preview.rgba[i] != decodedBytes[i]) {
          identicalToPreview = false;
          break;
        }
      }
      // H.264 round-trip is not required to be byte-identical.
      // Record the observation; never treat decode equality as product pass.
      expect(
        identicalToPreview,
        isFalse,
        reason:
            'Decoded MP4 frame matching preview RGBA exactly would be '
            'surprising under H.264; if this flips, re-check the fixture. '
            'Either way: do not claim preview/export consistency.',
      );
    },
  );
}
