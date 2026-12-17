import 'dart:io';

import 'package:test/test.dart';

/// Product Web entry must inject wasm program compositor when host loads.
/// Does not claim product preview=export consistency or Web product pass.
void main() {
  final root = _packageRoot();

  test('studio_web main wires WasmStudioMedia program compositor + export gates', () {
    final src = File('$root/lib/main.dart').readAsStringSync();
    expect(src.contains('ensureStudioMediaWasmHostReady'), isTrue);
    expect(src.contains('tryCreateWasmProgramCompositor'), isTrue);
    expect(src.contains('registerWasmEncodeS1Override'), isTrue);
    expect(src.contains('WasmStudioMedia'), isTrue);
    expect(src.contains('createStudioWebRenderExecutor'), isTrue);
    // Product export needs a virtual root before S1 encode (no dart:io paths).
    expect(src.contains("renderOutputDirectory: 'web-export:/studio-renders'"), isTrue);
    expect(src.contains('__studioWebWasmCompositorBound'), isTrue);
  });

  test('wasm encode override compares composePixels to preEncoder; refuses multi-track', () {
    final src = File('$root/lib/wasm_program_compositor.dart').readAsStringSync();
    expect(src.contains('preEncoderMatchMonitorComposePixels'), isTrue);
    expect(src.contains('composePixels'), isTrue);
    expect(src.contains('S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED'), isTrue);
    expect(src.contains('WEB_WASM_EXPORT_TIMELINE_GAP'), isTrue);
    expect(src.contains('WEB_WASM_EXPORT_RETIME_NOT_MAPPED'), isTrue);
    // Must not pull dart:io into web lib.
    expect(src.contains("import 'dart:io'"), isFalse);
    // Must not call WebCodecs VideoEncoder for product encode.
    expect(src.contains('VideoEncoder'), isFalse);
    // Must not import studio_sdk barrel (pulls dart:io / dart:ffi into web).
    expect(src.contains("package:studio_sdk/studio_sdk.dart"), isFalse);
    expect(src.contains('s1_native_cpu_frame_source.dart'), isTrue);
    expect(src.contains('BrowserJsWebEncodePipeline'), isFalse);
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
