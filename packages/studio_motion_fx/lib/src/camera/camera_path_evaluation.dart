/// Immutable result of evaluating a 3D camera path at one instant.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'camera_exceptions.dart';
import 'camera_interpolation.dart';
import 'camera_json.dart';
import 'camera_matrix_summary.dart';
import 'motion_blur_shutter_spec.dart';

/// Deterministic camera-path sample: pose, instantaneous velocity,
/// motion-blur intensity, and a 4×4 view / projection summary.
final class CameraPathEvaluation {
  /// Creates an evaluation. All numeric fields must already be
  /// finite; `-0.0` is folded to `0.0`.
  factory CameraPathEvaluation({
    required double timeMs,
    required double x,
    required double y,
    required double z,
    required double pitchDeg,
    required double yawDeg,
    required double rollDeg,
    required double fovDeg,
    required double focusDistance,
    required double apertureFStop,
    required CameraInterpolationMode interpolation,
    required double vx,
    required double vy,
    required double vz,
    required double linearSpeedUnitsPerSec,
    required double pitchVelDegPerSec,
    required double yawVelDegPerSec,
    required double rollVelDegPerSec,
    required double angularSpeedDegPerSec,
    required double motionBlurIntensity,
    required MotionBlurShutterSpec shutter,
    required CameraMatrixSummary matrix,
  }) {
    return CameraPathEvaluation._(
      timeMs: canonicalDouble(timeMs, 'timeMs'),
      x: canonicalDouble(x, 'x'),
      y: canonicalDouble(y, 'y'),
      z: canonicalDouble(z, 'z'),
      pitchDeg: canonicalDouble(pitchDeg, 'pitchDeg'),
      yawDeg: canonicalDouble(yawDeg, 'yawDeg'),
      rollDeg: canonicalDouble(rollDeg, 'rollDeg'),
      fovDeg: canonicalDouble(fovDeg, 'fovDeg'),
      focusDistance: canonicalDouble(focusDistance, 'focusDistance'),
      apertureFStop: canonicalDouble(apertureFStop, 'apertureFStop'),
      interpolation: interpolation,
      vx: canonicalDouble(vx, 'vx'),
      vy: canonicalDouble(vy, 'vy'),
      vz: canonicalDouble(vz, 'vz'),
      linearSpeedUnitsPerSec: canonicalDouble(
        linearSpeedUnitsPerSec,
        'linearSpeedUnitsPerSec',
      ),
      pitchVelDegPerSec: canonicalDouble(
        pitchVelDegPerSec,
        'pitchVelDegPerSec',
      ),
      yawVelDegPerSec: canonicalDouble(yawVelDegPerSec, 'yawVelDegPerSec'),
      rollVelDegPerSec: canonicalDouble(rollVelDegPerSec, 'rollVelDegPerSec'),
      angularSpeedDegPerSec: canonicalDouble(
        angularSpeedDegPerSec,
        'angularSpeedDegPerSec',
      ),
      motionBlurIntensity: requireRange(
        motionBlurIntensity,
        'motionBlurIntensity',
        0.0,
        1.0,
      ),
      shutter: shutter,
      matrix: matrix,
    );
  }

  const CameraPathEvaluation._({
    required this.timeMs,
    required this.x,
    required this.y,
    required this.z,
    required this.pitchDeg,
    required this.yawDeg,
    required this.rollDeg,
    required this.fovDeg,
    required this.focusDistance,
    required this.apertureFStop,
    required this.interpolation,
    required this.vx,
    required this.vy,
    required this.vz,
    required this.linearSpeedUnitsPerSec,
    required this.pitchVelDegPerSec,
    required this.yawVelDegPerSec,
    required this.rollVelDegPerSec,
    required this.angularSpeedDegPerSec,
    required this.motionBlurIntensity,
    required this.shutter,
    required this.matrix,
  });

  /// Evaluation time, in milliseconds (may be fractional).
  final double timeMs;

  /// World-space X position.
  final double x;

  /// World-space Y position.
  final double y;

  /// World-space Z position.
  final double z;

  /// Pitch in degrees.
  final double pitchDeg;

  /// Yaw in degrees.
  final double yawDeg;

  /// Roll in degrees.
  final double rollDeg;

  /// Vertical field of view, in degrees.
  final double fovDeg;

  /// Focus distance, in world units.
  final double focusDistance;

  /// Aperture, in f-stops.
  final double apertureFStop;

  /// Interpolation mode that produced this sample (the left
  /// keyframe's mode, or the clamped keyframe's mode outside the
  /// path).
  final CameraInterpolationMode interpolation;

  /// Instantaneous linear velocity X, in world units per second.
  final double vx;

  /// Instantaneous linear velocity Y, in world units per second.
  final double vy;

  /// Instantaneous linear velocity Z, in world units per second.
  final double vz;

  /// Scalar linear speed, in world units per second. Always `>= 0`.
  final double linearSpeedUnitsPerSec;

  /// Instantaneous pitch rate, in degrees per second.
  final double pitchVelDegPerSec;

  /// Instantaneous yaw rate, in degrees per second.
  final double yawVelDegPerSec;

  /// Instantaneous roll rate, in degrees per second.
  final double rollVelDegPerSec;

  /// Scalar angular speed, in degrees per second. Always `>= 0`.
  final double angularSpeedDegPerSec;

  /// Normalized motion-blur intensity in `[0.0, 1.0]`.
  final double motionBlurIntensity;

  /// Shutter used to compute [motionBlurIntensity].
  final MotionBlurShutterSpec shutter;

  /// 4×4 view / projection summary at this instant.
  final CameraMatrixSummary matrix;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'angularSpeedDegPerSec': angularSpeedDegPerSec,
    'apertureFStop': apertureFStop,
    'focusDistance': focusDistance,
    'fovDeg': fovDeg,
    'interpolation': interpolation.wireKey,
    'linearSpeedUnitsPerSec': linearSpeedUnitsPerSec,
    'matrix': matrix.toJson(),
    'motionBlurIntensity': motionBlurIntensity,
    'pitchDeg': pitchDeg,
    'pitchVelDegPerSec': pitchVelDegPerSec,
    'rollDeg': rollDeg,
    'rollVelDegPerSec': rollVelDegPerSec,
    'shutter': shutter.toJson(),
    'timeMs': timeMs,
    'version': 1,
    'vx': vx,
    'vy': vy,
    'vz': vz,
    'x': x,
    'y': y,
    'yawDeg': yawDeg,
    'yawVelDegPerSec': yawVelDegPerSec,
    'z': z,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned evaluation object.
  factory CameraPathEvaluation.fromJson(Object? json) {
    final map = requireObject(json, 'evaluation');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'Unsupported evaluation version: $version',
      );
    }
    return CameraPathEvaluation(
      timeMs: requireFinite(requireField(map, 'timeMs'), 'timeMs'),
      x: requireFinite(requireField(map, 'x'), 'x'),
      y: requireFinite(requireField(map, 'y'), 'y'),
      z: requireFinite(requireField(map, 'z'), 'z'),
      pitchDeg: requireFinite(requireField(map, 'pitchDeg'), 'pitchDeg'),
      yawDeg: requireFinite(requireField(map, 'yawDeg'), 'yawDeg'),
      rollDeg: requireFinite(requireField(map, 'rollDeg'), 'rollDeg'),
      fovDeg: requireFinite(requireField(map, 'fovDeg'), 'fovDeg'),
      focusDistance: requireFinite(
        requireField(map, 'focusDistance'),
        'focusDistance',
      ),
      apertureFStop: requireFinite(
        requireField(map, 'apertureFStop'),
        'apertureFStop',
      ),
      interpolation: CameraInterpolationMode.parse(
        requireString(requireField(map, 'interpolation'), 'interpolation'),
      ),
      vx: requireFinite(requireField(map, 'vx'), 'vx'),
      vy: requireFinite(requireField(map, 'vy'), 'vy'),
      vz: requireFinite(requireField(map, 'vz'), 'vz'),
      linearSpeedUnitsPerSec: requireFinite(
        requireField(map, 'linearSpeedUnitsPerSec'),
        'linearSpeedUnitsPerSec',
      ),
      pitchVelDegPerSec: requireFinite(
        requireField(map, 'pitchVelDegPerSec'),
        'pitchVelDegPerSec',
      ),
      yawVelDegPerSec: requireFinite(
        requireField(map, 'yawVelDegPerSec'),
        'yawVelDegPerSec',
      ),
      rollVelDegPerSec: requireFinite(
        requireField(map, 'rollVelDegPerSec'),
        'rollVelDegPerSec',
      ),
      angularSpeedDegPerSec: requireFinite(
        requireField(map, 'angularSpeedDegPerSec'),
        'angularSpeedDegPerSec',
      ),
      motionBlurIntensity: requireFinite(
        requireField(map, 'motionBlurIntensity'),
        'motionBlurIntensity',
      ),
      shutter: MotionBlurShutterSpec.fromJson(requireField(map, 'shutter')),
      matrix: CameraMatrixSummary.fromJson(requireField(map, 'matrix')),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CameraPathEvaluation &&
      other.timeMs == timeMs &&
      other.x == x &&
      other.y == y &&
      other.z == z &&
      other.pitchDeg == pitchDeg &&
      other.yawDeg == yawDeg &&
      other.rollDeg == rollDeg &&
      other.fovDeg == fovDeg &&
      other.focusDistance == focusDistance &&
      other.apertureFStop == apertureFStop &&
      other.interpolation == interpolation &&
      other.vx == vx &&
      other.vy == vy &&
      other.vz == vz &&
      other.linearSpeedUnitsPerSec == linearSpeedUnitsPerSec &&
      other.pitchVelDegPerSec == pitchVelDegPerSec &&
      other.yawVelDegPerSec == yawVelDegPerSec &&
      other.rollVelDegPerSec == rollVelDegPerSec &&
      other.angularSpeedDegPerSec == angularSpeedDegPerSec &&
      other.motionBlurIntensity == motionBlurIntensity &&
      other.shutter == shutter &&
      other.matrix == matrix;

  @override
  int get hashCode => Object.hash(
    timeMs,
    x,
    y,
    z,
    pitchDeg,
    yawDeg,
    rollDeg,
    fovDeg,
    focusDistance,
    apertureFStop,
    interpolation,
    vx,
    vy,
    vz,
    linearSpeedUnitsPerSec,
    Object.hash(
      pitchVelDegPerSec,
      yawVelDegPerSec,
      rollVelDegPerSec,
      angularSpeedDegPerSec,
      motionBlurIntensity,
      shutter,
      matrix,
    ),
  );

  @override
  String toString() =>
      'CameraPathEvaluation(t=$timeMs, p=($x, $y, $z), '
      'speed=$linearSpeedUnitsPerSec, blur=$motionBlurIntensity)';
}
