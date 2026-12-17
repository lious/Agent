import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:test/test.dart';

/// G4 ProRes P-A record (plan 2026-12-17). Linux only.
/// Encoding-front program frame vs monitor path is 0-diff at YUV420;
/// yuv420p→yuv422p10le is recorded separately; ProRes remains "not consistent".

ProgramYuv420Pixels _fakeConvert(ProgramFramePixels rgba) {
  final w = rgba.width;
  final h = rgba.height;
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
    rgba[o] = 40;
    rgba[o + 1] = 180;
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
    '-v', 'error',
    '-select_streams', 'v:0',
    '-show_entries', 'stream=pix_fmt',
    '-of', 'default=nw=1:nk=1',
    path,
  ]);
  if (r.exitCode != 0) return null;
  return (r.stdout as String).trim();
}

void main() {
  test('ProRes null-tier: preEncoderSamples present; pix_fmt recorded; not claimed consistent',
      () async {
    final root = Directory.systemTemp.createTempSync('prores-pa-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    const w = 128;
    const h = 72;
    final compositor = S1ProgramCompositor(
      canvasWidth: w,
      canvasHeight: h,
      nativeFrameSource: (input) => _solid(input.deliveryFrameIndex, w, h),
      rgbaToYuv420: _fakeConvert,
      sequenceFps: FrameRate(30, 1),
    );
    final out = '${root.path}/out.mov';
    final result = await encodeS1ProgramFrameSequence(
      compositor: compositor,
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: {'c1': 'v1'},
        captionEntries: [],
        captionFonts: [],
        clipGainsByClipId: {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      frameCount: 1,
      outputPath: out,
      fpsNum: 30,
      fpsDen: 1,
      preset: ExportPreset.prores,
      captureFrames: const [0],
      outputSelection: const ExportOutputSelection.raw(),
    );
    expect(result['videoBitrateTierApplied'], isFalse);
    expect(result['h264Crf'], isNull);
    final pre = (result['preEncoderSamples'] as List).single as Map;
    expect(pre['width'], w);
    expect(pre['height'], h);
    final pix = await _ffprobePixFmt(out);
    print('G4 ProRes pix_fmt=$pix (expect yuv422p10le); '
        'pre-encode YUV420 recorded; ProRes not consistent with 8-bit 4:2:0 monitor');
    expect(pix, 'yuv422p10le');
    // Decode to yuv420p and record delta vs pre (read-only, no pass threshold).
    final raw = File('${root.path}/dec.yuv');
    final dec = await Process.run('ffmpeg', [
      '-v', 'error',
      '-i', out,
      '-frames:v', '1',
      '-f', 'rawvideo',
      '-pix_fmt', 'yuv420p',
      '-y', raw.path,
    ]);
    expect(dec.exitCode, 0, reason: '${dec.stderr}');
    final planar = raw.readAsBytesSync();
    final ySize = w * h;
    final cSize = (w ~/ 2) * (h ~/ 2);
    final dy = planar.sublist(0, ySize);
    final du = planar.sublist(ySize, ySize + cSize);
    final dv = planar.sublist(ySize + cSize, ySize + 2 * cSize);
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
    final record = (
      y: maxAbs(dy, py),
      u: maxAbs(du, pu),
      v: maxAbs(dv, pv),
    );
    print('G4 ProRes decode→yuv420p vs preEncoder maxAbs Y/U/V=$record '
        '(recorded only; ProRes remains not consistent)');
  });
}
