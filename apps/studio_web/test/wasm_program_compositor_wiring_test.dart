import 'dart:io';

import 'package:test/test.dart';

/// Product Web entry must inject wasm program compositor when host loads.
/// Does not claim product preview=export consistency.
void main() {
  final root = _packageRoot();

  test('studio_web main wires WasmStudioMedia program compositor', () {
    final src = File('$root/lib/main.dart').readAsStringSync();
    expect(src.contains('ensureStudioMediaWasmHostReady'), isTrue);
    expect(src.contains('tryCreateWasmProgramCompositor'), isTrue);
    expect(src.contains('registerWasmEncodeS1Override'), isTrue);
    expect(src.contains('WasmStudioMedia'), isTrue);
    expect(src.contains('createStudioWebRenderExecutor'), isTrue);
  });

  test('web static dir has browser host + harness; wasm module synced', () {
    expect(
      File('$root/web/studio_media_wasm/studio_media_wasm_host_browser.js')
          .existsSync(),
      isTrue,
    );
    expect(
      File('$root/web/studio_media_wasm/browser_harness.html').existsSync(),
      isTrue,
    );
    expect(File('$root/tool/sync_studio_media_wasm.sh').existsSync(), isTrue);
    final index = File('$root/web/index.html').readAsStringSync();
    expect(index.contains('studio_media_wasm/studio_media.js'), isTrue);
    expect(index.contains('bootstrapStudioMediaWasmHost'), isTrue);
    expect(
      File('$root/web/studio_media_wasm/studio_media.wasm').existsSync(),
      isTrue,
      reason: 'run apps/studio_web/tool/sync_studio_media_wasm.sh after wasm/build.sh',
    );
  });
}

String _packageRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 6; i++) {
    if (File('${dir.path}/lib/main.dart').existsSync() &&
        File('${dir.path}/web/index.html').existsSync()) {
      return dir.path;
    }
    final child = Directory('${dir.path}/apps/studio_web');
    if (child.existsSync() &&
        File('${child.path}/lib/main.dart').existsSync()) {
      return child.path;
    }
    dir = dir.parent;
  }
  return Directory.current.path;
}
