import 'dart:io';

import 'package:test/test.dart';

/// Product SDK must inject native YUV420 convert into every S1ProgramCompositor
/// used for program frames / encodeS1. Web wasm path is out of scope (low priority).
void main() {
  test('studio_sdk exportVideo compositor injects rgbaToYuv420 from NativeMedia', () {
    final sdkLib = [
      File('lib/studio_sdk.dart'),
      File('packages/studio_sdk/lib/studio_sdk.dart'),
    ].firstWhere((f) => f.existsSync());
    final src = sdkLib.readAsStringSync();
    // Both construction sites (~1012 preview sample and ~2843 encodeS1).
    final matches = RegExp(r'S1ProgramCompositor\s*\(').allMatches(src).length;
    expect(matches, greaterThanOrEqualTo(2),
        reason: 'expected at least two S1ProgramCompositor constructions');
    expect(
      src.contains('rgbaToYuv420:'),
      isTrue,
      reason:
          'Without rgbaToYuv420, encodeS1 throws '
          'S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE',
    );
    expect(
      src.contains('convertProgramRgbaToYuv420'),
      isTrue,
      reason: 'Must wire native convertProgramRgbaToYuv420',
    );
    // Each compositor construction near encode / sample should pass the convert.
    // Count rgbaToYuv420: occurrences — at least one per construction site.
    final injectCount = RegExp(r'rgbaToYuv420\s*:').allMatches(src).length;
    expect(
      injectCount,
      greaterThanOrEqualTo(2),
      reason: 'both S1ProgramCompositor sites must inject rgbaToYuv420',
    );
  });

  test('wasm_program_compositor does not invent YUV420 convert (Web low priority)', () {
    final candidates = [
      File('apps/studio_web/lib/wasm_program_compositor.dart'),
      File('../../apps/studio_web/lib/wasm_program_compositor.dart'),
      File('../../../apps/studio_web/lib/wasm_program_compositor.dart'),
    ];
    final wasm = candidates.firstWhere(
      (f) => f.existsSync(),
      orElse: () => candidates.first,
    );
    expect(wasm.existsSync(), isTrue);
    final src = wasm.readAsStringSync();
    // Record only: Web remains without convert; product Web export would refuse.
    expect(
      src.contains('rgbaToYuv420:'),
      isFalse,
      reason:
          'Web low priority — do not invent wasm convert; '
          'export would refuse S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE',
    );
  });
}
