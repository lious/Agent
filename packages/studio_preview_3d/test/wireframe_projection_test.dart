import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_preview_3d/studio_preview_3d.dart';
import 'package:test/test.dart';

void main() {
  test('the unit cube projects to a finite, bit-identical wireframe', () {
    final adapter = Preview3DAdapter();
    final loaded = adapter.loadUnitCube();
    expect(loaded.admitted, isTrue);
    expect(loaded.triangleCount, 12);
    final frame = adapter.frame!;
    expect(frame.lines, isNotEmpty);
    expect(frame.lines.length, 36);
    expect(frame.bounds.length, 12);
    for (final line in [...frame.lines, ...frame.bounds]) {
      expect(line.a.isFinite, isTrue);
      expect(line.b.isFinite, isTrue);
    }
    final again = const SoftwareWireframeRenderer().project(
      scene: adapter.scene!,
      camera: adapter.camera,
      width: 320,
      height: 240,
    );
    expect(again.lines.length, frame.lines.length);
    for (var i = 0; i < frame.lines.length; i++) {
      expect(again.lines[i].a.x, frame.lines[i].a.x);
      expect(again.lines[i].a.y, frame.lines[i].a.y);
      expect(again.lines[i].b.x, frame.lines[i].b.x);
      expect(again.lines[i].b.y, frame.lines[i].b.y);
    }
  });

  test('orbit and presets are undoable and honesty flags stay false', () {
    final adapter = Preview3DAdapter();
    adapter.loadUnitCube();
    final before = adapter.frame!.lines.first.a.x;
    adapter.orbit(yawDelta: 25);
    final after = adapter.frame!.lines.first.a.x;
    expect(after, isNot(before));
    expect(adapter.canUndo, isTrue);
    adapter.undoCamera();
    expect(adapter.frame!.lines.first.a.x, before);
    adapter.redoCamera();
    expect(adapter.frame!.lines.first.a.x, after);
    adapter.applyPreset(OrbitCamera.front);
    adapter.resetCamera();
    expect(adapter.i061Claimed, isFalse);
    expect(adapter.v026Claimed, isFalse);
    expect(adapter.gpuPbrRendererQualified, isFalse);
    expect(adapter.externalFetchPerformed, isFalse);
    expect(adapter.networkRequestCount, 0);
    expect(adapter.claimI061, throwsA(isA<StudioException>()));
    expect(adapter.claimPreviewConsistency, throwsA(isA<StudioException>()));
    expect(adapter.openNerf, throwsA(isA<StudioException>()));
  });

  test('a refused document does not invent a preview frame', () {
    final adapter = Preview3DAdapter();
    final result = adapter.load(externalHttpsGltf);
    expect(result.admitted, isFalse);
    expect(result.refusalCode, gltfExternalUriForbidden);
    expect(adapter.scene, isNull);
    expect(adapter.frame, isNull);
  });
}
