import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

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
    'Task13: preview program frame vs encodeS1 MP4 decode — record measured pixel diff',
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
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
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

      // Same-compositor pre-encode check (not Task 13 product proof).
      final programFrames = encoded['programFrames'] as List;
      expect(programFrames, isNotEmpty);
      final exportSampleRaw = programFrames[deliveryFrameIndex] as Map;
      final preEncode = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: exportSampleRaw['deliveryFrameIndex'] as int,
          effectEvaluationId: 'encodeS1-program-frame',
        ),
        width: exportSampleRaw['width'] as int,
        height: exportSampleRaw['height'] as int,
        rgba: Uint8List.fromList(exportSampleRaw['rgba'] as Uint8List),
      );
      expect(
        sameDeliveryFramePixels(preview: preview, exportSample: preEncode),
        isTrue,
        reason:
            'Same S1ProgramCompositor must produce identical program frames '
            'for preview and encodeS1 pre-encode collection. This is NOT '
            'preview↔成片 consistency.',
      );

      // Task 13: decode first MP4 frame and measure vs preview program frame.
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

      final decodedFrame = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: deliveryFrameIndex,
          effectEvaluationId: 'encodeS1-mp4-decode',
        ),
        width: preview.width,
        height: preview.height,
        rgba: Uint8List.fromList(decodedBytes),
      );

      final diff = measureDeliveryFramePixelDiff(
        preview: preview,
        exportSample: decodedFrame,
      );

      // Record measured encoder/decode quantization — no invented pass threshold.
      // Do not assert must-be-unequal; do not claim preview/export consistency.
      print(
        'Task13 measured preview↔MP4-decode diff: '
        'maxChannelDelta=${diff.maxChannelDelta} '
        'differingPixelCount=${diff.differingPixelCount} '
        'byteCount=${diff.byteCount} '
        'identical=${diff.identical} '
        'json=${diff.toJson()}',
      );

      // Sanity: sizes matched (measure would have thrown otherwise).
      expect(diff.width, preview.width);
      expect(diff.height, preview.height);
      expect(diff.deliveryFrameIndex, deliveryFrameIndex);

      // If the gap looks like two different effect implementations (near-total
      // rewrite), fail so the cause is investigated — not papered with tolerance.
      final totalPixels = preview.width * preview.height;
      final differingRatio = diff.differingPixelCount / totalPixels;
      if (differingRatio > 0.95 && diff.maxChannelDelta > 64) {
        fail(
          'Task13: preview vs MP4-decode differs on '
          '${diff.differingPixelCount}/$totalPixels pixels '
          '(ratio=$differingRatio) with maxChannelDelta=${diff.maxChannelDelta}. '
          'Gap this large suggests two effect paths, not encoder quantization. '
          'Investigate; do not invent a tolerance. '
          'Do not claim preview/export consistency.',
        );
      }
    },
  );
}
