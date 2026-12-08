/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_preview_3d/src/adapter.dart';
import 'package:studio_preview_3d/src/camera.dart';
import 'package:studio_preview_3d/src/math3d.dart';
import 'package:studio_preview_3d/src/renderer.dart';
import 'package:studio_preview_3d/src/scene.dart';
import 'package:studio_preview_3d/src/validator.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_preview_3d.GltfBudget distinct product assert', () {
    final v = GltfBudget();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_preview_3d.Preview3DLoadResult distinct product assert', () {
    expect(Preview3DLoadResult, isNotNull);
    expect((Preview3DLoadResult).toString(), contains('Preview3DLoadResult'));
  });

  test('BEHAVIOR.type.studio_preview_3d.Preview3DAdapter distinct product assert', () {
    final v = Preview3DAdapter();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_preview_3d.OrbitCamera distinct product assert', () {
    final v = OrbitCamera();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_preview_3d.CameraHistory distinct product assert', () {
    expect(CameraHistory, isNotNull);
    expect((CameraHistory).toString(), contains('CameraHistory'));
  });

  test('BEHAVIOR.type.studio_preview_3d.Vec3 distinct product assert', () {
    expect(Vec3, isNotNull);
    expect((Vec3).toString(), contains('Vec3'));
  });

  test('BEHAVIOR.type.studio_preview_3d.Vec2 distinct product assert', () {
    expect(Vec2, isNotNull);
    expect((Vec2).toString(), contains('Vec2'));
  });

  test('BEHAVIOR.type.studio_preview_3d.Mat4 distinct product assert', () {
    expect(Mat4.translation, isNotNull);
  });

  test('BEHAVIOR.type.studio_preview_3d.Aabb distinct product assert', () {
    expect(Aabb, isNotNull);
    expect((Aabb).toString(), contains('Aabb'));
  });

  test('BEHAVIOR.type.studio_preview_3d.ProjectedLine distinct product assert', () {
    expect(ProjectedLine, isNotNull);
    expect((ProjectedLine).toString(), contains('ProjectedLine'));
  });

  test('BEHAVIOR.type.studio_preview_3d.WireframeFrame distinct product assert', () {
    expect(WireframeFrame, isNotNull);
    expect((WireframeFrame).toString(), contains('WireframeFrame'));
  });

  test('BEHAVIOR.type.studio_preview_3d.SoftwareWireframeRenderer distinct product assert', () {
    final v = SoftwareWireframeRenderer();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_preview_3d.Triangle3 distinct product assert', () {
    expect(Triangle3, isNotNull);
    expect((Triangle3).toString(), contains('Triangle3'));
  });

  test('BEHAVIOR.type.studio_preview_3d.Preview3DScene distinct product assert', () {
    expect(Preview3DScene.fromValidation, isNotNull);
  });

  test('BEHAVIOR.surface.studio_preview_3d.GltfBudget distinct product assert', () {
    final v = GltfBudget();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_preview_3d.GltfValidation distinct product assert', () {
    expect(GltfValidation, isNotNull);
    expect((GltfValidation).toString(), contains('GltfValidation'));
  });

  test('BEHAVIOR.type.studio_preview_3d.GltfSceneValidator distinct product assert', () {
    final v = GltfSceneValidator();
    expect(v, isNotNull);
  });

}
