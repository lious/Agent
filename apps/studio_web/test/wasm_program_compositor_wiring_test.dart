import 'dart:io';

import 'package:test/test.dart';

/// Product Web entry must inject wasm program compositor when host loads.
/// Does not claim a real browser session was exercised.
void main() {
  test('studio_web main wires WasmStudioMedia program compositor', () {
    final src = File('lib/main.dart').readAsStringSync();
    expect(src.contains('ensureStudioMediaWasmHostReady'), isTrue);
    expect(src.contains('tryCreateWasmProgramCompositor'), isTrue);
    expect(src.contains('registerWasmEncodeS1Override'), isTrue);
    expect(src.contains('WasmStudioMedia'), isTrue);
    // Must not treat WebCodecs encode bridge as the program compositor.
    expect(src.contains('createStudioWebRenderExecutor'), isTrue);
    expect(
      src.indexOf('tryCreateWasmProgramCompositor') >
          src.indexOf('createStudioWebRenderExecutor'),
      isTrue,
      reason: 'wasm compositor wiring is distinct from WebCodecs render executor',
    );
  });

  test('web static dir ships studio_media wasm + browser harness', () {
    expect(File('web/studio_media_wasm/studio_media.wasm').existsSync(), isTrue);
    expect(File('web/studio_media_wasm/studio_media.js').existsSync(), isTrue);
    expect(
      File('web/studio_media_wasm/studio_media_wasm_host_browser.js').existsSync(),
      isTrue,
    );
    expect(
      File('web/studio_media_wasm/browser_harness.html').existsSync(),
      isTrue,
    );
    final index = File('web/index.html').readAsStringSync();
    expect(index.contains('studio_media_wasm/studio_media.js'), isTrue);
    expect(index.contains('bootstrapStudioMediaWasmHost'), isTrue);
  });
}
