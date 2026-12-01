import 'dart:math' as math;

final class Vec3 {
  const Vec3(this.x, this.y, this.z);
  final double x, y, z;

  static const zero = Vec3(0, 0, 0);

  bool get isFinite => x.isFinite && y.isFinite && z.isFinite;

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);
  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final len = length;
    if (len < 1e-12) return const Vec3(0, 0, 1);
    return this * (1 / len);
  }

  Vec3 cross(Vec3 other) => Vec3(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );

  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;
}

final class Vec2 {
  const Vec2(this.x, this.y);
  final double x, y;
  bool get isFinite => x.isFinite && y.isFinite;
}

/// Column-major 4x4 matrix.
final class Mat4 {
  const Mat4(this.m);
  final List<double> m;

  static const identity = Mat4([
    1, 0, 0, 0,
    0, 1, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  static Mat4 translation(Vec3 t) => Mat4([
    1, 0, 0, 0,
    0, 1, 0, 0,
    0, 0, 1, 0,
    t.x, t.y, t.z, 1,
  ]);

  static Mat4 scaling(Vec3 s) => Mat4([
    s.x, 0, 0, 0,
    0, s.y, 0, 0,
    0, 0, s.z, 0,
    0, 0, 0, 1,
  ]);

  /// glTF quaternion (x, y, z, w) to a rotation matrix.
  static Mat4 fromQuaternion(double x, double y, double z, double w) {
    final xx = x * x, yy = y * y, zz = z * z;
    final xy = x * y, xz = x * z, yz = y * z;
    final wx = w * x, wy = w * y, wz = w * z;
    return Mat4([
      1 - 2 * (yy + zz), 2 * (xy + wz), 2 * (xz - wy), 0,
      2 * (xy - wz), 1 - 2 * (xx + zz), 2 * (yz + wx), 0,
      2 * (xz + wy), 2 * (yz - wx), 1 - 2 * (xx + yy), 0,
      0, 0, 0, 1,
    ]);
  }

  static Mat4 fromColumnMajor(List<num> values) {
    if (values.length != 16) return identity;
    return Mat4([for (final v in values) v.toDouble()]);
  }

  Mat4 operator *(Mat4 other) {
    final a = m, b = other.m, o = List<double>.filled(16, 0);
    for (var col = 0; col < 4; col++) {
      for (var row = 0; row < 4; row++) {
        o[col * 4 + row] =
            a[row] * b[col * 4] +
            a[4 + row] * b[col * 4 + 1] +
            a[8 + row] * b[col * 4 + 2] +
            a[12 + row] * b[col * 4 + 3];
      }
    }
    return Mat4(o);
  }

  Vec3 transformPoint(Vec3 p) {
    final x = m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12];
    final y = m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13];
    final z = m[2] * p.x + m[6] * p.y + m[10] * p.z + m[14];
    final w = m[3] * p.x + m[7] * p.y + m[11] * p.z + m[15];
    if (w.abs() < 1e-12) return Vec3(x, y, z);
    return Vec3(x / w, y / w, z / w);
  }
}

final class Aabb {
  const Aabb(this.min, this.max);
  final Vec3 min, max;

  Vec3 get center => (min + max) * 0.5;

  double get radius {
    final e = max - min;
    return 0.5 * e.length;
  }
}
