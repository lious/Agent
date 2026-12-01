import 'dart:math' as math;

import 'math3d.dart';

final class OrbitCamera {
  const OrbitCamera({
    this.yawDegrees = 45,
    this.pitchDegrees = 30,
    this.distance = 3,
    this.target = Vec3.zero,
    this.fovDegrees = 45,
  });

  final double yawDegrees;
  final double pitchDegrees;
  final double distance;
  final Vec3 target;
  final double fovDegrees;

  static const isometric = OrbitCamera();
  static const front = OrbitCamera(
    yawDegrees: 0,
    pitchDegrees: 0,
    distance: 3,
  );
  static const top = OrbitCamera(
    yawDegrees: 0,
    pitchDegrees: 89,
    distance: 3,
  );

  OrbitCamera copyWith({
    double? yawDegrees,
    double? pitchDegrees,
    double? distance,
    Vec3? target,
    double? fovDegrees,
  }) => OrbitCamera(
    yawDegrees: yawDegrees ?? this.yawDegrees,
    pitchDegrees: (pitchDegrees ?? this.pitchDegrees).clamp(-89.0, 89.0),
    distance: math.max(0.2, distance ?? this.distance),
    target: target ?? this.target,
    fovDegrees: fovDegrees ?? this.fovDegrees,
  );

  /// Frame the bounding box so it fills most of the viewport.
  OrbitCamera framed(Aabb bounds) {
    final radius = math.max(0.5, bounds.radius);
    final fov = fovDegrees * math.pi / 180;
    final framedDistance = radius / math.sin(fov / 2) * 1.15;
    return copyWith(target: bounds.center, distance: framedDistance);
  }

  Vec3 get eye {
    final yaw = yawDegrees * math.pi / 180;
    final pitch = pitchDegrees * math.pi / 180;
    final cp = math.cos(pitch);
    return Vec3(
      target.x + distance * cp * math.sin(yaw),
      target.y + distance * math.sin(pitch),
      target.z + distance * cp * math.cos(yaw),
    );
  }

  Mat4 viewMatrix() {
    final from = eye;
    final forward = (target - from).normalized();
    var up = const Vec3(0, 1, 0);
    if (forward.cross(up).length < 1e-8) {
      up = const Vec3(0, 0, 1);
    }
    final right = forward.cross(up).normalized();
    up = right.cross(forward).normalized();
    return Mat4([
      right.x, up.x, -forward.x, 0,
      right.y, up.y, -forward.y, 0,
      right.z, up.z, -forward.z, 0,
      -right.dot(from), -up.dot(from), forward.dot(from), 1,
    ]);
  }

  Mat4 projectionMatrix(double aspect) {
    final fov = fovDegrees * math.pi / 180;
    final f = 1 / math.tan(fov / 2);
    const near = 0.05;
    const far = 100.0;
    final a = (far + near) / (near - far);
    final b = (2 * far * near) / (near - far);
    return Mat4([
      f / aspect, 0, 0, 0,
      0, f, 0, 0,
      0, 0, a, -1,
      0, 0, b, 0,
    ]);
  }
}

final class CameraHistory {
  CameraHistory([OrbitCamera initial = OrbitCamera.isometric])
    : _states = [initial],
      _index = 0;

  final List<OrbitCamera> _states;
  int _index;

  OrbitCamera get current => _states[_index];
  bool get canUndo => _index > 0;
  bool get canRedo => _index < _states.length - 1;

  void commit(OrbitCamera next) {
    if (identical(next, current) || _same(next, current)) return;
    if (_index < _states.length - 1) {
      _states.removeRange(_index + 1, _states.length);
    }
    _states.add(next);
    _index = _states.length - 1;
  }

  OrbitCamera undo() {
    if (canUndo) _index -= 1;
    return current;
  }

  OrbitCamera redo() {
    if (canRedo) _index += 1;
    return current;
  }

  bool _same(OrbitCamera a, OrbitCamera b) =>
      a.yawDegrees == b.yawDegrees &&
      a.pitchDegrees == b.pitchDegrees &&
      a.distance == b.distance &&
      a.target.x == b.target.x &&
      a.target.y == b.target.y &&
      a.target.z == b.target.z &&
      a.fovDegrees == b.fovDegrees;
}
