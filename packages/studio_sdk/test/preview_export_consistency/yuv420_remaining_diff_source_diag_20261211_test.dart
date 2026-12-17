import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Diagnostic (2026-12-11 Asia/Shanghai): remaining plane/RGBA gap sources
/// after input color-tag fix. No pass threshold on product deltas. Not
/// claimed consistent. qp0 / lossless is diagnosis only, not product.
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

/// Spatial / magnitude distribution for Y plane (full-res).
Map<String, Object?> _yDiffDistribution({
  required Uint8List expectedY,
  required Uint8List decodedY,
  required int width,
  required int height,
}) {
  expect(expectedY.length, width * height);
  expect(decodedY.length, width * height);
  final hist = List<int>.filled(256, 0);
  var edgeSum = 0, edgeCount = 0, edgeMax = 0;
  var interiorSum = 0, interiorCount = 0, interiorMax = 0;
  // Sobel-ish: high gradient in expected Y = high-freq proxy
  var highGradSum = 0, highGradCount = 0, highGradMax = 0;
  var lowGradSum = 0, lowGradCount = 0, lowGradMax = 0;
  const edgePx = 4;
  const gradThresh = 24;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = y * width + x;
      final d = (decodedY[i] - expectedY[i]).abs();
      hist[d]++;
      final onEdge =
          x < edgePx || y < edgePx || x >= width - edgePx || y >= height - edgePx;
      if (onEdge) {
        edgeSum += d;
        edgeCount++;
        if (d > edgeMax) edgeMax = d;
      } else {
        interiorSum += d;
        interiorCount++;
        if (d > interiorMax) interiorMax = d;
      }
      if (x > 0 && y > 0 && x + 1 < width && y + 1 < height) {
        final gx = (expectedY[i + 1] - expectedY[i - 1]).abs();
        final gy =
            (expectedY[i + width] - expectedY[i - width]).abs();
        final g = gx + gy;
        if (g >= gradThresh) {
          highGradSum += d;
          highGradCount++;
          if (d > highGradMax) highGradMax = d;
        } else {
          lowGradSum += d;
          lowGradCount++;
          if (d > lowGradMax) lowGradMax = d;
        }
      }
    }
  }
  // Compact hist: only non-zero buckets
  final histNz = <String, int>{};
  for (var i = 0; i < 256; i++) {
    if (hist[i] > 0) histNz['$i'] = hist[i];
  }
  return {
    'edgePxBand': edgePx,
    'edge': {
      'count': edgeCount,
      'max': edgeMax,
      'mean': edgeCount == 0 ? 0 : edgeSum / edgeCount,
    },
    'interior': {
      'count': interiorCount,
      'max': interiorMax,
      'mean': interiorCount == 0 ? 0 : interiorSum / interiorCount,
    },
    'highGradient_expectedY_thresh$gradThresh': {
      'count': highGradCount,
      'max': highGradMax,
      'mean': highGradCount == 0 ? 0 : highGradSum / highGradCount,
    },
    'lowGradient_expectedY': {
      'count': lowGradCount,
      'max': lowGradMax,
      'mean': lowGradCount == 0 ? 0 : lowGradSum / lowGradCount,
    },
    'absDeltaHistogram_nonzero': histNz,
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
    'stream=color_range,color_space,color_transfer,color_primaries,pix_fmt,bit_rate,width,height',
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

Future<Map<String, Object?>> _ffprobeFormatBitrate(String mp4) async {
  final r = await Process.run('ffprobe', [
    '-v',
    'error',
    '-show_entries',
    'format=bit_rate,size,duration',
    '-of',
    'default=noprint_wrappers=1',
    mp4,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  final out = <String, Object?>{};
  for (final line in (r.stdout as String).split('\n')) {
    final i = line.indexOf('=');
    if (i > 0) out[line.substring(0, i)] = line.substring(i + 1).trim();
  }
  out['fileSizeBytes'] = File(mp4).lengthSync();
  return out;
}

/// Parse libx264 "Frame ... QP" lines from verbose ffmpeg stderr.
List<Map<String, Object?>> _parseX264FrameQp(String stderr) {
  final frames = <Map<String, Object?>>[];
  // Typical: Frame I    PSNR ... QP 22.00 ...
  // or: x264 [info]: frame I:1  Avg QP:22.12 ...
  final qpRe = RegExp(
    r'frame\s+([IPB])[:\s].*?Avg QP:\s*([0-9.]+)',
    caseSensitive: false,
  );
  for (final m in qpRe.allMatches(stderr)) {
    frames.add({'type': m.group(1), 'avgQp': double.tryParse(m.group(2)!)});
  }
  final frameLine = RegExp(
    r'Frame\s+([IPB]).*?QP\s+([0-9.]+)',
    caseSensitive: false,
  );
  for (final m in frameLine.allMatches(stderr)) {
    frames.add({'type': m.group(1), 'qp': double.tryParse(m.group(2)!)});
  }
  return frames;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'diag: remaining gap sources — qp0 control, 1vs3 frame product-like, '
    'Y spatial distribution, RGBA decode paths',
    () async {
      if (lib == null) {
        fail('libstudio_media.so missing; set STUDIO_MEDIA_LIBRARY');
      }
      final clip = _inputMp4();
      expect(clip.existsSync(), isTrue, reason: clip.path);

      final root = Directory.systemTemp.createTempSync('yuv420-remain-diag-');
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
        workspaceId: 'yuv420-remain-diag',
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
      final monitor = await compositor.yuv420ToDisplayRgba!(programYuv);

      // --- Product encode (current encodeS1 args; 3 frames) ---
      final productOut = File('${root.path}/product.mp4');
      final encoded = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: snapshot,
        frameCount: 3,
        outputPath: productOut.path,
        fpsNum: 30,
        fpsDen: 1,
        includeProgramFramesForCompare: true,
      );
      expect(productOut.existsSync(), isTrue);
      final productDec = await _decodeFirstYuv420(
        productOut.path,
        '${root.path}/product_dec.yuv',
      );
      final productDeltas = _planeDeltas(
        expectedY: programYuv.y,
        expectedU: programYuv.u,
        expectedV: programYuv.v,
        planar: productDec,
      );
      final productColor = await _ffprobeColor(productOut.path);
      final productFmt = await _ffprobeFormatBitrate(productOut.path);
      final yDist = _yDiffDistribution(
        expectedY: programYuv.y,
        decodedY: productDec.sublist(0, programYuv.y.length),
        width: programYuv.width,
        height: programYuv.height,
      );

      // Manual encode helper: feed exactly one program planar frame N times.
      Future<Map<String, Object?>> encodeManual({
        required String name,
        required List<String> extraVideoArgs,
        required int frameCount,
        bool tagInputColor = true,
        bool verboseX264 = false,
      }) async {
        final raw = File('${root.path}/$name.s1yuv420');
        final sink = raw.openWrite();
        for (var i = 0; i < frameCount; i++) {
          sink.add(programPlanar);
        }
        await sink.close();
        final mp4 = '${root.path}/$name.mp4';
        final args = <String>[
          if (verboseX264) ...['-v', 'verbose'] else ...['-v', 'error'],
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
          raw.path,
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
          '$frameCount',
          '-an',
          '-f',
          'mp4',
          '-y',
          mp4,
        ];
        final r = await Process.run('ffmpeg', args);
        expect(r.exitCode, 0, reason: '${r.stderr}\nargs=$args');
        final dec = await _decodeFirstYuv420(mp4, '${root.path}/$name.dec.yuv');
        final deltas = _planeDeltas(
          expectedY: programYuv.y,
          expectedU: programYuv.u,
          expectedV: programYuv.v,
          planar: dec,
        );
        final color = await _ffprobeColor(mp4);
        final fmt = await _ffprobeFormatBitrate(mp4);
        return {
          'name': name,
          'frameCount': frameCount,
          'tagInputColor': tagInputColor,
          'extraVideoArgs': extraVideoArgs,
          'deltas': deltas,
          'ffprobeColor': color,
          'ffprobeFormat': fmt,
          'x264FrameQpParsed': _parseX264FrameQp(r.stderr as String),
          'stderrTail': () {
            final s = r.stderr as String;
            return s.length > 1200 ? s.substring(s.length - 1200) : s;
          }(),
        };
      }

      // Product-like args (encodeS1 H.264: veryfast/main/4.0; NO -b:v / -crf)
      const productLike = [
        '-preset',
        'veryfast',
        '-profile:v',
        'main',
        '-level',
        '4.0',
      ];

      final qp0Tagged1 = await encodeManual(
        name: 'qp0_tagged_1',
        extraVideoArgs: ['-qp', '0'],
        frameCount: 1,
        tagInputColor: true,
        verboseX264: true,
      );
      final qp0Tagged3 = await encodeManual(
        name: 'qp0_tagged_3',
        extraVideoArgs: ['-qp', '0'],
        frameCount: 3,
        tagInputColor: true,
      );
      // Math-lossless control: FFV1 (not product)
      final ffv1Raw = File('${root.path}/ffv1.s1yuv420');
      ffv1Raw.writeAsBytesSync(programPlanar);
      final ffv1Mp4 = '${root.path}/ffv1.mkv';
      final ffv1Run = await Process.run('ffmpeg', [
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
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-i',
        ffv1Raw.path,
        '-c:v',
        'ffv1',
        '-frames:v',
        '1',
        '-an',
        '-y',
        ffv1Mp4,
      ]);
      expect(ffv1Run.exitCode, 0, reason: '${ffv1Run.stderr}');
      final ffv1Dec =
          await _decodeFirstYuv420(ffv1Mp4, '${root.path}/ffv1.dec.yuv');
      final ffv1Deltas = _planeDeltas(
        expectedY: programYuv.y,
        expectedU: programYuv.u,
        expectedV: programYuv.v,
        planar: ffv1Dec,
      );

      final productLike1 = await encodeManual(
        name: 'product_like_tagged_1',
        extraVideoArgs: productLike,
        frameCount: 1,
        tagInputColor: true,
        verboseX264: true,
      );
      final productLike3 = await encodeManual(
        name: 'product_like_tagged_3',
        extraVideoArgs: productLike,
        frameCount: 3,
        tagInputColor: true,
        verboseX264: true,
      );
      // Same as productLike3 but feed 3 DISTINCT delivery frames via product
      // path already done. Also: 3 copies of frame0 with product-like (above).

      // CRF default is 23 when no -b:v/-crf/-qp — confirm by encoding with
      // explicit -crf 23 and compare deltas to productLike1.
      final crf23_1 = await encodeManual(
        name: 'crf23_tagged_1',
        extraVideoArgs: [...productLike, '-crf', '23'],
        frameCount: 1,
        tagInputColor: true,
        verboseX264: true,
      );

      // --- RGBA domain ---
      Future<Map<String, Object?>> rgbaFromMp4({
        required String label,
        required String mp4,
        List<String> extraArgs = const [],
        String? vf,
      }) async {
        final out = '${root.path}/rgba_$label.rgba';
        final args = <String>[
          '-v',
          'error',
          ...extraArgs,
          '-i',
          mp4,
          '-vf',
          vf ?? r'select=eq(n\,0)',
          '-frames:v',
          '1',
          '-f',
          'rawvideo',
          '-pix_fmt',
          'rgba',
          '-y',
          out,
        ];
        final r = await Process.run('ffmpeg', args);
        expect(r.exitCode, 0, reason: '${r.stderr}');
        final decoded = File(out).readAsBytesSync();
        expect(decoded.length, monitor.rgba.length);
        final diff = measureDeliveryFramePixelDiff(
          preview: monitor,
          exportSample: ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: 0,
              effectEvaluationId: label,
            ),
            width: monitor.width,
            height: monitor.height,
            rgba: Uint8List.fromList(decoded),
          ),
        );
        return {
          'label': label,
          'maxChannelDelta': diff.maxChannelDelta,
          'differingPixelCount': diff.differingPixelCount,
          'identical': diff.identical,
          'json': diff.toJson(),
        };
      }

      // A: product mp4 → rgba (ffmpeg default; uses stream color tags)
      final rgbaDefault = await rgbaFromMp4(
        label: 'product_mp4_default',
        mp4: productOut.path,
      );

      // B: product mp4 → rgba with explicit scale colorspace (bt709 limited)
      final rgbaForced = await rgbaFromMp4(
        label: 'product_mp4_scale_bt709_tv',
        mp4: productOut.path,
        vf:
            r'select=eq(n\,0),scale=in_color_matrix=bt709:in_range=tv:out_color_matrix=bt709:out_range=pc',
      );

      // C: decoded yuv420p → previewProgramYuv420 (same convert as monitor)
      final decYuvProgram = ProgramYuv420Pixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'product-dec-yuv',
        ),
        width: programYuv.width,
        height: programYuv.height,
        y: Uint8List.fromList(
          productDec.sublist(0, programYuv.y.length),
        ),
        u: Uint8List.fromList(
          productDec.sublist(
            programYuv.y.length,
            programYuv.y.length + programYuv.u.length,
          ),
        ),
        v: Uint8List.fromList(
          productDec.sublist(programYuv.y.length + programYuv.u.length),
        ),
      );
      final previewOfDecoded =
          await compositor.yuv420ToDisplayRgba!(decYuvProgram);
      final rgbaViaPreviewPixels = measureDeliveryFramePixelDiff(
        preview: monitor,
        exportSample: previewOfDecoded,
      );

      // D: decoded yuv → ffmpeg rgba with bt709/tv tags (no encode)
      final yuvToRgbaPath = '${root.path}/product_dec_ffmpeg_rgba.rgba';
      final yuv2rgba = await Process.run('ffmpeg', [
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
        '${root.path}/product_dec.yuv',
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-y',
        yuvToRgbaPath,
      ]);
      expect(yuv2rgba.exitCode, 0, reason: '${yuv2rgba.stderr}');
      final rgbaFfmpegFromDecYuv = measureDeliveryFramePixelDiff(
        preview: monitor,
        exportSample: ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'dec-yuv-ffmpeg-rgba',
          ),
          width: monitor.width,
          height: monitor.height,
          rgba: File(yuvToRgbaPath).readAsBytesSync(),
        ),
      );

      // E: program yuv (no encode) → ffmpeg rgba bt709/tv vs monitor
      // (already known 0 from prior diag; reconfirm)
      final progRgbaPath = '${root.path}/program_ffmpeg_rgba.rgba';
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
        () {
          final f = File('${root.path}/program_one.yuv');
          f.writeAsBytesSync(programPlanar);
          return f.path;
        }(),
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-y',
        progRgbaPath,
      ]);
      expect(prog2rgba.exitCode, 0, reason: '${prog2rgba.stderr}');
      final rgbaProgramFfmpeg = measureDeliveryFramePixelDiff(
        preview: monitor,
        exportSample: ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'program-ffmpeg-rgba',
          ),
          width: monitor.width,
          height: monitor.height,
          rgba: File(progRgbaPath).readAsBytesSync(),
        ),
      );

      // F: qp0 mp4 → rgba default vs monitor (should be ~0 if planes 0 and
      // convert agrees)
      final qp0Mp4 = '${root.path}/qp0_tagged_1.mp4';
      final rgbaQp0 = await rgbaFromMp4(
        label: 'qp0_mp4_default',
        mp4: qp0Mp4,
      );

      // Verbose decode of product → rgba to see auto_scale
      final verboseDec = await Process.run('ffmpeg', [
        '-v',
        'verbose',
        '-i',
        productOut.path,
        '-vf',
        r'select=eq(n\,0)',
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-y',
        '${root.path}/verbose_dec.rgba',
      ]);
      final verboseStderr = verboseDec.stderr as String;
      final hasAutoScale = verboseStderr.contains('auto_scale');
      final hasMatrixDiffer =
          verboseStderr.contains('YUV color matrix differs') ||
              verboseStderr.contains('using intermediate RGB');
      String verboseSnippet = verboseStderr;
      // Keep color-related lines
      final colorLines = verboseStderr
          .split('\n')
          .where(
            (l) =>
                l.contains('color') ||
                l.contains('auto_scale') ||
                l.contains('swscale') ||
                l.contains('bt709') ||
                l.contains('range') ||
                l.contains('matrix'),
          )
          .take(40)
          .join('\n');

      // Compare previewOfDecoded vs ffmpeg-from-decYuv (isolates convert
      // difference when planes already differ from program)
      final previewVsFfmpegOnSameDecYuv = measureDeliveryFramePixelDiff(
        preview: previewOfDecoded,
        exportSample: ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'ffmpeg-from-same-dec',
          ),
          width: monitor.width,
          height: monitor.height,
          rgba: File(yuvToRgbaPath).readAsBytesSync(),
        ),
      );

      final qp0D = qp0Tagged1['deltas'] as Map<String, num>;
      final report = <String, Object?>{
        'material': clip.path,
        'deliveryFrameIndex': deliveryFrameIndex,
        'canvas': '${canvasW}x$canvasH',
        'program': '${programYuv.width}x${programYuv.height}',
        'productEncode_args_note':
            'encodeS1 H.264: veryfast/main/level, NO -b:v NO -crf '
            '(libx264 default CRF 23); input tagged bt709/tv',
        'productEncode_yuv420p_vs_program': productDeltas,
        'productEncode_ffprobeColor': productColor,
        'productEncode_ffprobeFormat': productFmt,
        'productEncode_yAbsDelta_distribution': yDist,
        'lossless_controls': {
          'qp0_tagged_1frame': qp0Tagged1,
          'qp0_tagged_3frame_deltas': qp0Tagged3['deltas'],
          'ffv1_tagged_1frame_deltas': ffv1Deltas,
        },
        'productLike_controls_to_explain_42_vs_26': {
          'tagged_1frame_productLike': productLike1,
          'tagged_3frame_samePlaneRepeated_productLike': productLike3,
          'tagged_1frame_explicit_crf23': crf23_1,
          'note':
              'Prior diag table 42/32/33 was manual 1-frame product-like+tagged. '
              'Retest 26/26/26 is product encodeS1 with 3 delivery frames.',
        },
        'rgba_domain': {
          'monitor_is': 'previewProgramYuv420 / preview_pixels of program YUV420 '
              '(BT.709 limited→full RGBA, SWS_CS_ITU709)',
          'A_product_mp4_ffmpeg_default_rgba_vs_monitor': rgbaDefault,
          'B_product_mp4_ffmpeg_scale_bt709_tv_vs_monitor': rgbaForced,
          'C_product_dec_yuv_via_previewProgramYuv420_vs_monitor': {
            'maxChannelDelta': rgbaViaPreviewPixels.maxChannelDelta,
            'differingPixelCount': rgbaViaPreviewPixels.differingPixelCount,
            'identical': rgbaViaPreviewPixels.identical,
            'json': rgbaViaPreviewPixels.toJson(),
            'note':
                'Same display convert as monitor; only plane encode error remains',
          },
          'D_product_dec_yuv_ffmpeg_bt709_tv_rgba_vs_monitor': {
            'maxChannelDelta': rgbaFfmpegFromDecYuv.maxChannelDelta,
            'differingPixelCount': rgbaFfmpegFromDecYuv.differingPixelCount,
            'identical': rgbaFfmpegFromDecYuv.identical,
          },
          'E_program_yuv_ffmpeg_bt709_tv_rgba_vs_monitor_noEncode': {
            'maxChannelDelta': rgbaProgramFfmpeg.maxChannelDelta,
            'differingPixelCount': rgbaProgramFfmpeg.differingPixelCount,
            'identical': rgbaProgramFfmpeg.identical,
          },
          'F_qp0_mp4_default_rgba_vs_monitor': rgbaQp0,
          'previewPixels_vs_ffmpeg_on_SAME_decoded_yuv': {
            'maxChannelDelta': previewVsFfmpegOnSameDecYuv.maxChannelDelta,
            'differingPixelCount':
                previewVsFfmpegOnSameDecYuv.differingPixelCount,
            'identical': previewVsFfmpegOnSameDecYuv.identical,
            'note':
                'If non-zero, ffmpeg YUV→RGBA ≠ preview_pixels on identical planes',
          },
          'verbose_decode_product_to_rgba': {
            'exitCode': verboseDec.exitCode,
            'hasAutoScale': hasAutoScale,
            'hasMatrixDifferLanguage': hasMatrixDiffer,
            'colorRelatedLines': colorLines,
          },
        },
        'structural_checks': {
          'qp0_tagged_maxY': qp0D['maxAbsDeltaY'],
          'qp0_tagged_maxU': qp0D['maxAbsDeltaU'],
          'qp0_tagged_maxV': qp0D['maxAbsDeltaV'],
          'ffv1_maxY': ffv1Deltas['maxAbsDeltaY'],
          'program_ffmpeg_rgba_maxChannel': rgbaProgramFfmpeg.maxChannelDelta,
        },
        'note':
            'Diagnostic only. Not a consistency claim. Do not change product '
            'bitrate. Do not loosen assertions to shrink numbers.',
      };

      // Persist report for the doc
      final reportFile = File(
        '/workspace/studio-preview-export-consistency-v6-code/artifacts/'
        'preview-export-consistency-gap-diag-20261211/'
        'remaining-diff-source-report-20261211.json',
      );
      reportFile.parent.createSync(recursive: true);
      reportFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(report),
      );

      print('YUV420_REMAINING_DIFF_SOURCE_DIAG $report');

      // Structural: lossless paths must preserve planes when tagged.
      expect(qp0D['maxAbsDeltaY'], 0);
      expect(qp0D['maxAbsDeltaU'], 0);
      expect(qp0D['maxAbsDeltaV'], 0);
      expect(ffv1Deltas['maxAbsDeltaY'], 0);
      expect(ffv1Deltas['maxAbsDeltaU'], 0);
      expect(ffv1Deltas['maxAbsDeltaV'], 0);
      expect(rgbaProgramFfmpeg.maxChannelDelta, 0);
    },
  );
}
