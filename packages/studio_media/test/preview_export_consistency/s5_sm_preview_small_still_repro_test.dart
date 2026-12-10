import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

/// Repro + guard: sm_preview must not heap-corrupt on small stills.
/// Confirmed crashing sizes before fix included 24/26/28/40/42/44/56/60/72.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

Future<File> _still(Directory root, int w, int h) async {
  final png = File('${root.path}/still${w}x${h}.png');
  final gen = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-f',
    'lavfi',
    '-i',
    'color=c=white:s=${w}x${h}:d=1',
    '-frames:v',
    '1',
    '-y',
    png.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return png;
}

void main() {
  final lib = _mediaLibrary();

  // Previously crashing sizes first, then a few known-good.
  for (final size in [40, 24, 26, 28, 42, 44, 56, 60, 72, 32, 80]) {
    test(
      'sm_preview returns intrinsic ${size}x$size still without heap corruption',
      () async {
        if (lib == null) fail('native libstudio_media.so required');
        final root = Directory.systemTemp.createTempSync('s5-still-$size-');
        addTearDown(() {
          try {
            root.deleteSync(recursive: true);
          } catch (_) {}
        });
        final png = await _still(root, size, size);
        final media = NativeMedia.open(
          lib,
          Namespace('studio', 'local', 's5-still-$size'),
        );
        addTearDown(media.close);
        final raw = await media.previewAsync(png, Q.of(0));
        expect(raw['width'], size);
        expect(raw['height'], size);
        final rgba = (raw['rgba'] as List).cast<int>();
        expect(rgba.length, size * size * 4);
        expect(rgba[3], 255);
        expect(rgba[0], greaterThan(200));
      },
    );
  }
}
