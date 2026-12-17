import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_offline_program_frame_export.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

/// Task 4: ProRes and S1 WebM take the same final YUV420 program frame.
/// Record output pix_fmt; ProRes remains not-consistent (storage format change).
ProgramYuv420Pixels _fakeConvert(ProgramFramePixels rgba) {
  final w = rgba.width;
  final h = rgba.height;
  if ((w & 1) != 0 || (h & 1) != 0) {
    throw const StudioException('PROGRAM_FRAME_ODD_DIMENSION');
  }
  final y = Uint8List(w * h);
  final u = Uint8List((w ~/ 2) * (h ~/ 2));
  final v = Uint8List((w ~/ 2) * (h ~/ 2));
  for (var i = 0; i < w * h; i++) {
    final o = i * 4;
    y[i] = ((rgba.rgba[o] * 66 + rgba.rgba[o + 1] * 129 + rgba.rgba[o + 2] * 25 +
                128) >>
            8) +
        16;
    if (y[i] > 235) y[i] = 235;
  }
  u.fillRange(0, u.length, 128);
  v.fillRange(0, v.length, 128);
  return ProgramYuv420Pixels(
    frame: rgba.frame,
    width: w,
    height: h,
    y: y,
    u: u,
    v: v,
  );
}

ProgramFramePixels _solid(int index, int w, int h) {
  final rgba = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    final o = i * 4;
    rgba[o] = 180;
    rgba[o + 1] = 60;
    rgba[o + 2] = 90;
    rgba[o + 3] = 255;
  }
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: index,
      effectEvaluationId: 'eval-$index',
    ),
    width: w,
    height: h,
    rgba: rgba,
  );
}

Future<String?> _ffprobePixFmt(String path) async {
  final r = await Process.run('ffprobe', [
    '-v',
    'error',
    '-select_streams',
    'v:0',
    '-show_entries',
    'stream=pix_fmt',
    '-of',
    'json',
    path,
  ]);
  if (r.exitCode != 0) return null;
  final json = jsonDecode(r.stdout as String) as Map<String, dynamic>;
  final streams = json['streams'] as List?;
  if (streams == null || streams.isEmpty) return null;
  return (streams.first as Map)['pix_fmt'] as String?;
}

void main() {
  test('ProRes encode feeds YUV420 raw; record output pix_fmt as not consistent',
      () async {
    final compositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) =>
          _solid(input.deliveryFrameIndex, 16, 8),
      rgbaToYuv420: _fakeConvert,
    );
    final root = Directory.systemTemp.createTempSync('s1-prores-yuv420-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final out = '${root.path}/program.mov';
    final result = await encodeS1ProgramFrameSequence(
      compositor: compositor,
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'v1'},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      frameCount: 1,
      outputPath: out,
      fpsNum: 30,
      fpsDen: 1,
      preset: ExportPreset.prores,
      captureFrames: const [0],
    );
    expect(File(out).existsSync(), isTrue);
    expect(result['rawPixFmt'], 'yuv420p');
    expect(result['ffmpegInputPixFmt'], 'yuv420p');
    final cap = (result['preEncoderSamples'] as List).first as Map;
    expect(cap['stage'], 'program-yuv420-before-first-encode');
    final pixFmt = await _ffprobePixFmt(out);
    expect(pixFmt, isNotNull);
    // Record measured output; prior RGBA input was yuv444p10le; yuv420p input
    // previously measured yuv422p10le. Either way ProRes remains not-consistent.
    result['measuredOutputPixFmt'] = pixFmt;
    result['proresConsistency'] = 'not-consistent';
    result['proresNote'] =
        'Same YUV420 program frame as input; ProRes cannot store yuv420p '
        '(encoder supports yuv422p10le/yuv444p10le/yuva444p10le). '
        'Measured output pix_fmt=$pixFmt. Do not claim ProRes consistent.';
    expect(result['proresConsistency'], 'not-consistent');
    // Write audit snippet for docs.
    final audit = File(
      '${Directory.current.path}/../../docs/studio/preview-export-consistency/'
      'prores-yuv420-input-pixfmt-20261211.md',
    );
    // Resolve from package dir or repo root.
    final candidates = [
      File('docs/studio/preview-export-consistency/prores-yuv420-input-pixfmt-20261211.md'),
      File('../../docs/studio/preview-export-consistency/prores-yuv420-input-pixfmt-20261211.md'),
    ];
    final auditFile = candidates.firstWhere(
      (f) => f.parent.existsSync(),
      orElse: () => candidates.last,
    );
    auditFile.parent.createSync(recursive: true);
    auditFile.writeAsStringSync(
      '# ProRes from final YUV420 — measured pix_fmt (2026-12-11 Asia/Shanghai)\n\n'
      '- Input to ffmpeg: rawvideo `-pix_fmt yuv420p` (final program frame).\n'
      '- Measured output pix_fmt: `$pixFmt`.\n'
      '- Prior audit (RGBA input): `yuv444p10le`.\n'
      '- Prior standalone yuv420p→prores_ks: `yuv422p10le`.\n'
      '- **ProRes remains not-consistent** (storage format change 4:2:0→encoder format).\n'
      '- Not a consistency claim. Linux only.\n',
    );
    expect(pixFmt, anyOf('yuv422p10le', 'yuv444p10le', 'yuva444p10le'));
  });

  test('WebM encode feeds same YUV420; record output pix_fmt; not Web endpoint',
      () async {
    final compositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) =>
          _solid(input.deliveryFrameIndex, 16, 8),
      rgbaToYuv420: _fakeConvert,
    );
    final root = Directory.systemTemp.createTempSync('s1-webm-yuv420-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final out = '${root.path}/program.webm';
    final result = await encodeS1ProgramFrameSequence(
      compositor: compositor,
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'v1'},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      frameCount: 1,
      outputPath: out,
      fpsNum: 30,
      fpsDen: 1,
      preset: ExportPreset.webm,
      captureFrames: const [0],
    );
    expect(File(out).existsSync(), isTrue);
    expect(result['rawPixFmt'], 'yuv420p');
    expect(result['ffmpegInputPixFmt'], 'yuv420p');
    final cap = (result['preEncoderSamples'] as List).first as Map;
    expect(cap['stage'], 'program-yuv420-before-first-encode');
    final pixFmt = await _ffprobePixFmt(out);
    expect(pixFmt, isNotNull);
    result['measuredOutputPixFmt'] = pixFmt;
    result['webmNote'] =
        'S1 WebM preset (not Web endpoint). Input is final YUV420. '
        'Measured output pix_fmt=$pixFmt. Do not claim WebM consistent.';
    final candidates = [
      File('docs/studio/preview-export-consistency/webm-yuv420-input-pixfmt-20261211.md'),
      File('../../docs/studio/preview-export-consistency/webm-yuv420-input-pixfmt-20261211.md'),
    ];
    final auditFile = candidates.firstWhere(
      (f) => f.parent.existsSync(),
      orElse: () => candidates.last,
    );
    auditFile.parent.createSync(recursive: true);
    auditFile.writeAsStringSync(
      '# S1 WebM from final YUV420 — measured pix_fmt (2026-12-11 Asia/Shanghai)\n\n'
      '- Input to ffmpeg: rawvideo `-pix_fmt yuv420p` (final program frame).\n'
      '- Measured output pix_fmt: `$pixFmt`.\n'
      '- WebM here is an export preset, **not** the Web endpoint (Web low priority).\n'
      '- Do not claim WebM consistent. Linux only.\n',
    );
  });
}
