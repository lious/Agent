import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Product H.264 must feed final program YUV420 (BT.709 limited) without an
/// ffmpeg auto-inserted YUV→RGB→YUV matrix convert. Untagged rawvideo input
/// with output -color_range tv triggers that convert and inflates plane deltas.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

File _inputMp4() {
  final candidates = [
    File('artifacts/local-video/input.mp4'),
    File('../../artifacts/local-video/input.mp4'),
    File(
      '/workspace/studio-preview-export-consistency-v6-code/artifacts/local-video/input.mp4',
    ),
  ];
  return candidates.firstWhere((f) => f.existsSync());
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
    'encodeS1 H.264 tags rawvideo input BT.709 limited so planes stay '
    'quantization-scale (not matrix-convert scale)',
    () async {
      if (lib == null) {
        fail('libstudio_media.so missing; set STUDIO_MEDIA_LIBRARY');
      }
      final clip = _inputMp4();
      final root = Directory.systemTemp.createTempSync('s1-yuv-color-tags-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-yuv-color-tags',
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

      final seq = (w.current.toJson()['sequences'] as List).first as Map;
      final canvasW = seq['canvas']['width'] as int;
      final canvasH = seq['canvas']['height'] as int;
      final media = w.media!;
      final compositor = S1ProgramCompositor(
        canvasWidth: canvasW,
        canvasHeight: canvasH,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => w.current,
          previewDocumentAt: w.previewTimelineDocumentAt,
        ),
        rgbaToYuv420: media.convertProgramRgbaToYuv420,
        yuv420ToDisplayRgba: media.previewProgramYuv420,
      );
      final snapshot = _snapshot(w.current);
      final programYuv = await compositor.composeProgramYuv420(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      final out = File('${root.path}/out.mp4');
      final encoded = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: snapshot,
        frameCount: 3,
        outputPath: out.path,
        fpsNum: 30,
        fpsDen: 1,
        includeProgramFramesForCompare: true,
      );
      expect(encoded['ffmpegInputPixFmt'], 'yuv420p');

      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=color_range,color_space,color_transfer,color_primaries',
        '-of',
        'default=noprint_wrappers=1',
        out.path,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      final tags = Map.fromEntries(
        (probe.stdout as String)
            .split('\n')
            .where((l) => l.contains('='))
            .map((l) {
          final i = l.indexOf('=');
          return MapEntry(l.substring(0, i), l.substring(i + 1).trim());
        }),
      );
      // Output must carry full BT.709 limited tags (requires tagged rawvideo in).
      expect(tags['color_range'], 'tv');
      expect(tags['color_space'], 'bt709');
      expect(tags['color_transfer'], 'bt709');
      expect(tags['color_primaries'], 'bt709');

      final yuvPath = '${root.path}/dec.yuv';
      final dec = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        out.path,
        '-vf',
        r'select=eq(n\,0)',
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'yuv420p',
        '-y',
        yuvPath,
      ]);
      expect(dec.exitCode, 0, reason: '${dec.stderr}');
      final planar = File(yuvPath).readAsBytesSync();
      final yLen = programYuv.y.length;
      final uLen = programYuv.u.length;
      final vLen = programYuv.v.length;
      expect(planar.length, yLen + uLen + vLen);
      var sumY = 0;
      for (var i = 0; i < yLen; i++) {
        sumY += (planar[i] - programYuv.y[i]).abs();
      }
      final meanY = sumY / yLen;
      // Matrix-convert bug yields meanY ≈ 15 on this material; quantization alone ≈ 1.
      // Bound well below conversion scale; not a consistency claim.
      expect(
        meanY,
        lessThan(3.0),
        reason:
            'meanAbsDeltaY=$meanY — values near 15 indicate ffmpeg auto_scale '
            'YUV→RGB→YUV (untagged rawvideo → bt709/tv), not libx264 quant',
      );
    },
  );
}
