/// 4×4 view / projection matrix summary for a camera pose.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'camera_exceptions.dart';
import 'camera_json.dart';

/// Immutable 4×4 view and perspective-projection summary, plus camera
/// basis vectors and a depth-of-field dispersion metric.
///
/// Matrices are stored in column-major order (16 finite `double`s,
/// OpenGL layout). The world is right-handed with **Y up**; the camera
/// looks along its local `-Z` axis. Euler composition is
/// \( R = R_y(\mathrm{yaw})\, R_x(\mathrm{pitch})\, R_z(\mathrm{roll}) \).
///
/// Every matrix element and vector component is finite and has `-0.0`
/// folded to `0.0`.
final class CameraMatrixSummary {
  /// Builds the summary from a pose, vertical FOV, clip planes, aspect
  /// ratio, and depth-of-field parameters.
  factory CameraMatrixSummary.fromPose({
    required double x,
    required double y,
    required double z,
    required double pitchDeg,
    required double yawDeg,
    required double rollDeg,
    required double fovDeg,
    required double aspectRatio,
    required double nearPlane,
    required double farPlane,
    required double focusDistance,
    required double apertureFStop,
  }) {
    final aspect = canonicalDouble(aspectRatio, 'aspectRatio');
    final near = canonicalDouble(nearPlane, 'nearPlane');
    final far = canonicalDouble(farPlane, 'farPlane');
    if (aspect <= 0.0) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidPath,
        'aspectRatio must be a strictly positive finite number',
      );
    }
    if (near <= 0.0) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidPath,
        'nearPlane must be a strictly positive finite number',
      );
    }
    if (far <= near) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidPath,
        'farPlane must be strictly greater than nearPlane',
      );
    }

    final basis = _cameraBasis(pitchDeg, yawDeg, rollDeg);
    final eyeX = canonicalDouble(x, 'x');
    final eyeY = canonicalDouble(y, 'y');
    final eyeZ = canonicalDouble(z, 'z');
    final view = _viewMatrix(basis, eyeX, eyeY, eyeZ);
    final projection = _projectionMatrix(
      fovDeg: canonicalDouble(fovDeg, 'fovDeg'),
      aspectRatio: aspect,
      nearPlane: near,
      farPlane: far,
    );
    final focus = canonicalDouble(focusDistance, 'focusDistance');
    final aperture = canonicalDouble(apertureFStop, 'apertureFStop');
    // Relative circle-of-confusion scale: proportional to 1/N, so a
    // wider aperture (smaller f-stop) yields a larger dispersion.
    final dofDispersion = canonicalDouble(1.0 / aperture, 'dofDispersion');
    return CameraMatrixSummary._(
      viewMatrix4x4: unmodifiableList(view),
      projectionMatrix4x4: unmodifiableList(projection),
      rightX: basis.rightX,
      rightY: basis.rightY,
      rightZ: basis.rightZ,
      upX: basis.upX,
      upY: basis.upY,
      upZ: basis.upZ,
      forwardX: basis.forwardX,
      forwardY: basis.forwardY,
      forwardZ: basis.forwardZ,
      dofDispersion: dofDispersion,
      focusDistance: focus,
      apertureFStop: aperture,
      aspectRatio: aspect,
      nearPlane: near,
      farPlane: far,
    );
  }

  const CameraMatrixSummary._({
    required this.viewMatrix4x4,
    required this.projectionMatrix4x4,
    required this.rightX,
    required this.rightY,
    required this.rightZ,
    required this.upX,
    required this.upY,
    required this.upZ,
    required this.forwardX,
    required this.forwardY,
    required this.forwardZ,
    required this.dofDispersion,
    required this.focusDistance,
    required this.apertureFStop,
    required this.aspectRatio,
    required this.nearPlane,
    required this.farPlane,
  });

  /// Column-major 4×4 view matrix (world → camera). Length 16.
  final List<double> viewMatrix4x4;

  /// Column-major 4×4 perspective projection matrix. Length 16.
  final List<double> projectionMatrix4x4;

  /// World-space camera right axis (local `+X`).
  final double rightX;

  /// Y component of the camera right axis.
  final double rightY;

  /// Z component of the camera right axis.
  final double rightZ;

  /// World-space camera up axis (local `+Y`).
  final double upX;

  /// Y component of the camera up axis.
  final double upY;

  /// Z component of the camera up axis.
  final double upZ;

  /// World-space camera forward axis (local `-Z`).
  final double forwardX;

  /// Y component of the camera forward axis.
  final double forwardY;

  /// Z component of the camera forward axis.
  final double forwardZ;

  /// Depth-of-field dispersion metric, equal to `1 / apertureFStop`.
  /// Larger at wider apertures.
  final double dofDispersion;

  /// Focus distance used to build this summary, in world units.
  final double focusDistance;

  /// Aperture used to build this summary, in f-stops.
  final double apertureFStop;

  /// Aspect ratio `width / height` used for the projection matrix.
  final double aspectRatio;

  /// Near clip plane.
  final double nearPlane;

  /// Far clip plane.
  final double farPlane;

  /// Transforms a world-space point by the view matrix.
  ///
  /// Returns a 4-vector `[x, y, z, w]` in camera / clip-adjacent
  /// space. For a well-formed view matrix the camera's own eye point
  /// maps to `(0, 0, 0, 1)`.
  List<double> viewTransformPoint(double worldX, double worldY, double worldZ) {
    return _mulPoint(viewMatrix4x4, worldX, worldY, worldZ, 1.0);
  }

  /// Transforms a camera-space point by the projection matrix.
  List<double> projectCameraPoint(
    double cameraX,
    double cameraY,
    double cameraZ,
  ) {
    return _mulPoint(projectionMatrix4x4, cameraX, cameraY, cameraZ, 1.0);
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'apertureFStop': apertureFStop,
    'aspectRatio': aspectRatio,
    'dofDispersion': dofDispersion,
    'farPlane': farPlane,
    'focusDistance': focusDistance,
    'forwardX': forwardX,
    'forwardY': forwardY,
    'forwardZ': forwardZ,
    'nearPlane': nearPlane,
    'projectionMatrix4x4': List<double>.from(projectionMatrix4x4),
    'rightX': rightX,
    'rightY': rightY,
    'rightZ': rightZ,
    'upX': upX,
    'upY': upY,
    'upZ': upZ,
    'version': 1,
    'viewMatrix4x4': List<double>.from(viewMatrix4x4),
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned matrix summary.
  factory CameraMatrixSummary.fromJson(Object? json) {
    final map = requireObject(json, 'matrix');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'Unsupported matrix summary version: $version',
      );
    }
    return CameraMatrixSummary._(
      viewMatrix4x4: _requireMatrix16(requireField(map, 'viewMatrix4x4')),
      projectionMatrix4x4: _requireMatrix16(
        requireField(map, 'projectionMatrix4x4'),
      ),
      rightX: requireFinite(requireField(map, 'rightX'), 'rightX'),
      rightY: requireFinite(requireField(map, 'rightY'), 'rightY'),
      rightZ: requireFinite(requireField(map, 'rightZ'), 'rightZ'),
      upX: requireFinite(requireField(map, 'upX'), 'upX'),
      upY: requireFinite(requireField(map, 'upY'), 'upY'),
      upZ: requireFinite(requireField(map, 'upZ'), 'upZ'),
      forwardX: requireFinite(requireField(map, 'forwardX'), 'forwardX'),
      forwardY: requireFinite(requireField(map, 'forwardY'), 'forwardY'),
      forwardZ: requireFinite(requireField(map, 'forwardZ'), 'forwardZ'),
      dofDispersion: requireFinite(
        requireField(map, 'dofDispersion'),
        'dofDispersion',
      ),
      focusDistance: requireFinite(
        requireField(map, 'focusDistance'),
        'focusDistance',
      ),
      apertureFStop: requireFinite(
        requireField(map, 'apertureFStop'),
        'apertureFStop',
      ),
      aspectRatio: requireFinite(
        requireField(map, 'aspectRatio'),
        'aspectRatio',
      ),
      nearPlane: requireFinite(requireField(map, 'nearPlane'), 'nearPlane'),
      farPlane: requireFinite(requireField(map, 'farPlane'), 'farPlane'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CameraMatrixSummary &&
      listEquals(other.viewMatrix4x4, viewMatrix4x4) &&
      listEquals(other.projectionMatrix4x4, projectionMatrix4x4) &&
      other.rightX == rightX &&
      other.rightY == rightY &&
      other.rightZ == rightZ &&
      other.upX == upX &&
      other.upY == upY &&
      other.upZ == upZ &&
      other.forwardX == forwardX &&
      other.forwardY == forwardY &&
      other.forwardZ == forwardZ &&
      other.dofDispersion == dofDispersion &&
      other.focusDistance == focusDistance &&
      other.apertureFStop == apertureFStop &&
      other.aspectRatio == aspectRatio &&
      other.nearPlane == nearPlane &&
      other.farPlane == farPlane;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(viewMatrix4x4),
    Object.hashAll(projectionMatrix4x4),
    rightX,
    rightY,
    rightZ,
    upX,
    upY,
    upZ,
    forwardX,
    forwardY,
    forwardZ,
    dofDispersion,
    focusDistance,
    apertureFStop,
    aspectRatio,
    nearPlane,
    farPlane,
  );

  @override
  String toString() =>
      'CameraMatrixSummary(fwd=($forwardX, $forwardY, $forwardZ), '
      'dof=$dofDispersion)';
}

final class _Basis {
  const _Basis({
    required this.rightX,
    required this.rightY,
    required this.rightZ,
    required this.upX,
    required this.upY,
    required this.upZ,
    required this.forwardX,
    required this.forwardY,
    required this.forwardZ,
    required this.backX,
    required this.backY,
    required this.backZ,
  });

  final double rightX;
  final double rightY;
  final double rightZ;
  final double upX;
  final double upY;
  final double upZ;
  final double forwardX;
  final double forwardY;
  final double forwardZ;
  final double backX;
  final double backY;
  final double backZ;
}

/// Right-handed Y-up basis from yaw / pitch / roll (degrees).
///
/// \( R = R_y(\mathrm{yaw})\, R_x(\mathrm{pitch})\, R_z(\mathrm{roll}) \).
/// Camera local axes: right `+X`, up `+Y`, forward `-Z`, back `+Z`.
_Basis _cameraBasis(double pitchDeg, double yawDeg, double rollDeg) {
  final pitch = _degToRad(pitchDeg);
  final yaw = _degToRad(yawDeg);
  final roll = _degToRad(rollDeg);
  final cp = math.cos(pitch);
  final sp = math.sin(pitch);
  final cy = math.cos(yaw);
  final sy = math.sin(yaw);
  final cr = math.cos(roll);
  final sr = math.sin(roll);

  // R = Ry * Rx * Rz, applied to column vectors.
  // right = R * (1, 0, 0)
  final rightX = canonicalDouble(cy * cr + sy * sp * sr, 'rightX');
  final rightY = canonicalDouble(cp * sr, 'rightY');
  final rightZ = canonicalDouble(-sy * cr + cy * sp * sr, 'rightZ');
  // up = R * (0, 1, 0)
  final upX = canonicalDouble(-cy * sr + sy * sp * cr, 'upX');
  final upY = canonicalDouble(cp * cr, 'upY');
  final upZ = canonicalDouble(sy * sr + cy * sp * cr, 'upZ');
  // back = R * (0, 0, 1)
  final backX = canonicalDouble(sy * cp, 'backX');
  final backY = canonicalDouble(-sp, 'backY');
  final backZ = canonicalDouble(cy * cp, 'backZ');
  // forward = -back
  final forwardX = canonicalDouble(-backX, 'forwardX');
  final forwardY = canonicalDouble(-backY, 'forwardY');
  final forwardZ = canonicalDouble(-backZ, 'forwardZ');

  return _Basis(
    rightX: rightX,
    rightY: rightY,
    rightZ: rightZ,
    upX: upX,
    upY: upY,
    upZ: upZ,
    forwardX: forwardX,
    forwardY: forwardY,
    forwardZ: forwardZ,
    backX: backX,
    backY: backY,
    backZ: backZ,
  );
}

List<double> _viewMatrix(_Basis basis, double eyeX, double eyeY, double eyeZ) {
  final tx = canonicalDouble(
    -(basis.rightX * eyeX + basis.rightY * eyeY + basis.rightZ * eyeZ),
    'view.m30',
  );
  final ty = canonicalDouble(
    -(basis.upX * eyeX + basis.upY * eyeY + basis.upZ * eyeZ),
    'view.m31',
  );
  final tz = canonicalDouble(
    -(basis.backX * eyeX + basis.backY * eyeY + basis.backZ * eyeZ),
    'view.m32',
  );
  // Column-major: columns are (right, up, back, translation).
  return [
    basis.rightX, basis.upX, basis.backX, 0.0, // column 0
    basis.rightY, basis.upY, basis.backY, 0.0, // column 1
    basis.rightZ, basis.upZ, basis.backZ, 0.0, // column 2
    tx, ty, tz, 1.0, // column 3
  ];
}

List<double> _projectionMatrix({
  required double fovDeg,
  required double aspectRatio,
  required double nearPlane,
  required double farPlane,
}) {
  final halfFov = _degToRad(fovDeg) * 0.5;
  final tanHalf = math.tan(halfFov);
  if (tanHalf <= 0.0 || !tanHalf.isFinite) {
    throw CameraFxException(
      CameraFxErrorCode.invalidPath,
      'fovDeg produced a degenerate perspective projection: $fovDeg',
    );
  }
  final f = canonicalDouble(1.0 / tanHalf, 'proj.f');
  final a = canonicalDouble(f / aspectRatio, 'proj.m00');
  final zDenom = nearPlane - farPlane;
  final m22 = canonicalDouble((farPlane + nearPlane) / zDenom, 'proj.m22');
  final m32 = canonicalDouble(
    (2.0 * farPlane * nearPlane) / zDenom,
    'proj.m32',
  );
  // Column-major OpenGL-style clip space (NDC z in [-1, 1]).
  return [
    a, 0.0, 0.0, 0.0, // column 0
    0.0, f, 0.0, 0.0, // column 1
    0.0, 0.0, m22, -1.0, // column 2
    0.0, 0.0, m32, 0.0, // column 3
  ];
}

List<double> _mulPoint(List<double> m, double x, double y, double z, double w) {
  return [
    canonicalDouble(m[0] * x + m[4] * y + m[8] * z + m[12] * w, 'px'),
    canonicalDouble(m[1] * x + m[5] * y + m[9] * z + m[13] * w, 'py'),
    canonicalDouble(m[2] * x + m[6] * y + m[10] * z + m[14] * w, 'pz'),
    canonicalDouble(m[3] * x + m[7] * y + m[11] * z + m[15] * w, 'pw'),
  ];
}

List<double> _requireMatrix16(Object? json) {
  final list = requireList(json, 'matrix4x4');
  if (list.length != 16) {
    throw CameraFxException(
      CameraFxErrorCode.invalidJson,
      'matrix4x4 must contain exactly 16 finite numbers, got ${list.length}',
    );
  }
  return unmodifiableList([
    for (var i = 0; i < 16; i++) requireFinite(list[i], 'matrix4x4[$i]'),
  ]);
}

double _degToRad(double degrees) =>
    canonicalDouble(degrees * (math.pi / 180.0), 'radians');
