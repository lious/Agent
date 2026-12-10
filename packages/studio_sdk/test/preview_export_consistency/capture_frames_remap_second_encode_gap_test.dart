import 'dart:io';

import 'package:test/test.dart';

/// Knife 4 follow-up: captureFrames + needsRemap no longer remuxes. encodeS1
/// hands requested frames from the uncompressed sequence. Without needsRemap,
/// non-empty captureFrames still uses native renderAsync (≤ 4).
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
    expect(
      src.contains('captureFrames.isEmpty || postCompose.needsRemap'),
      isTrue,
      reason: 'needsRemap + captureFrames must prefer encodeS1',
    );
    expect(
      src.contains('captureFrames: captureFrames'),
      isTrue,
      reason: 'encodeS1 must receive captureFrames',
    );
    expect(
      src.contains('program-rgba-before-first-encode') ||
          File('packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart')
              .readAsStringSync()
              .contains('program-rgba-before-first-encode'),
      isTrue,
    );
  });
}
