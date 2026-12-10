import 'dart:io';

import 'package:test/test.dart';

/// Knife 4 follow-up: captureFrames + needsRemap no longer remuxes. encodeS1
/// hands requested frames from the uncompressed sequence. Without needsRemap,
/// single-track non-empty captureFrames still uses native renderAsync (≤ 4).
/// Multi-track + non-empty captureFrames (with or without remap) also uses
/// encodeS1 — native remux cannot stack tracks.
void main() {
  test('exportVideo routes captureFrames+needsRemap through encodeS1', () {
    File? sdk;
    for (final path in [
      'lib/studio_sdk.dart',
      'packages/studio_sdk/lib/studio_sdk.dart',
    ]) {
      final f = File(path);
      if (f.existsSync()) {
        sdk = f;
        break;
      }
    }
    expect(sdk, isNotNull, reason: 'studio_sdk.dart not found from cwd');
    final src = sdk!.readAsStringSync();
    // Condition may be split across lines; require each clause near the gate.
    final gateAt = src.indexOf('simpleS1UncompressedEncode');
    expect(gateAt, greaterThan(0));
    final gateWindow = src.substring(gateAt, gateAt + 280);
    expect(
      gateWindow.contains('captureFrames.isEmpty'),
      isTrue,
      reason: 'empty captureFrames → encodeS1',
    );
    expect(
      gateWindow.contains('postCompose.needsRemap'),
      isTrue,
      reason: 'needsRemap → encodeS1',
    );
    expect(
      gateWindow.contains('multiVideoTracks'),
      isTrue,
      reason: 'multi-track → encodeS1 (incl. non-empty captureFrames)',
    );
    // No longer refuse multi + non-empty captureFrames before encodeS1.
    expect(
      src.contains(
        'multiVideoTracks &&\n          captureFrames.isNotEmpty',
      ),
      isFalse,
      reason: 'multi+captureFrames refuse gate must be gone',
    );
    expect(
      src.contains('captureFrames: captureFrames'),
      isTrue,
      reason: 'encodeS1 must receive captureFrames',
    );
    var hasStage = src.contains('program-rgba-before-first-encode');
    if (!hasStage) {
      for (final path in [
        'packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart',
        '../studio_document/lib/src/s1_offline_program_frame_export_io.dart',
      ]) {
        final f = File(path);
        if (f.existsSync() &&
            f.readAsStringSync().contains('program-rgba-before-first-encode')) {
          hasStage = true;
          break;
        }
      }
    }
    expect(hasStage, isTrue, reason: 'encodeS1 must tag capture stage');
  });
}
