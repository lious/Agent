import 'dart:io';

import 'package:test/test.dart';

/// Design §2 / Task 13: every exportVideo path uses encodeS1; captureFrames are
/// compositor program-rgba (no second video encode for needsRemap).
void main() {
  test('exportVideo always routes through encodeS1 (incl. captureFrames)', () {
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
      src.contains('const simpleS1UncompressedEncode = true;'),
      isTrue,
      reason: 'all exports must encodeS1 compositor frames',
    );
    expect(
      src.contains('const exportUsesNativeRender = false;'),
      isTrue,
      reason: 'native capture path must stay off',
    );
    expect(
      src.contains('captureFrames: captureFrames'),
      isTrue,
      reason: 'encodeS1 must receive captureFrames',
    );
    var hasStage = src.contains('program-yuv420-before-first-encode');
    if (!hasStage) {
      for (final path in [
        'packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart',
        '../studio_document/lib/src/s1_offline_program_frame_export_io.dart',
      ]) {
        final f = File(path);
        if (f.existsSync() &&
            f.readAsStringSync().contains('program-yuv420-before-first-encode')) {
          hasStage = true;
          break;
        }
      }
    }
    expect(hasStage, isTrue, reason: 'encodeS1 must tag capture stage');
  });
}
