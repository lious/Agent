import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('T8: wasm_program_compositor explicitly refuses burnCaptions && captionEntries.isNotEmpty with CAPTION_BURN_WEB_EXPORT_UNSUPPORTED and has no dart:io', () {
    final webSrc = File('apps/studio_web/lib/wasm_program_compositor.dart').readAsStringSync();
    expect(webSrc.contains('CAPTION_BURN_WEB_EXPORT_UNSUPPORTED'), isTrue);
    expect(webSrc.contains('snapshot.burnCaptions && snapshot.captionEntries.isNotEmpty'), isTrue);
    expect(webSrc.contains("import 'dart:io'"), isFalse);

    final pureSrc = File('packages/studio_sdk/lib/caption_shaper_coverage_pure.dart').readAsStringSync();
    expect(pureSrc.contains("dart:io"), isFalse);
  });
}
