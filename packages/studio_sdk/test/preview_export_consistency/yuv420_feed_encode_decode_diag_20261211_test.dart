import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Diagnostic only (2026-12-11): verify s1yuv420 feed == composeProgramYuv420,
/// product H.264 decode deltas, and libx264 -qp 0 control. No pass threshold.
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

Map<String, num> _planeDeltas({
  required Uint8List expectedY,
  required Uint8List expectedU,
  required Uint8List expectedV,
  required Uint8List planar,
}) {
  final yLen = expectedY.length;
  final uLen = expectedU.length;
  final vLen = expectedV.length;
  expect(planar.length, yLen + uLen + vLen);
  final yDec = planar.sublist(0, yLen);
  final uDec = planar.sublist(yLen, yLen + uLen);
  final vDec = planar.sublist(yLen + uLen);
  var maxY = 0, maxU = 0, maxV = 0;
  var sumY = 0, sumU = 0, sumV = 0;
  for (var i = 0; i < yLen; i++) {
    final d = (yDec[i] - expectedY[i]).abs();
    if (d > maxY) maxY = d;
    sumY += d;
  }
  for (var i = 0; i < uLen; i++) {
    final d = (uDec[i] - expectedU[i]).abs();
    if (d > maxU) maxU = d;
    sumU += d;
  }
  for (var i = 0; i < vLen; i++) {
    final d = (vDec[i] - expectedV[i]).abs();
    if (d > maxV) maxV = d;
    sumV += d;
  }
  return {
    'maxAbsDeltaY': maxY,
    'maxAbsDeltaU': maxU,
    'maxAbsDeltaV': maxV,
    'meanAbsDeltaY': sumY / yLen,
    'meanAbsDeltaU': sumU / uLen,
    'meanAbsDeltaV': sumV / vLen,
  };
}

Future<Uint8List> _decodeFirstYuv420(String mp4, String outPath) async {
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-i',
    mp4,
    '-vf',
    r'select=eq(n\,0)',
    '-frames:v',
    '1',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'yuv420p',
    '-y',
    outPath,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return File(outPath).readAsBytesSync();
}

Future<Map<String, String>> _ffprobeColor(String mp4) async {
  final r = await Process.run('ffprobe', [
    '-v',
    'error',
    '-select_streams',
    'v:0',
    '-show_entries',
    'stream=color_range,color_space,color_transfer,color_primaries,pix_fmt',
    '-of',
    'default=noprint_wrappers=1',
    mp4,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  final out = <String, String>{};
  for (final line in (r.stdout as String).split('\n')) {
    final i = line.indexOf('=');
    if (i > 0) out[line.substring(0, i)] = line.substring(i + 1).trim();
  }
  return out;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'diag: s1yuv420 bytes == composeProgramYuv420; product vs qp0 decode',
    () async {
      if (lib == null) {
        fail('libstudio_media.so missing; set STUDIO_MEDIA_LIBRARY');
      }
      final clip = _inputMp4();
      expect(clip.existsSync(), isTrue, reason: clip.path);

      final root = Directory.systemTemp.createTempSync('yuv420-feed-diag-');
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
        workspaceId: 'yuv420-feed-diag',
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

      final programYuv = await compositor.composeProgramYuv420(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: deliveryFrameIndex,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final programPlanar = programYuv.planarBytes;

      // --- Capture bytes that encodeS1 writes to $outputPath.s1yuv420 ---
      // Product deletes the file after ffmpeg; intercept by wrapping Process.run
      // is hard. Instead: run encode, compare returned programFrames[0] (same
      // buffers written via planarBytes), AND independently write planar +
      // product ffmpeg args while also racing a copy of .s1yuv420.
      final out = File('${root.path}/product.mp4');
      final s1Path = '${out.path}.s1yuv420';
      final s1CopyPath = '${root.path}/captured.s1yuv420';

      // Poller: copy s1yuv420 as soon as it appears and is non-empty stable.
      var capturedLen = -1;
      final poller = () async {
        for (var i = 0; i < 4000; i++) {
          final f = File(s1Path);
          if (f.existsSync()) {
            try {
              final bytes = f.readAsBytesSync();
              if (bytes.isNotEmpty) {
                File(s1CopyPath).writeAsBytesSync(bytes);
                capturedLen = bytes.length;
              }
            } catch (_) {}
          }
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
      }();

      final encoded = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: snapshot,
        frameCount: 3,
        outputPath: out.path,
        fpsNum: 30,
        fpsDen: 1,
        includeProgramFramesForCompare: true,
      );
      await poller;

      expect(out.existsSync(), isTrue);
      final frames = encoded['programFrames'] as List;
      expect(frames, isNotEmpty);
      final f0 = frames[0] as Map;
      final encY = f0['y'] as Uint8List;
      final encU = f0['u'] as Uint8List;
      final encV = f0['v'] as Uint8List;
      final encPlanar = Uint8List(encY.length + encU.length + encV.length);
      encPlanar.setRange(0, encY.length, encY);
      encPlanar.setRange(encY.length, encY.length + encU.length, encU);
      encPlanar.setRange(encY.length + encU.length, encPlanar.length, encV);

      // Independent compose vs encode-returned frame 0
      var composeVsEncodeMax = 0;
      expect(encPlanar.length, programPlanar.length);
      for (var i = 0; i < programPlanar.length; i++) {
        final d = (encPlanar[i] - programPlanar[i]).abs();
        if (d > composeVsEncodeMax) composeVsEncodeMax = d;
      }

      // Captured .s1yuv420 (3 frames concatenated) first frame vs program
      Map<String, Object?> s1Capture = {
        'captured': false,
        'capturedLen': capturedLen,
      };
      if (File(s1CopyPath).existsSync() && capturedLen > 0) {
        final all = File(s1CopyPath).readAsBytesSync();
        final one = programPlanar.length;
        expect(all.length % one, 0,
            reason: 's1yuv420 should be N full frames');
        final first = all.sublist(0, one);
        var maxD = 0;
        for (var i = 0; i < one; i++) {
          final d = (first[i] - programPlanar[i]).abs();
          if (d > maxD) maxD = d;
        }
        s1Capture = {
          'captured': true,
          'capturedLen': all.length,
          'frameCount': all.length ~/ one,
          'firstFrameMaxAbsDeltaVsComposeProgramYuv420': maxD,
          'firstFrameIdenticalToCompose': maxD == 0,
          'firstFrameIdenticalToEncodeProgramFrames0': () {
            var m = 0;
            for (var i = 0; i < one; i++) {
              final d = (first[i] - encPlanar[i]).abs();
              if (d > m) m = d;
            }
            return m == 0;
          }(),
        };
      }

      // Product decode yuv420p vs program
      final productDec = await _decodeFirstYuv420(
        out.path,
        '${root.path}/product_dec.yuv',
      );
      final productDeltas = _planeDeltas(
        expectedY: programYuv.y,
        expectedU: programYuv.u,
        expectedV: programYuv.v,
        planar: productDec,
      );
      final productColor = await _ffprobeColor(out.path);

      // Manual feed: write ONE frame planar (same as compose), product-like
      // ffmpeg args, and qp0 control.
      final manualRaw = File('${root.path}/manual.s1yuv420');
      manualRaw.writeAsBytesSync(programPlanar);

      Future<void> encodeManual({
        required String mp4Path,
        required List<String> extraVideoArgs,
        bool tagInputColor = false,
      }) async {
        final args = <String>[
          '-v',
          'error',
          '-f',
          'rawvideo',
          '-pix_fmt',
          'yuv420p',
          '-s',
          '${programYuv.width}x${programYuv.height}',
          '-r',
          '30/1',
          if (tagInputColor) ...[
            '-color_primaries',
            'bt709',
            '-color_trc',
            'bt709',
            '-colorspace',
            'bt709',
            '-color_range',
            'tv',
          ],
          '-i',
          manualRaw.path,
          '-c:v',
          'libx264',
          ...extraVideoArgs,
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
          '-frames:v',
          '1',
          '-an',
          '-f',
          'mp4',
          '-y',
          mp4Path,
        ];
        final r = await Process.run('ffmpeg', args);
        expect(r.exitCode, 0, reason: '${r.stderr}\nargs=$args');
      }

      final manualProductPath = '${root.path}/manual_product.mp4';
      await encodeManual(
        mp4Path: manualProductPath,
        extraVideoArgs: [
          '-preset',
          'veryfast',
          '-profile:v',
          'main',
          '-level',
          '4.0',
        ],
      );
      final manualProductDec = await _decodeFirstYuv420(
        manualProductPath,
        '${root.path}/manual_product_dec.yuv',
      );
      final manualProductDeltas = _planeDeltas(
        expectedY: programYuv.y,
        expectedU: programYuv.u,
        expectedV: programYuv.v,
        planar: manualProductDec,
      );
      final manualProductColor = await _ffprobeColor(manualProductPath);

      final qp0Path = '${root.path}/qp0.mp4';
      await encodeManual(
        mp4Path: qp0Path,
        extraVideoArgs: ['-qp', '0'],
      );
      final qp0Dec = await _decodeFirstYuv420(
        qp0Path,
        '${root.path}/qp0_dec.yuv',
      );
      final qp0Deltas = _planeDeltas(
        expectedY: programYuv.y,
        expectedU: programYuv.u,
        expectedV: programYuv.v,
        planar: qp0Dec,
      );
      final qp0Color = await _ffprobeColor(qp0Path);

      final qp0TaggedPath = '${root.path}/qp0_tagged_in.mp4';
      await encodeManual(
        mp4Path: qp0TaggedPath,
        extraVideoArgs: ['-qp', '0'],
        tagInputColor: true,
      );
      final qp0TaggedDec = await _decodeFirstYuv420(
        qp0TaggedPath,
        '${root.path}/qp0_tagged_dec.yuv',
      );
      final qp0TaggedDeltas = _planeDeltas(
        expectedY: programYuv.y,
        expectedU: programYuv.u,
        expectedV: programYuv.v,
        planar: qp0TaggedDec,
      );
      final qp0TaggedColor = await _ffprobeColor(qp0TaggedPath);

      final productTaggedPath = '${root.path}/manual_product_tagged_in.mp4';
      await encodeManual(
        mp4Path: productTaggedPath,
        extraVideoArgs: [
          '-preset',
          'veryfast',
          '-profile:v',
          'main',
          '-level',
          '4.0',
        ],
        tagInputColor: true,
      );
      final productTaggedDec = await _decodeFirstYuv420(
        productTaggedPath,
        '${root.path}/manual_product_tagged_dec.yuv',
      );
      final productTaggedDeltas = _planeDeltas(
        expectedY: programYuv.y,
        expectedU: programYuv.u,
        expectedV: programYuv.v,
        planar: productTaggedDec,
      );
      final productTaggedColor = await _ffprobeColor(productTaggedPath);

      // RGBA domain: monitor preview_pixels vs product decode RGBA, and vs
      // qp0 decode RGBA. Also force bt709/tv on decode.
      final monitor = await compositor.yuv420ToDisplayRgba!(programYuv);

      Future<Map<String, Object?>> rgbaDiff(
        String mp4,
        String rgbaOut, {
        List<String> extraInArgs = const [],
      }) async {
        final r = await Process.run('ffmpeg', [
          '-v',
          'error',
          ...extraInArgs,
          '-i',
          mp4,
          '-vf',
          r'select=eq(n\,0)',
          '-frames:v',
          '1',
          '-f',
          'rawvideo',
          '-pix_fmt',
          'rgba',
          '-y',
          rgbaOut,
        ]);
        expect(r.exitCode, 0, reason: '${r.stderr}');
        final decoded = File(rgbaOut).readAsBytesSync();
        expect(decoded.length, monitor.rgba.length);
        final diff = measureDeliveryFramePixelDiff(
          preview: monitor,
          exportSample: ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: 0,
              effectEvaluationId: 'diag',
            ),
            width: monitor.width,
            height: monitor.height,
            rgba: Uint8List.fromList(decoded),
          ),
        );
        return {
          'maxChannelDelta': diff.maxChannelDelta,
          'differingPixelCount': diff.differingPixelCount,
          'identical': diff.identical,
        };
      }

      final rgbaProduct = await rgbaDiff(
        out.path,
        '${root.path}/product_dec.rgba',
      );
      final rgbaQp0 = await rgbaDiff(qp0Path, '${root.path}/qp0_dec.rgba');
      final rgbaQp0Forced = await rgbaDiff(
        qp0Path,
        '${root.path}/qp0_forced.rgba',
        extraInArgs: [
          // Force decoder side interpretation (may be ignored for h264 tags)
        ],
      );
      // Decode qp0 via raw yuv → rgba with explicit bt709 limited
      final qp0RawToRgba = File('${root.path}/qp0_raw_to_rgba.rgba');
      final raw2rgba = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'yuv420p',
        '-s',
        '${programYuv.width}x${programYuv.height}',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-i',
        '${root.path}/qp0_dec.yuv',
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-y',
        qp0RawToRgba.path,
      ]);
      expect(raw2rgba.exitCode, 0, reason: '${raw2rgba.stderr}');
      final qp0RawRgbaDiff = measureDeliveryFramePixelDiff(
        preview: monitor,
        exportSample: ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'qp0-raw-bt709',
          ),
          width: monitor.width,
          height: monitor.height,
          rgba: qp0RawToRgba.readAsBytesSync(),
        ),
      );

      // Also: program planar → rgba with same tags (no encode) vs monitor
      final programRawRgba = File('${root.path}/program_raw_to_rgba.rgba');
      final prog2rgba = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'yuv420p',
        '-s',
        '${programYuv.width}x${programYuv.height}',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-i',
        manualRaw.path,
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-y',
        programRawRgba.path,
      ]);
      expect(prog2rgba.exitCode, 0, reason: '${prog2rgba.stderr}');
      final programFfmpegRgbaDiff = measureDeliveryFramePixelDiff(
        preview: monitor,
        exportSample: ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'program-ffmpeg-rgba',
          ),
          width: monitor.width,
          height: monitor.height,
          rgba: programRawRgba.readAsBytesSync(),
        ),
      );

      final report = {
        'material': clip.path,
        'deliveryFrameIndex': deliveryFrameIndex,
        'canvas': '${canvasW}x$canvasH',
        'program': '${programYuv.width}x${programYuv.height}',
        'composeVsEncodeProgramFrames0_maxAbsDelta': composeVsEncodeMax,
        'composeVsEncodeProgramFrames0_identical': composeVsEncodeMax == 0,
        's1yuv420Capture': s1Capture,
        'productEncode_yuv420p_vs_program': productDeltas,
        'productEncode_ffprobe': productColor,
        'manualFeed_productLikeArgs_yuv_vs_program': manualProductDeltas,
        'manualFeed_productLike_ffprobe': manualProductColor,
        'manualFeed_qp0_yuv_vs_program': qp0Deltas,
        'manualFeed_qp0_ffprobe': qp0Color,
        'manualFeed_qp0_inputTagged_yuv_vs_program': qp0TaggedDeltas,
        'manualFeed_qp0_inputTagged_ffprobe': qp0TaggedColor,
        'manualFeed_productLike_inputTagged_yuv_vs_program': productTaggedDeltas,
        'manualFeed_productLike_inputTagged_ffprobe': productTaggedColor,
        'rgba_monitor_vs_productMp4Decode': rgbaProduct,
        'rgba_monitor_vs_qp0Mp4Decode': rgbaQp0,
        'rgba_monitor_vs_qp0Mp4Decode_repeat': rgbaQp0Forced,
        'rgba_monitor_vs_qp0DecodedYuv_ffmpegBt709Tv': {
          'maxChannelDelta': qp0RawRgbaDiff.maxChannelDelta,
          'differingPixelCount': qp0RawRgbaDiff.differingPixelCount,
          'identical': qp0RawRgbaDiff.identical,
        },
        'rgba_monitor_vs_programYuv_ffmpegBt709Tv_noEncode': {
          'maxChannelDelta': programFfmpegRgbaDiff.maxChannelDelta,
          'differingPixelCount': programFfmpegRgbaDiff.differingPixelCount,
          'identical': programFfmpegRgbaDiff.identical,
        },
        'note':
            'Diagnostic only. Not a consistency claim. qp0 is diagnosis, not product.',
      };
      print('YUV420_FEED_ENCODE_DECODE_DIAG $report');
      // Keep test green so it is runnable as evidence gatherer; assertions are
      // structural. Root-cause claims go in the report doc, not thresholds.
      expect(report['composeVsEncodeProgramFrames0_identical'], isA<bool>());
    },
  );
}
