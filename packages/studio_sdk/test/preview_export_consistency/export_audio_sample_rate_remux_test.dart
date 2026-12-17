import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/export_post_compose_io.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('export_audio_sr_');
  });
  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test(
    '48k AAC file remuxed to 44.1 keeps duration, changes sample rate',
    () async {
      final src = '${tmp.path}/src48.mp4';
      final made = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-y',
        '-f',
        'lavfi',
        '-i',
        'color=white:s=64x64:d=1:r=30',
        '-f',
        'lavfi',
        '-i',
        'sine=f=440:d=1',
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-c:a',
        'aac',
        '-ar',
        '48000',
        '-ac',
        '2',
        '-b:a',
        '192k',
        '-shortest',
        src,
      ]);
      expect(made.exitCode, 0, reason: made.stderr.toString());
      final out = '${tmp.path}/out441.mp4';
      await remuxExportAudioSampleRate(
        sourcePath: src,
        outputPath: out,
        sampleRateHz: 44100,
        expectedSampleCount: 44100,
      );
      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-show_entries',
        'stream=codec_type,sample_rate',
        '-show_entries',
        'format=duration',
        '-of',
        'json',
        out,
      ]);
      expect(probe.exitCode, 0, reason: probe.stderr.toString());
      final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
      final audio = (info['streams'] as List)
          .cast<Map<String, dynamic>>()
          .singleWhere((s) => s['codec_type'] == 'audio');
      expect(audio['sample_rate'], '44100');
      final dur = double.parse(info['format']['duration'] as String);
      expect(dur, closeTo(1.0, 0.15));
    },
  );
}
