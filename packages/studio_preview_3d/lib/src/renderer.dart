import 'math3d.dart';
import 'camera.dart';
import 'scene.dart';

final class ProjectedLine {
  const ProjectedLine(this.a, this.b);
  final Vec2 a, b;
}

final class WireframeFrame {
  const WireframeFrame({
    required this.lines,
    required this.bounds,
    required this.width,
    required this.height,
  });

  final List<ProjectedLine> lines;
  final List<ProjectedLine> bounds;
  final double width;
  final double height;
}

/// Deterministic 3D→2D perspective projection for a CustomPaint
/// wireframe. Coordinates are bit-identical across runs on the same VM.
final class SoftwareWireframeRenderer {
  const SoftwareWireframeRenderer();

  WireframeFrame project({
    required Preview3DScene scene,
    required OrbitCamera camera,
    required double width,
    required double height,
  }) {
    final aspect = width <= 0 || height <= 0 ? 1.0 : width / height;
    final view = camera.viewMatrix();
    final projection = camera.projectionMatrix(aspect);
    final clip = projection * view;
    Vec2? project(Vec3 p) {
      final x =
          clip.m[0] * p.x + clip.m[4] * p.y + clip.m[8] * p.z + clip.m[12];
      final y =
          clip.m[1] * p.x + clip.m[5] * p.y + clip.m[9] * p.z + clip.m[13];
      final w =
          clip.m[3] * p.x + clip.m[7] * p.y + clip.m[11] * p.z + clip.m[15];
      if (!x.isFinite || !y.isFinite || !w.isFinite || w.abs() < 1e-9) {
        return null;
      }
      final ndcX = x / w;
      final ndcY = y / w;
      if (!ndcX.isFinite || !ndcY.isFinite) return null;
      return Vec2((ndcX + 1) * 0.5 * width, (1 - ndcY) * 0.5 * height);
    }

    final lines = <ProjectedLine>[];
    void addLine(Vec3 a, Vec3 b) {
      final pa = project(a);
      final pb = project(b);
      if (pa == null || pb == null) return;
      lines.add(ProjectedLine(pa, pb));
    }

    for (final triangle in scene.triangles) {
      addLine(triangle.a, triangle.b);
      addLine(triangle.b, triangle.c);
      addLine(triangle.c, triangle.a);
    }
    final box = scene.bounds;
    final corners = [
      box.min,
      Vec3(box.max.x, box.min.y, box.min.z),
      Vec3(box.max.x, box.max.y, box.min.z),
      Vec3(box.min.x, box.max.y, box.min.z),
      Vec3(box.min.x, box.min.y, box.max.z),
      Vec3(box.max.x, box.min.y, box.max.z),
      box.max,
      Vec3(box.min.x, box.max.y, box.max.z),
    ];
    const edges = [
      [0, 1], [1, 2], [2, 3], [3, 0],
      [4, 5], [5, 6], [6, 7], [7, 4],
      [0, 4], [1, 5], [2, 6], [3, 7],
    ];
    final bounds = <ProjectedLine>[];
    for (final edge in edges) {
      final pa = project(corners[edge[0]]);
      final pb = project(corners[edge[1]]);
      if (pa == null || pb == null) continue;
      bounds.add(ProjectedLine(pa, pb));
    }
    return WireframeFrame(
      lines: lines,
      bounds: bounds,
      width: width,
      height: height,
    );
  }
}
