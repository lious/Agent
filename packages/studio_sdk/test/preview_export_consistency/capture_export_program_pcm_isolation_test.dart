import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

import '../support/capture_export_program_pcm.dart';

void main() {
  test('captureExportProgramPcm ignores peer studio-offline-audio mixes', () async {
    const samples = 48000;
    final intended = Uint8List(samples * 8);
    for (var i = 0; i < intended.length; i++) {
      intended[i] = 0x11;
    }
    final decoy = Uint8List(samples * 8);
    for (var i = 0; i < decoy.length; i++) {
      decoy[i] = 0x22;
    }

    final decoyDirs = <Directory>[];
    var stopDecoy = false;
    final decoyPump = () async {
      // Peer exports (other test files) create same-prefix dirs in the real
      // system temp during our capture window.
      while (!stopDecoy) {
        try {
          final d = Directory.systemTemp.createTempSync(
            'studio-offline-audio-',
          );
          decoyDirs.add(d);
          File('${d.path}/mix.f32').writeAsBytesSync(decoy);
        } catch (_) {}
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }();

    try {
      final captured = await captureExportProgramPcm(() async {
        final mine = Directory.systemTemp.createTempSync(
          'studio-offline-audio-',
        );
        final mix = File('${mine.path}/mix.f32')..writeAsBytesSync(intended);
        // Keep the mix visible long enough for the poller, like a slow export.
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(mix.existsSync(), isTrue);
        mine.deleteSync(recursive: true);
      }, expectedSamples: samples);

      expect(
        captured,
        equals(intended),
        reason: 'must capture this action\'s mix.f32, not a peer test\'s same-sized decoy',
      );
      expect(
        captured,
        isNot(equals(decoy)),
        reason: 'peer decoy must not win the sizedMatch race',
      );
    } finally {
      stopDecoy = true;
      await decoyPump;
      for (final d in decoyDirs) {
        try {
          d.deleteSync(recursive: true);
        } catch (_) {}
      }
    }
  });
}
