import 'dart:io';

import 'package:studio_document/audio_mix_recipe.dart';
import 'package:test/test.dart';

/// Task 7 S1 remaining gap: native audio_io / render recipe still capped
/// sampleCount at 120s while Dart prepareAudio allows 8h. They must match.
void main() {
  final root = Directory.current.path.contains('packages/studio_document')
      ? '${Directory.current.path}/../..'
      : Directory.current.path;

  test('native audio sampleCount ceiling matches prepareAudioMaxSampleCount',
      () {
    final files = [
      File('$root/native/studio_media/src/audio_io.inc'),
      File('$root/native/studio_media/src/studio_media.cpp'),
    ];
    for (final f in files) {
      expect(f.existsSync(), isTrue, reason: f.path);
      final text = f.readAsStringSync();
      expect(
        text.contains('48000 * 120') || text.contains('48000*120'),
        isFalse,
        reason: '${f.path} still has 120s sampleCount ceiling',
      );
      expect(
        text.contains('8') &&
            text.contains('3600') &&
            text.contains('48000'),
        isTrue,
        reason: '${f.path} should use 8h@48k ceiling like Dart',
      );
    }
    expect(prepareAudioMaxSampleCount, 8 * 3600 * 48000);
  });
}
