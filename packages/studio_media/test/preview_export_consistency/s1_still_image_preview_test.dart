import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

/// Task 7 S1: still image Asset files must open through the same sm_preview
/// node (format whitelist + YUV420P BT.709 normalize). Does not claim
/// product preview/export consistency.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

void main() {
  test('sm_preview decodes a PNG still into RGBA program pixels', () async {
    final lib = _mediaLibrary();
    if (lib == null) {
      fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('s1-still-preview-');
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

    final media = NativeMedia.open(
      lib!,
      Namespace('studio', 'local', 's1-still-preview'),
    );
    addTearDown(media.close);
    final preview = await media.previewAsync(png, Q.of(0));
    expect(preview['width'], 64);
    expect(preview['height'], 64);
    final rgba = preview['rgba'] as List;
    expect(rgba.length, 64 * 64 * 4);
    // White still after BT.709 limited round-trip stays near full scale.
    expect(rgba[0] as int, greaterThan(200));
    expect(rgba[1] as int, greaterThan(200));
    expect(rgba[2] as int, greaterThan(200));
    expect(rgba[3], 255);
  });
}
