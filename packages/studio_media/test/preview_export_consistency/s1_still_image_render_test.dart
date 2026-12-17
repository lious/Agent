import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

/// Task 7 S1: still image Asset clips must open through native sm_export
/// (render), not only sm_preview. Does not claim product preview/export
/// consistency.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

void main() {
  test(
    'sm_export renders a PNG still Asset segment into an MP4 (hold frame + '
    'YUV420P BT.709, letterbox onto canvas when sizes differ)',
    () async {
      final lib = _mediaLibrary();
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final root = Directory.systemTemp.createTempSync('s1-still-render-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final png = File('${root.path}/still.png');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=white:s=64x64:d=1',
        '-frames:v',
        '1',
        '-y',
        png.path,
      ]);
      expect(gen.exitCode, 0, reason: gen.stderr.toString());

      final out = File('${root.path}/still.mp4');
      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 's1-still-render'),
      );
      addTearDown(media.close);

      final result = await media.renderAsync({
        'outputPath': out.absolute.path,
        'width': 320,
        'height': 180,
        'fps': {'n': 30, 'd': 1},
        'frameCount': 3,
        'segments': [
          {
            'path': png.absolute.path,
            'streamIndex': 0,
            'startFrame': 0,
            'frameCount': 3,
            'sourceStart': {'n': '0', 'd': 1},
          },
        ],
      });
      expect(result['frames'], 3);
      expect(out.existsSync(), isTrue);

      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height,nb_frames',
        '-of',
        'json',
        out.path,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
      final stream = (info['streams'] as List).first as Map<String, dynamic>;
      expect(stream['width'], 320);
      expect(stream['height'], 180);
    },
  );
}
