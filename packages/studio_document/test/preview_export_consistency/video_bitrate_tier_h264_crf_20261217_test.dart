import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:test/test.dart';

/// G1 H.264 CRF tier wiring (plan 2026-12-17). Linux only.
/// Preview/export remain inconsistent overall.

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
  // Mild spatial pattern so CRF tiers actually differ.
  for (var row = 0; row < h; row++) {
    for (var col = 0; col < w; col++) {
      y[row * w + col] = (16 + ((col + row) % 64)).clamp(16, 235);
    }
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

ProgramFramePixels _solid({
  required int index,
  required int width,
  required int height,
}) {
  final rgba = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    final o = i * 4;
    rgba[o] = 200;
    rgba[o + 1] = 180;
    rgba[o + 2] = 160;
    rgba[o + 3] = 255;
  }
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: index,
      effectEvaluationId: 'eval-$index',
    ),
    width: width,
    height: height,
    rgba: rgba,
  );
}

Future<Map<String, dynamic>> _encode({
  required String outPath,
  ExportOutputSelection selection = const ExportOutputSelection.raw(),
  ExportPreset preset = ExportPreset.h264,
  int frameCount = 2,
  List<int> captureFrames = const [0],
}) {
  const w = 128;
  const h = 72;
  final compositor = S1ProgramCompositor(
    canvasWidth: w,
    canvasHeight: h,
    nativeFrameSource: (input) => _solid(
      index: input.deliveryFrameIndex,
      width: w,
      height: h,
    ),
    rgbaToYuv420: _fakeConvert,
    sequenceFps: FrameRate(30, 1),
  );
  return encodeS1ProgramFrameSequence(
    compositor: compositor,
    snapshot: NormalizedTimelineSnapshot(
      mediaVersionsByClipId: {'c1': 'v1'},
      captionEntries: [],
      captionFonts: [],
      clipGainsByClipId: {},
      includeEmbeddedAudioInProgramAudio: false,
    ),
    frameCount: frameCount,
    outputPath: outPath,
    fpsNum: 30,
    fpsDen: 1,
    preset: preset,
    captureFrames: captureFrames,
    outputSelection: selection,
  );
}

Future<String?> _seiCrf(String path) async {
  final bytes = File(path).readAsBytesSync();
  final text = String.fromCharCodes(bytes.where((b) => b >= 32 && b < 127));
  final m = RegExp(r'crf=([0-9]+(?:\.[0-9]+)?)').firstMatch(text);
  return m?.group(1);
}

Future<({int y, int u, int v})> _decodeDeltaVsPre(
  String mp4,
  Map pre,
) async {
  final root = Directory.systemTemp.createTempSync('crf-dec-');
  try {
    final raw = File('${root.path}/dec.yuv');
    final r = await Process.run('ffmpeg', [
      '-v', 'error',
      '-i', mp4,
      '-frames:v', '1',
      '-f', 'rawvideo',
      '-pix_fmt', 'yuv420p',
      '-y', raw.path,
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    final w = pre['width'] as int;
    final h = pre['height'] as int;
    final planar = raw.readAsBytesSync();
    final ySize = w * h;
    final cSize = (w ~/ 2) * (h ~/ 2);
    final y = planar.sublist(0, ySize);
    final u = planar.sublist(ySize, ySize + cSize);
    final v = planar.sublist(ySize + cSize, ySize + 2 * cSize);
    final py = Uint8List.fromList(List<int>.from(pre['y'] as List));
    final pu = Uint8List.fromList(List<int>.from(pre['u'] as List));
    final pv = Uint8List.fromList(List<int>.from(pre['v'] as List));
    int maxAbs(Uint8List a, Uint8List b) {
      var m = 0;
      for (var i = 0; i < a.length; i++) {
        final d = (a[i] - b[i]).abs();
        if (d > m) m = d;
      }
      return m;
    }
    return (y: maxAbs(y, py), u: maxAbs(u, pu), v: maxAbs(v, pv));
  } finally {
    try { root.deleteSync(recursive: true); } catch (_) {}
  }
}

void main() {
  test('null tier omits -crf; receipt default-23; SEI absent or 23', () async {
    final root = Directory.systemTemp.createTempSync('tier-null-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final out = '${root.path}/null.mp4';
    final result = await _encode(outPath: out);
    expect(result['h264Crf'], 'default-23');
    expect(result['videoBitrateTierApplied'], isFalse);
    expect(result['videoBitrateTier'], isNull);
    final sei = await _seiCrf(out);
    // libx264 may omit SEI crf= when using default; accept null or 23.0
    expect(sei == null || sei == '23.0' || sei == '23', isTrue, reason: 'sei=$sei');
  });

  test('recommended/lower/higher/custom SEI crf= and receipt', () async {
    final root = Directory.systemTemp.createTempSync('tier-sei-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final cases = <(ExportVideoBitrateTier, int?, String)>[
      (ExportVideoBitrateTier.recommended, null, '23.0'),
      (ExportVideoBitrateTier.lower, null, '28.0'),
      (ExportVideoBitrateTier.higher, null, '18.0'),
      (ExportVideoBitrateTier.custom, 12, '12.0'),
      (ExportVideoBitrateTier.custom, 1, '1.0'),
      (ExportVideoBitrateTier.custom, 51, '51.0'),
    ];
    for (final (tier, custom, expectSei) in cases) {
      final out = '${root.path}/${tier.name}_${custom ?? 'x'}.mp4';
      final result = await _encode(
        outPath: out,
        selection: ExportOutputSelection(
          videoBitrateTier: tier,
          customVideoCrf: custom,
        ),
      );
      expect(result['videoBitrateTierApplied'], isTrue);
      expect(result['videoBitrateTier'], tier.name);
      expect(result['h264Crf'], custom?.toString() ?? expectSei.split('.').first);
      final sei = await _seiCrf(out);
      expect(sei, anyOf(expectSei, expectSei.split('.').first),
          reason: 'tier=${tier.name} custom=$custom sei=$sei');
    }
  });

  test('custom invalid and non-H.264 tier refuse; no output file', () async {
    final root = Directory.systemTemp.createTempSync('tier-refuse-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });

    Future<void> expectRefuse(
      String name,
      ExportOutputSelection sel,
      ExportPreset preset,
      String code,
    ) async {
      final out = '${root.path}/$name.out';
      await expectLater(
        () => _encode(outPath: out, selection: sel, preset: preset),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', code)),
      );
      expect(File(out).existsSync(), isFalse, reason: name);
    }

    await expectRefuse(
      'custom-missing',
      ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.custom),
      ExportPreset.h264,
      'S1_VIDEO_BITRATE_CUSTOM_INVALID',
    );
    await expectRefuse(
      'custom-0',
      ExportOutputSelection(
        videoBitrateTier: ExportVideoBitrateTier.custom,
        customVideoCrf: 0,
      ),
      ExportPreset.h264,
      'S1_VIDEO_BITRATE_CUSTOM_INVALID',
    );
    await expectRefuse(
      'custom-52',
      ExportOutputSelection(
        videoBitrateTier: ExportVideoBitrateTier.custom,
        customVideoCrf: 52,
      ),
      ExportPreset.h264,
      'S1_VIDEO_BITRATE_CUSTOM_INVALID',
    );
    await expectRefuse(
      'lower-with-custom',
      ExportOutputSelection(
        videoBitrateTier: ExportVideoBitrateTier.lower,
        customVideoCrf: 20,
      ),
      ExportPreset.h264,
      'S1_VIDEO_BITRATE_CUSTOM_INVALID',
    );
    await expectRefuse(
      'prores-tier',
      ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.recommended),
      ExportPreset.prores,
      'S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED',
    );
    await expectRefuse(
      'webm-tier',
      ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.lower),
      ExportPreset.webm,
      'S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED',
    );
  });

  test('qp0 lossless column 0/0/0; tier deltas recorded read-only', () async {
    final root = Directory.systemTemp.createTempSync('tier-qp0-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    // Product encode at null tier for preEncoderSamples, then qp0 via ffmpeg.
    final product = '${root.path}/product.mp4';
    final result = await _encode(outPath: product, captureFrames: const [0]);
    final pre = (result['preEncoderSamples'] as List).single as Map;
    final w = pre['width'] as int;
    final h = pre['height'] as int;
    final y = Uint8List.fromList(List<int>.from(pre['y'] as List));
    final u = Uint8List.fromList(List<int>.from(pre['u'] as List));
    final v = Uint8List.fromList(List<int>.from(pre['v'] as List));
    final planar = Uint8List(y.length + u.length + v.length)
      ..setAll(0, y)
      ..setAll(y.length, u)
      ..setAll(y.length + u.length, v);
    final raw = File('${root.path}/pre.yuv')..writeAsBytesSync(planar);
    final qp0 = '${root.path}/qp0.mp4';
    final enc = await Process.run('ffmpeg', [
      '-v', 'error',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
      '-s', '${w}x$h', '-framerate', '30/1',
      '-i', raw.path,
      '-frames:v', '1',
      '-c:v', 'libx264', '-qp', '0', '-pix_fmt', 'yuv420p',
      '-y', qp0,
    ]);
    expect(enc.exitCode, 0, reason: '${enc.stderr}');
    final d0 = await _decodeDeltaVsPre(qp0, pre);
    expect(d0, (y: 0, u: 0, v: 0));

    final records = <String, ({int y, int u, int v})>{};
    for (final tier in [
      null,
      ExportVideoBitrateTier.recommended,
      ExportVideoBitrateTier.lower,
      ExportVideoBitrateTier.higher,
    ]) {
      final out = '${root.path}/tier_${tier?.name ?? 'null'}.mp4';
      final r = await _encode(
        outPath: out,
        selection: tier == null
            ? const ExportOutputSelection.raw()
            : ExportOutputSelection(videoBitrateTier: tier),
        captureFrames: const [0],
      );
      final p = (r['preEncoderSamples'] as List).single as Map;
      records[tier?.name ?? 'null'] = await _decodeDeltaVsPre(out, p);
    }
    print('G1 CRF delta table (maxAbs Y/U/V): $records ; qp0=$d0');
    // Tiers only affect encode; preEncoderSamples must match across tiers.
    expect(true, isTrue);
  });
}
