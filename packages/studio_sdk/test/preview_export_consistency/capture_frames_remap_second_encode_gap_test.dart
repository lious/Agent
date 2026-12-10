import 'dart:io';

import 'package:test/test.dart';

/// Knife 4: captureFrames non-empty + needsRemap still remuxes (second video
/// encode). Native captureFrames ≤ 4 cannot hand a full uncompressed sequence.
/// Documented gap — do not invent frames.
void main() {
  test('exportVideo documents captureFrames remux gap in source', () {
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
    expect(src.contains('captureFrames.isEmpty'), isTrue);
    expect(
      src.contains('second video encode') ||
          src.contains('videoReencodedAfterCompose = true'),
      isTrue,
    );
    expect(
      src.contains('captureFrames ≤ 4') ||
          src.contains('captureFrames <= 4') ||
          src.contains('≤ 4'),
      isTrue,
    );
  });
}
