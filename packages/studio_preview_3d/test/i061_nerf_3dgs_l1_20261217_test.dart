// I-061 L1 (2026-12-17): pure-Dart metadata inspection tests.
import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_preview_3d/studio_preview_3d.dart';
import 'package:test/test.dart';

const _splat3dgs = '''ply
format binary_little_endian 1.0
comment generated for inspection test
element vertex 1234
property float x
property float y
property float z
property float nx
property float ny
property float nz
property float f_dc_0
property float f_dc_1
property float f_dc_2
property float f_rest_0
property float f_rest_1
property float f_rest_2
property float opacity
property float scale_0
property float scale_1
property float scale_2
property float rot_0
property float rot_1
property float rot_2
property float rot_3
end_header
''';

const _asciiSplat = '''ply
format ascii 1.0
element vertex 3
property float x
property float y
property float z
property float f_dc_0
property float f_dc_1
property float f_dc_2
property float opacity
property float scale_0
property float scale_1
property float scale_2
property float rot_0
property float rot_1
property float rot_2
property float rot_3
end_header
-1 0 2 0 0 0 0 0 0 0 1 0 0 0
3 1 -2 0 0 0 0 0 0 0 1 0 0 0
0 5 0 0 0 0 0 0 0 0 1 0 0 0
''';

const _plainMesh = '''ply
format ascii 1.0
element vertex 4
property float x
property float y
property float z
property uchar red
property uchar green
property uchar blue
element face 2
property list uchar int vertex_indices
end_header
0 0 0 255 0 0
1 0 0 0 255 0
1 1 0 0 0 255
0 1 1 255 255 0
3 0 1 2
3 0 2 3
''';

void main() {
  const inspector = Nerf3dgsAssetInspector();

  test('valid 3DGS binary PLY header: vertex count + splat properties', () {
    final r = inspector.inspectText(_splat3dgs);
    expect(r.inspected, isTrue);
    expect(r.kind, Nerf3dgsAssetKind.gaussianSplatPly);
    expect(r.vertexCount, 1234);
    expect(r.plyFormat, Nerf3dgsPlyFormat.binaryLittleEndian);
    expect(
      r.detectedSplatProperties,
      containsAll(<String>['f_dc_0', 'opacity', 'scale_0', 'rot_0', 'rot_3']),
    );
    expect(r.missingSplatProperties, isEmpty);
    expect(r.sphericalHarmonicsRestCount, 3);
    expect(r.boundingBox, isNull);
    expect(r.warnings.join(), contains('二进制'));
    expect(r.inspectionRefusalCode, isNull);
    expect(r.runtimeAvailable, isFalse);
    expect(r.nerfOr3dgsOpened, isFalse);
  });

  test('bytes input with binary payload after end_header still inspects', () {
    final bytes = Uint8List.fromList(<int>[
      ...utf8.encode(_splat3dgs),
      0xff,
      0xfe,
      0x00,
      0x80,
      0x01,
    ]);
    final r = inspector.inspectBytes(bytes);
    expect(r.kind, Nerf3dgsAssetKind.gaussianSplatPly);
    expect(r.vertexCount, 1234);
    expect(r.sourceLabel, 'bytes');
  });

  test('CRLF header and BOM are tolerated', () {
    final r = inspector.inspectText(
      '\uFEFF${_splat3dgs.replaceAll('\n', '\r\n')}',
    );
    expect(r.kind, Nerf3dgsAssetKind.gaussianSplatPly);
    expect(r.vertexCount, 1234);
  });

  test('ascii 3DGS PLY yields bounding box from vertex positions', () {
    final r = inspector.inspectText(_asciiSplat);
    expect(r.kind, Nerf3dgsAssetKind.gaussianSplatPly);
    expect(r.vertexCount, 3);
    final b = r.boundingBox!;
    expect([b.minX, b.minY, b.minZ], [-1, 0, -2]);
    expect([b.maxX, b.maxY, b.maxZ], [3, 5, 2]);
    expect(r.boundingBoxVertexSampleCount, 3);
  });

  test('render / playback / export are always refused honestly', () {
    final r = inspector.inspectText(_splat3dgs);
    for (final action in ['预览神经画面', '播放', '导出烧录神经画面']) {
      final refusal = r.requestRuntime(action);
      expect(refusal.refusalCode, 'NERF_3DGS_RUNTIME_NOT_AVAILABLE');
      expect(refusal.performed, isFalse);
      expect(refusal.projectChanged, isFalse);
      expect(refusal.message, contains('NERF_3DGS_RUNTIME_NOT_AVAILABLE'));
      expect(refusal.message, contains('不是 NeRF/3DGS'));
    }
    expect(nerf3dgsRuntimeNotAvailable, 'NERF_3DGS_RUNTIME_NOT_AVAILABLE');
  });

  test('plain mesh PLY is classified as plainMeshPly, not 3DGS', () {
    final r = inspector.inspectText(_plainMesh);
    expect(r.inspected, isTrue);
    expect(r.kind, Nerf3dgsAssetKind.plainMeshPly);
    expect(r.vertexCount, 4);
    expect(r.detectedSplatProperties, isEmpty);
    // face properties must not leak into vertex properties.
    expect(r.vertexProperties, ['x', 'y', 'z', 'red', 'green', 'blue']);
    final b = r.boundingBox!;
    expect([b.minX, b.minY, b.minZ], [0, 0, 0]);
    expect([b.maxX, b.maxY, b.maxZ], [1, 1, 1]);
    expect(r.runtimeAvailable, isFalse);
  });

  test('partial splat attributes stay plainMeshPly with a warning', () {
    final r = inspector.inspectText('''ply
format ascii 1.0
element vertex 1
property float x
property float y
property float z
property float opacity
end_header
0 0 0 1
''');
    expect(r.kind, Nerf3dgsAssetKind.plainMeshPly);
    expect(r.detectedSplatProperties, ['opacity']);
    expect(r.warnings.join(), contains('不视为 3DGS'));
  });

  test('truncated header is refused NERF_3DGS_PLY_HEADER_TRUNCATED', () {
    final r = inspector.inspectText(
      'ply\nformat ascii 1.0\nelement vertex 10\nproperty float x\n',
    );
    expect(r.inspected, isFalse);
    expect(r.kind, Nerf3dgsAssetKind.unknown);
    expect(r.inspectionRefusalCode, nerf3dgsPlyHeaderTruncated);
    expect(r.requestRuntime('预览').refusalCode, nerf3dgsRuntimeNotAvailable);
  });

  test('malformed headers are refused NERF_3DGS_PLY_HEADER_MALFORMED', () {
    for (final bad in [
      'ply\nformat ascii 1.0\nelement vertex abc\nend_header\n',
      'ply\nformat ascii 1.0\nelement vertex -3\nend_header\n',
      'ply\nformat weird 1.0\nelement vertex 3\nend_header\n',
      'ply\nelement vertex 3\nend_header\n',
      'ply\nformat ascii 1.0\nend_header\n',
      'ply\nformat ascii 1.0\nproperty float x\nelement vertex 3\nend_header\n',
      'ply\nformat ascii 1.0\nbogus line\nelement vertex 3\nend_header\n',
      'ply\nformat ascii 1.0\nelement vertex 3\nelement vertex 4\nend_header\n',
    ]) {
      final r = inspector.inspectText(bad);
      expect(r.inspected, isFalse, reason: bad);
      expect(r.kind, Nerf3dgsAssetKind.unknown, reason: bad);
      expect(r.inspectionRefusalCode, nerf3dgsPlyHeaderMalformed, reason: bad);
    }
  });

  test('oversized vertexCount is refused NERF_3DGS_VERTEX_COUNT_EXCEEDED', () {
    final r = inspector.inspectText(
      'ply\nformat binary_little_endian 1.0\nelement vertex 999999999999\nproperty float x\nend_header\n',
    );
    expect(r.inspected, isFalse);
    expect(r.inspectionRefusalCode, nerf3dgsVertexCountExceeded);
    expect(r.vertexCount, 999999999999);
    final custom = const Nerf3dgsAssetInspector(maxVertexCount: 10)
        .inspectText(_splat3dgs);
    expect(custom.inspectionRefusalCode, nerf3dgsVertexCountExceeded);
  });

  test('empty and unrecognised inputs', () {
    expect(
      inspector.inspectText('   \n').inspectionRefusalCode,
      nerf3dgsEmptyInput,
    );
    final r = inspector.inspectText('solid cube\nfacet normal 0 0 1\n');
    expect(r.kind, Nerf3dgsAssetKind.unknown);
    expect(r.inspectionRefusalCode, nerf3dgsUnrecognizedAsset);
    expect(
      inspector.inspectText('plywood').inspectionRefusalCode,
      nerf3dgsPlyHeaderMalformed,
    );
  });

  test('NeRF transforms manifest is classified unsupportedNeRF', () {
    final r = inspector.inspectText(
      jsonEncode({
        'camera_angle_x': 0.6911,
        'frames': [
          {'file_path': './train/r_0'},
          {'file_path': './train/r_1'},
        ],
      }),
    );
    expect(r.inspected, isTrue);
    expect(r.kind, Nerf3dgsAssetKind.unsupportedNeRF);
    expect(r.cameraRig!.frameCount, 2);
    expect(r.cameraRig!.cameraAngleX, closeTo(0.6911, 1e-9));
    expect(r.runtimeAvailable, isFalse);
    expect(r.nerfOr3dgsOpened, isFalse);
    expect(r.requestRuntime('预览神经画面').refusalCode, nerf3dgsRuntimeNotAvailable);
  });

  test('malformed / unrelated JSON manifests', () {
    expect(
      inspector
          .inspectText('{"camera_angle_x": 0.5, "frames": [')
          .inspectionRefusalCode,
      nerf3dgsManifestMalformed,
    );
    expect(
      inspector.inspectText('{"hello": 1}').inspectionRefusalCode,
      nerf3dgsUnrecognizedAsset,
    );
  });

  test('sidecar camera rig JSON attaches to a PLY report', () {
    final ok = inspector.inspectText(
      _splat3dgs,
      cameraRigJson: '{"frames": [{}, {}, {}]}',
    );
    expect(ok.cameraRig!.frameCount, 3);
    final bad = inspector.inspectText(_splat3dgs, cameraRigJson: '{oops');
    expect(bad.cameraRig, isNull);
    expect(bad.warnings.join(), contains('旁路相机环'));
    expect(bad.kind, Nerf3dgsAssetKind.gaussianSplatPly);
  });

  test('ascii body shorter than declared count warns', () {
    final r = inspector.inspectText('''ply
format ascii 1.0
element vertex 3
property float x
property float y
property float z
end_header
0 0 0
1 1 1
''');
    expect(r.boundingBoxVertexSampleCount, 2);
    expect(r.warnings.join(), contains('少于头部声明'));
  });
}
