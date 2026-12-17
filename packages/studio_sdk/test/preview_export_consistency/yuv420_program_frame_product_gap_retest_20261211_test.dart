import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Product-path retest after restoring YUV420 size remap letterbox/enlarge.
/// Material: artifacts/local-video/input.mp4 (run from repo root).
/// Real native convert only. Record deltas; no pass threshold; not consistent.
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
    File('/workspace/studio-preview-export-consistency-v6-code/artifacts/local-video/input.mp4'),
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
    'product gap retest: monitor final YUV420 program frame vs H.264 decode '
    '(input.mp4; real native; record only)',
    () async {
      if (lib == null) {
        fail('libstudio_media.so missing; set STUDIO_MEDIA_LIBRARY');
      }
      final clip = _inputMp4();
      expect(clip.existsSync(), isTrue, reason: clip.path);

      final root = Directory.systemTemp.createTempSync('yuv420-gap-retest-');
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
        workspaceId: 'yuv420-gap-retest',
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
      // Keep canvas at material size when demo differs — rewrite not needed if
      // native fit places source on canvas; record actual canvas for compare size.
      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final media = w.media!;
      final compositor = S1ProgramCompositor(
        canvasWidth: canvasW,
        canvasHeight: canvasH,
        nativeFrameSource: source,
        rgbaToYuv420: media.convertProgramRgbaToYuv420,
        yuv420ToDisplayRgba: media.previewProgramYuv420,
      );

      final snapshot = _snapshot(w.current);
      const deliveryFrameIndex = 0;
      final previewInput = ProgramCompositorInput(
        snapshot: snapshot,
        deliveryFrameIndex: deliveryFrameIndex,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );

      // Monitor path: final program frame is YUV420; display via preview_pixels.
      final programYuv = await compositor.composeProgramYuv420(previewInput);
      expect(programYuv.frame.deliveryFrameIndex, deliveryFrameIndex);
      expect(programYuv.width & 1, 0);
      expect(programYuv.height & 1, 0);
      final monitorDisplay = await compositor.yuv420ToDisplayRgba!(programYuv);

      final out = File('${root.path}/product.mp4');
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
      expect(encoded['width'], programYuv.width);
      expect(encoded['height'], programYuv.height);

      // Domain 1: program YUV420 planes vs H.264 decode yuv420p (same size).
      final yuvPath = '${root.path}/dec.yuv';
      final decYuv = await Process.run('ffmpeg', [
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
      expect(decYuv.exitCode, 0, reason: '${decYuv.stderr}');
      final planar = File(yuvPath).readAsBytesSync();
      final yLen = programYuv.y.length;
      final uLen = programYuv.u.length;
      final vLen = programYuv.v.length;
      expect(planar.length, yLen + uLen + vLen);
      final yDec = planar.sublist(0, yLen);
      final uDec = planar.sublist(yLen, yLen + uLen);
      final vDec = planar.sublist(yLen + uLen);
      var maxY = 0, maxU = 0, maxV = 0;
      var sumY = 0, sumU = 0, sumV = 0;
      for (var i = 0; i < yLen; i++) {
        final d = (yDec[i] - programYuv.y[i]).abs();
        if (d > maxY) maxY = d;
        sumY += d;
      }
      for (var i = 0; i < uLen; i++) {
        final d = (uDec[i] - programYuv.u[i]).abs();
        if (d > maxU) maxU = d;
        sumU += d;
      }
      for (var i = 0; i < vLen; i++) {
        final d = (vDec[i] - programYuv.v[i]).abs();
        if (d > maxV) maxV = d;
        sumV += d;
      }

      // Domain 2: monitor display RGBA (preview_pixels of program YUV) vs
      // MP4 decoded to RGBA.
      final rgbaPath = '${root.path}/dec.rgba';
      final decRgba = await Process.run('ffmpeg', [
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
        'rgba',
        '-y',
        rgbaPath,
      ]);
      expect(decRgba.exitCode, 0, reason: '${decRgba.stderr}');
      final decodedBytes = File(rgbaPath).readAsBytesSync();
      expect(decodedBytes.length, monitorDisplay.rgba.length);
      final decodedFrame = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: deliveryFrameIndex,
          effectEvaluationId: 'h264-mp4-decode-rgba',
        ),
        width: monitorDisplay.width,
        height: monitorDisplay.height,
        rgba: Uint8List.fromList(decodedBytes),
      );
      final rgbaDiff = measureDeliveryFramePixelDiff(
        preview: monitorDisplay,
        exportSample: decodedFrame,
      );

      final report = {
        'material': clip.path,
        'deliveryFrameIndex': deliveryFrameIndex,
        'canvasWidth': canvasW,
        'canvasHeight': canvasH,
        'programWidth': programYuv.width,
        'programHeight': programYuv.height,
        'domains': {
          'yuv420p_planes_vs_program_yuv420': {
            'maxAbsDeltaY': maxY,
            'maxAbsDeltaU': maxU,
            'maxAbsDeltaV': maxV,
            'meanAbsDeltaY': sumY / yLen,
            'meanAbsDeltaU': sumU / uLen,
            'meanAbsDeltaV': sumV / vLen,
          },
          'monitor_display_rgba_via_preview_pixels_vs_mp4_decode_rgba': {
            'maxChannelDelta': rgbaDiff.maxChannelDelta,
            'differingPixelCount': rgbaDiff.differingPixelCount,
            'byteCount': rgbaDiff.byteCount,
            'identical': rgbaDiff.identical,
            'json': rgbaDiff.toJson(),
          },
        },
        'note':
            'Record only; no threshold; not claimed consistent. '
            'Real native convertProgramRgbaToYuv420 + previewProgramYuv420.',
      };
      print('YUV420_PRODUCT_GAP_RETEST ${report}');
      expect(report['domains'], isA<Map>());
    },
  );
}
