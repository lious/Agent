import 'package:studio_preview_3d/studio_preview_3d.dart';
import 'package:test/test.dart';

void main() {
  final validator = GltfSceneValidator();

  test('the unit-cube fixture is admitted with zero network requests', () {
    final report = validator.validate(unitCubeGltf);
    expect(report.admitted, isTrue);
    expect(report.networkRequestCount, 0);
    expect(report.externalFetchPerformed, isFalse);
    expect(report.nodeCount, 1);
    expect(report.vertexCount, 8);
    expect(report.triangleCount, 12);
    expect(report.warnings, isEmpty);
    expect(report.refusalCode, isNull);
  });

  test('unsupported required extensions are refused, not dropped', () {
    final report = validator.validate(unsupportedRequiredExtensionGltf);
    expect(report.admitted, isFalse);
    expect(report.refusalCode, gltfRequiredExtensionUnsupported);
    expect(report.networkRequestCount, 0);
  });

  test('unsupported optional extensions are admitted with an explicit warning', () {
    final report = validator.validate(optionalUnsupportedExtensionGltf);
    expect(report.admitted, isTrue);
    expect(
      report.warnings,
      contains('UNSUPPORTED_OPTIONAL_EXTENSION:KHR_materials_unlit'),
    );
    expect(report.networkRequestCount, 0);
  });

  test('http, file, and path-traversal URIs are refused without fetching', () {
    for (final fixture in [externalHttpsGltf, externalFileGltf, pathTraversalGltf]) {
      final report = validator.validate(fixture);
      expect(report.admitted, isFalse, reason: fixture);
      expect(report.refusalCode, gltfExternalUriForbidden);
      expect(report.networkRequestCount, 0);
      expect(report.externalFetchPerformed, isFalse);
    }
  });

  test('a local bundle URI is admitted only when the asset is registered', () {
    const json =
        '{"asset":{"version":"2.0"},"buffers":[{"byteLength":4,"uri":"bundle:unit-cube"}]}';
    final refused = validator.validate(json);
    expect(refused.admitted, isFalse);
    expect(refused.refusalCode, gltfExternalUriForbidden);
    final allowed = GltfSceneValidator(
      bundleAssets: const {'unit-cube'},
    ).validate(json);
    expect(allowed.admitted, isTrue);
    expect(allowed.networkRequestCount, 0);
  });

  test('pathological vertex counts exceed the preview budget', () {
    final report = validator.validate(budgetExceededGltf);
    expect(report.admitted, isFalse);
    expect(report.refusalCode, gltfBudgetExceeded);
  });
}
