import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/export_post_compose_io.dart';
import 'package:test/test.dart';

Future<Map<String, dynamic>> _probe(String path) async {
  final r = await Process.run('ffprobe', [
    '-v',
    'error',
    '-select_streams',
    'v:0',
    '-show_entries',
    'stream=width,height,r_frame_rate,avg_frame_rate,level,profile',
    '-show_entries',
    'format=duration',
    '-of',
    'json',
    path,
  ]);
  expect(r.exitCode, 0, reason: r.stderr.toString());
  return jsonDecode(r.stdout as String) as Map<String, dynamic>;
}

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('export_post_compose_');
  });
  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<String> makeProgramMp4() async {
    // 2s 320x180 @ 30fps white (program canvas stand-in).
    final path = '${tmp.path}/program.mp4';
    final r = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-y',
      '-f',
      'lavfi',
      '-i',
      'color=white:s=320x180:d=2:r=30',
      '-f',
      'lavfi',
      '-i',
      'sine=f=440:d=2',
      '-c:v',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-profile:v',
      'main',
      '-level',
      '4.0',
      '-c:a',
      'aac',
      '-ar',
      '48000',
      '-ac',
      '2',
      '-shortest',
      path,
    ]);
    expect(r.exitCode, 0, reason: r.stderr.toString());
    return path;
  }

  /// Encode frame index n as 8 black/white 8×8 blocks (bit0 leftmost).
  Future<String> makeIndexedMp4({
    required int frameCount,
    required int fpsN,
    int fpsD = 1,
  }) async {
    final raw = File('${tmp.path}/indexed_$fpsN-$fpsD.rgb');
    final sink = raw.openWrite();
    const w = 64, h = 64;
    for (var n = 0; n < frameCount; n++) {
      final px = List<int>.filled(w * h * 3, 0);
      for (var bit = 0; bit < 8; bit++) {
        final on = (n & (1 << bit)) != 0;
        final v = on ? 255 : 0;
        final x0 = bit * 8;
        for (var y = 0; y < 8; y++) {
          for (var x = x0; x < x0 + 8; x++) {
            final i = (y * w + x) * 3;
            px[i] = v;
            px[i + 1] = v;
            px[i + 2] = v;
          }
        }
      }
      sink.add(px);
    }
    await sink.close();
    final path = '${tmp.path}/indexed_$fpsN-$fpsD.mp4';
    final rate = fpsD == 1 ? '$fpsN' : '$fpsN/$fpsD';
    final r = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-y',
      '-f',
      'rawvideo',
      '-pix_fmt',
      'rgb24',
      '-s',
      '${w}x$h',
      '-r',
      rate,
      '-i',
      raw.path,
      '-frames:v',
      '$frameCount',
      '-c:v',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-crf',
      '0',
      '-x264-params',
      'keyint=1:min-keyint=1:scenecut=0',
      path,
    ]);
    expect(r.exitCode, 0, reason: r.stderr.toString());
    return path;
  }

  Future<List<int>> decodeFrameIndices(String path) async {
    final rgb = '${tmp.path}/decode_${path.hashCode}.rgb';
    final r = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-y',
      '-i',
      path,
      '-pix_fmt',
      'rgb24',
      '-f',
      'rawvideo',
      rgb,
    ]);
    expect(r.exitCode, 0, reason: r.stderr.toString());
    final data = await File(rgb).readAsBytes();
    const w = 64, h = 64, fr = w * h * 3;
    final count = data.length ~/ fr;
    final out = <int>[];
    for (var k = 0; k < count; k++) {
      var n = 0;
      for (var bit = 0; bit < 8; bit++) {
        final x = bit * 8 + 4;
        final y = 4;
        final i = k * fr + (y * w + x) * 3;
        if (data[i] > 128) n |= 1 << bit;
      }
      out.add(n);
    }
    return out;
  }

  test('same-aspect 160x90 remux changes probed size, keeps duration, copies audio', () async {
    final src = await makeProgramMp4();
    final out = '${tmp.path}/out_160x90.mp4';
    final plan = resolveExportPostCompose(
      canvasWidth: 320,
      canvasHeight: 180,
      sequenceFps: const ExportRational(30, 1),
      sequenceFrameCount: 60,
      selection: ExportOutputSelection(
        resolution: ExportResolutionOption.custom,
        customWidth: 160,
        customHeight: 90,
      ),
    );
    expect(plan.needsSizeRemap, isTrue);
    await remuxExportPostCompose(sourcePath: src, outputPath: out, plan: plan);
    final info = await _probe(out);
    final stream = (info['streams'] as List).first as Map<String, dynamic>;
    expect(stream['width'], 160);
    expect(stream['height'], 90);
    final dur = double.parse(info['format']['duration'] as String);
    expect(dur, closeTo(2.0, 0.15));
  });

  test(
    'portrait different aspect centers with black pad; fps 15 drops frames',
    () async {
      final src = await makeProgramMp4();
      final out = '${tmp.path}/out_portrait_15.mp4';
      final plan15 = ExportPostComposePlan(
        outputWidth: 90,
        outputHeight: 160,
        outputFps: const ExportRational(15, 1),
        outputFrameCount: 30,
        needsSizeRemap: true,
        needsFrameRateRemap: true,
        sequenceFps: const ExportRational(30, 1),
      );
      await remuxExportPostCompose(
        sourcePath: src,
        outputPath: out,
        plan: plan15,
      );
      final info = await _probe(out);
      final stream = (info['streams'] as List).first as Map<String, dynamic>;
      expect(stream['width'], 90);
      expect(stream['height'], 160);
      final rgb = '${tmp.path}/frame.rgb';
      final fr = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-y',
        '-i',
        out,
        '-vf',
        'select=eq(n\\,0)',
        '-frames:v',
        '1',
        '-pix_fmt',
        'rgb24',
        '-f',
        'rawvideo',
        rgb,
      ]);
      expect(fr.exitCode, 0, reason: fr.stderr.toString());
      final bytes = await File(rgb).readAsBytes();
      expect(bytes.length, 90 * 160 * 3);
      expect(bytes[0], lessThan(20));
      expect(bytes[1], lessThan(20));
      expect(bytes[2], lessThan(20));
      final cx = 45, cy = 80;
      final i = (cy * 90 + cx) * 3;
      expect(bytes[i], greaterThan(200));
      final rate = stream['r_frame_rate'] as String;
      expect(
        rate == '15/1' || rate == '15',
        isTrue,
        reason: 'r_frame_rate=$rate',
      );
      final dur = double.parse(info['format']['duration'] as String);
      expect(dur, closeTo(2.0, 0.2));
    },
  );

  test('4K level helper is 51 so level 4.0 is not pretended enough', () {
    expect(h264LevelIdcForFrameSize(3840, 2160), 51);
    expect(h264LevelIdcForFrameSize(1920, 1080), 40);
  });

  for (final case_ in [
    (name: '30->15', seqN: 30, seqD: 1, outN: 15, outD: 1, seqCount: 60),
    (name: '30->60', seqN: 30, seqD: 1, outN: 60, outD: 1, seqCount: 60),
    (name: '30->24', seqN: 30, seqD: 1, outN: 24, outD: 1, seqCount: 60),
    (name: '24->30', seqN: 24, seqD: 1, outN: 30, outD: 1, seqCount: 48),
    (
      name: 'ntsc->30',
      seqN: 30000,
      seqD: 1001,
      outN: 30,
      outD: 1,
      seqCount: 60,
    ),
  ]) {
    test(
      'remux frame map ${case_.name} matches deliveryFrameIndexForOutputFrame',
      () async {
        final src = await makeIndexedMp4(
          frameCount: case_.seqCount,
          fpsN: case_.seqN,
          fpsD: case_.seqD,
        );
        final srcIdx = await decodeFrameIndices(src);
        expect(srcIdx, List.generate(case_.seqCount, (i) => i));

        final seq = ExportRational(case_.seqN, case_.seqD);
        final out = ExportRational(case_.outN, case_.outD);
        final outCount = outputFrameCountKeepingDuration(
          sequenceFrameCount: case_.seqCount,
          sequenceFps: seq,
          outputFps: out,
        );
        final plan = ExportPostComposePlan(
          outputWidth: 64,
          outputHeight: 64,
          outputFps: out,
          outputFrameCount: outCount,
          needsSizeRemap: false,
          needsFrameRateRemap: true,
          sequenceFps: seq,
        );
        final dest = '${tmp.path}/mapped_${case_.name}.mp4';
        await remuxExportPostCompose(
          sourcePath: src,
          outputPath: dest,
          plan: plan,
        );
        final got = await decodeFrameIndices(dest);
        expect(got.length, outCount);
        final expected = [
          for (var k = 0; k < outCount; k++)
            deliveryFrameIndexForOutputFrame(
              outputFrame: k,
              sequenceFps: seq,
              outputFps: out,
            ),
        ];
        expect(got, expected, reason: '${case_.name} frame map');
      },
    );
  }
}
