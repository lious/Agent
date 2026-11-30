import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_graphics_3d/studio_graphics_3d.dart';
import 'package:studio_gltf_probe/studio_gltf_probe.dart';
import 'package:test/test.dart';

/// Increment 3.83 official I-061 DEV Preview3DPort slice. This is not
/// a glTF runtime, not NeRF/3DGS, and not V-026=gltf-preview
/// qualification. I-061 stays planned. The frozen V-026 suite is not
/// rewritten. Project user_version stays 9.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('a local core document can be admitted, preview-staged, and layer-referenced without inventing a runtime', () {
    final port = Preview3DPort();
    final report = port.admit(localCoreGltf);
    expect(report.admitted, isTrue);
    expect(report.networkRequestCount, 0);
    expect(port.feature.declared, isTrue);
    expect(port.feature.v026Qualified, isFalse);
    expect(port.feature.nerfEnabled, isFalse);
    expect(port.feature.gaussianSplattingEnabled, isFalse);
    final receipt = port.preview(
      layerId: 'layer-gltf-1',
      transform: const LayerTransform(tx: 8, scale: 2),
    );
    expect(receipt.previewStaged, isTrue);
    expect(receipt.runtimeInvented, isFalse);
    expect(receipt.previewConsistencyClaimed, isFalse);
    expect(receipt.v026GltfPreviewClaimed, isFalse);
    expect(receipt.networkRequestCount, 0);
    expect(receipt.documentWrites, 0);
    expect(receipt.paidApiCalled, isFalse);
    port.referenceLayer(
      layerId: 'layer-gltf-1',
      transform: const LayerTransform(tx: 8, scale: 2),
    );
    expect(port.referencedLayerId, 'layer-gltf-1');
    expect(port.referencedTransform.tx, 8);
    expect(port.documentWrites, 0);
    expect(port.runtimeInvented, isFalse);
    expect(port.v026GltfPreviewClaimed, isFalse);
  });

  test('preview, layer reference, and archive require admission first; manual editing is not blocked', () {
    final port = Preview3DPort();
    expect(() => port.preview(layerId: 'layer-x'), code(gltfNotAdmitted));
    expect(
      () => port.referenceLayer(layerId: 'layer-x'),
      code(gltfNotAdmitted),
    );
    expect(port.archive, code(gltfNotAdmitted));
    expect(port.documentWrites, 0);
    expect(port.paidApiCalled, isFalse);
  });

  test('external URIs and unsupported extensions are refused, not fetched or dropped', () {
    final port = Preview3DPort();
    final external = port.admit(
      '{"asset":{"version":"2.0"},"buffers":[{"byteLength":4,"uri":"https://evil.example/buf.bin"}]}',
    );
    expect(external.admitted, isFalse);
    expect(external.refusalCode, 'EXTERNAL_URL_FORBIDDEN');
    expect(external.networkRequestCount, 0);
    expect(() => port.preview(layerId: 'layer-x'), code(gltfNotAdmitted));
    final ext = port.admit(
      '{"asset":{"version":"2.0"},"extensionsRequired":["KHR_invented"]}',
    );
    expect(ext.admitted, isFalse);
    expect(ext.refusalCode, 'EXTENSION_UNSUPPORTED');
    expect(port.networkRequestCount, 0);
  });

  test('a frozen archive keeps data URIs and never pulls an external link', () {
    final port = Preview3DPort();
    port.admit(localCoreGltf);
    final archive = port.archive();
    expect(archive.networkRequestCount, 0);
    expect(archive.pulledExternal, isFalse);
    expect(archive.selfContained, isTrue);
    expect(archive.includedUris, everyElement(startsWith('data:')));
    expect(archive.documentWrites, 0);
    expect(port.archiveFetchingExternal, code(archiveExternalFetch));
    expect(port.networkRequestCount, 0);
  });

  test('claiming preview consistency without V-026=gltf-preview is refused; NeRF and 3DGS stay closed', () {
    final port = Preview3DPort();
    port.admit(localCoreGltf);
    expect(port.claimPreviewConsistency, code(v026GateUnmet));
    expect(port.openNerf, code('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(port.openGaussianSplatting, code('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(port.v026GltfPreviewClaimed, isFalse);
    expect(port.previewConsistencyClaimed, isFalse);
    expect(port.runtimeInvented, isFalse);
  });
}
