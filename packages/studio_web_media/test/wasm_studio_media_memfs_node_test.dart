import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

/// Official Linux check: same wasm module + MEMFS host (not NODERAWFS).
/// Does not claim a real browser session was exercised.
void main() {
  final root = _repoRoot();
  final hostJs = File('$root/native/studio_media/wasm/studio_media_wasm_host.js');
  final moduleJs = File('$root/native/studio_media/wasm/build/studio_media.js');
  final moduleWasm = File(
    '$root/native/studio_media/wasm/build/studio_media.wasm',
  );
  final input = File('$root/artifacts/local-video/input.mp4');

  test('MEMFS sm_preview matches prior same-source rgba golden hash', () {
    expect(hostJs.existsSync(), isTrue);
    expect(moduleJs.existsSync(), isTrue, reason: 'build wasm via wasm/build.sh');
    expect(moduleWasm.existsSync(), isTrue);
    expect(input.existsSync(), isTrue);

    final out = Directory.systemTemp.createTempSync('studio-media-wasm-');
    addTearDown(() => out.deleteSync(recursive: true));
    final rgba = File('${out.path}/preview.rgba');
    final proc = Process.runSync('node', [
      hostJs.path,
      '--memfs-preview',
      input.path,
      '/media/input.mp4',
      '0/1',
      rgba.path,
    ], environment: {
      ...Platform.environment,
      'STUDIO_MEDIA_WASM_JS': moduleJs.path,
    });
    expect(proc.exitCode, 0, reason: '${proc.stdout}\n${proc.stderr}');
    final meta = jsonDecode(proc.stdout.toString().trim()) as Map;
    expect(meta['width'], 320);
    expect(meta['height'], 180);
    expect(meta['virtualPath'], '/media/input.mp4');
    final bytes = rgba.readAsBytesSync();
    expect(bytes.length, 230400);
    // Same FFmpeg 7.1.1 wasm / host-static golden from prior round.
    expect(
      _sha256(bytes),
      'ca0340d181197b1ee5562e38f52720a90b1458776c8e6d2c2514fac4c3346943',
    );
  });

  test('MEMFS sm_export libx264 preEncoder sample matches sm_preview', () {
    expect(moduleJs.existsSync(), isTrue);
    final out = Directory.systemTemp.createTempSync('studio-media-wasm-ex-');
    addTearDown(() => out.deleteSync(recursive: true));
    final preview = File('${out.path}/preview.rgba');
    final mp4 = File('${out.path}/out.mp4');
    final previewProc = Process.runSync('node', [
      hostJs.path,
      '--memfs-preview',
      input.path,
      '/media/input.mp4',
      '0/1',
      preview.path,
    ], environment: {
      ...Platform.environment,
      'STUDIO_MEDIA_WASM_JS': moduleJs.path,
    });
    expect(previewProc.exitCode, 0, reason: '${previewProc.stderr}');
    final exportProc = Process.runSync('node', [
      hostJs.path,
      '--memfs-export',
      input.path,
      '/media/input.mp4',
      '/media/out.mp4',
      '2',
      mp4.path,
    ], environment: {
      ...Platform.environment,
      'STUDIO_MEDIA_WASM_JS': moduleJs.path,
    });
    expect(exportProc.exitCode, 0, reason: '${exportProc.stdout}\n${exportProc.stderr}');
    final capture = File('${mp4.path}.capture0.rgba');
    expect(capture.existsSync(), isTrue);
    expect(
      capture.readAsBytesSync(),
      preview.readAsBytesSync(),
      reason: 'wasm MEMFS preview RGBA must match export preEncoder sample',
    );
    expect(mp4.lengthSync(), greaterThan(100));
    // MP4 ftyp present
    final head = mp4.readAsBytesSync().sublist(0, 12);
    expect(String.fromCharCodes(head.sublist(4, 8)), 'ftyp');
  });
}

String _repoRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 8; i++) {
    if (File('${dir.path}/native/studio_media/wasm/studio_media_wasm_host.js')
        .existsSync()) {
      return dir.path;
    }
    dir = dir.parent;
  }
  return Directory.current.path;
}

String _sha256(Uint8List bytes) {
  final tmp = File(
    '${Directory.systemTemp.path}/studio-wasm-${bytes.length}-${bytes.hashCode}.bin',
  );
  tmp.writeAsBytesSync(bytes);
  final r = Process.runSync('sha256sum', [tmp.path]);
  tmp.deleteSync();
  expect(r.exitCode, 0);
  return r.stdout.toString().trim().split(RegExp(r'\s+')).first;
}
