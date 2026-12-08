import 'package:studio_gltf_probe/studio_gltf_probe.dart';
import 'package:test/test.dart';

/// ADR 0603 — UntrustedGltfAdmission distinct refuse paths.
void main() {
  late UntrustedGltfAdmission admission;
  setUp(() => admission = UntrustedGltfAdmission());

  test('L0603 EXC.DAMAGED_INPUT non-map', () {
    final r = admission.admit(42);
    expect(r.admitted, isFalse);
    expect(r.refusalCode, 'DAMAGED_INPUT');
  });

  test('L0603 EXC.DAMAGED_INPUT bad json string', () {
    final r = admission.admit('not-json{');
    expect(r.admitted, isFalse);
    expect(r.refusalCode, 'DAMAGED_INPUT');
  });

  test('L0603 EXC.EXTERNAL_URL_FORBIDDEN http uri', () {
    final r = admission.admit({
      'asset': {'version': '2.0'},
      'buffers': [
        {'uri': 'https://evil.example/buf.bin', 'byteLength': 1},
      ],
    });
    expect(r.admitted, isFalse);
    expect(r.refusalCode, 'EXTERNAL_URL_FORBIDDEN');
  });

  test('L0603 EXC.EXTENSION_UNSUPPORTED unknown extension', () {
    final r = admission.admit({
      'asset': {'version': '2.0'},
      'extensionsUsed': ['KHR_made_up_extension'],
    });
    expect(r.admitted, isFalse);
    expect(r.refusalCode, 'EXTENSION_UNSUPPORTED');
  });

  test('L0603 glTF minimal asset document path', () {
    final r = admission.admit({
      'asset': {'version': '2.0'},
    });
    // May admit or refuse for structure; must not network.
    expect(r.networkRequestCount, 0);
    expect(r.autoFetchExternalUrl, isFalse);
  });

  test('L0603 EXC.EXTERNAL_URL_FORBIDDEN path traversal', () {
    final r = admission.admit({
      'asset': {'version': '2.0'},
      'images': [
        {'uri': '../secret.bin'},
      ],
    });
    expect(r.admitted, isFalse);
    expect(
      r.refusalCode,
      anyOf('EXTERNAL_URL_FORBIDDEN', 'DAMAGED_INPUT'),
    );
  });
}
