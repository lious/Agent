import 'dart:io';
import 'dart:typed_data';

/// Capture export's pre-AAC 48 kHz mix.f32 from a *new* temp audio dir export
/// creates (`studio-offline-audio-*/mix.f32`) while [action] runs. Prefer the
/// read whose byte length matches [expectedSamples]*8 (stereo f32). No product
/// side-effect.
///
/// Isolation: Dart [Directory.systemTemp] is redirected to a private directory
/// for the duration of [action], so peer test files that also export cannot
/// plant a same-sized `mix.f32` into the poller's view.
Future<Uint8List> captureExportProgramPcm(
  Future<void> Function() action, {
  int? expectedSamples,
}) async {
  final privateTemp = Directory.systemTemp.createTempSync('pec-pcm-capture-');
  try {
    return await IOOverrides.runZoned(() async {
      final before = <String>{};
      for (final entity in Directory.systemTemp.listSync(followLinks: false)) {
        if (entity is Directory &&
            entity.path
                .split(Platform.pathSeparator)
                .last
                .startsWith('studio-offline-audio-')) {
          before.add(entity.path);
        }
      }
      Uint8List? captured;
      Uint8List? sizedMatch;
      var stop = false;
      final poller = () async {
        while (!stop) {
          try {
            for (final entity in Directory.systemTemp.listSync(
              followLinks: false,
            )) {
              if (entity is! Directory) continue;
              final base = entity.path.split(Platform.pathSeparator).last;
              if (!base.startsWith('studio-offline-audio-')) continue;
              if (before.contains(entity.path)) continue;
              final mix = File('${entity.path}/mix.f32');
              if (!mix.existsSync()) continue;
              final bytes = mix.readAsBytesSync();
              if (bytes.isEmpty) continue;
              captured = bytes;
              if (expectedSamples != null &&
                  bytes.length == expectedSamples * 8) {
                sizedMatch = bytes;
              }
            }
          } catch (_) {
            // Dir may vanish between list and read as export finally-deletes.
          }
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
      }();
      try {
        await action();
      } finally {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        stop = true;
        await poller;
      }
      final out = sizedMatch ?? captured;
      if (out == null) {
        throw StateError(
          'export mix.f32 not observed in new studio-offline-audio-*',
        );
      }
      return out;
    }, getSystemTempDirectory: () => privateTemp);
  } finally {
    try {
      privateTemp.deleteSync(recursive: true);
    } catch (_) {}
  }
}
