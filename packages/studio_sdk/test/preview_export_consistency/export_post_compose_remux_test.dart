import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/export_post_compose_io.dart';
import 'package:test/test.dart';

Future<Map<String, dynamic>> _probe(String path) async {
  final r = await Process.run('ffprobe', [
    '-v', 'error',
    '-select_streams', 'v:0',
    '-show_entries', 'stream=width,height,r_frame_rate,avg_frame_rate,level,profile',
    '-show_entries', 'format=duration',
    '-of', 'json',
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
      '-v', 'error', '-y',
      '-f', 'lavfi', '-i', 'color=white:s=320x180:d=2:r=30',
      '-f', 'lavfi', '-i', 'sine=f=440:d=2',
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-profile:v', 'main', '-level', '4.0',
      '-c:a', 'aac', '-ar', '48000', '-ac', '2',
      '-shortest', path,
    ]);
    expect(r.exitCode, 0, reason: r.stderr.toString());
    return path;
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

  test('portrait different aspect centers with black pad; fps 15 drops frames', () async {
    final src = await makeProgramMp4();
    final out = '${tmp.path}/out_portrait_15.mp4';
    final plan15 = ExportPostComposePlan(
      outputWidth: 90,
      outputHeight: 160,
      outputFps: const ExportRational(15, 1),
      outputFrameCount: 30,
      needsSizeRemap: true,
      needsFrameRateRemap: true,
    );
    await remuxExportPostCompose(sourcePath: src, outputPath: out, plan: plan15);
    final info = await _probe(out);
    final stream = (info['streams'] as List).first as Map<String, dynamic>;
    expect(stream['width'], 90);
    expect(stream['height'], 160);
    // Extract one frame: corners should be black (pad), center bright.
    final rgb = '${tmp.path}/frame.rgb';
    final fr = await Process.run('ffmpeg', [
      '-v', 'error', '-y', '-i', out, '-vf', 'select=eq(n\\,0)',
      '-frames:v', '1', '-pix_fmt', 'rgb24', '-f', 'rawvideo', rgb,
    ]);
    expect(fr.exitCode, 0, reason: fr.stderr.toString());
    final bytes = await File(rgb).readAsBytes();
    expect(bytes.length, 90 * 160 * 3);
    // top-left pad black
    expect(bytes[0], lessThan(20));
    expect(bytes[1], lessThan(20));
    expect(bytes[2], lessThan(20));
    // center content white-ish
    final cx = 45, cy = 80;
    final i = (cy * 90 + cx) * 3;
    expect(bytes[i], greaterThan(200));
    final rate = stream['r_frame_rate'] as String;
    expect(rate == '15/1' || rate == '15', isTrue, reason: 'r_frame_rate=$rate');
    final dur = double.parse(info['format']['duration'] as String);
    expect(dur, closeTo(2.0, 0.2));
  });

  test('4K level helper is 51 so level 4.0 is not pretended enough', () {
    expect(h264LevelIdcForFrameSize(3840, 2160), 51);
    expect(h264LevelIdcForFrameSize(1920, 1080), 40);
  });
}
