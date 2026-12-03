/// Immutable 3D camera-rig keyframe with documented numeric guard-rails.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'camera_exceptions.dart';
import 'camera_interpolation.dart';
import 'camera_json.dart';

/// A single sample on a 3D camera path.
///
/// Guard-rails (strict — out-of-range values are rejected, not clamped):
///
/// * [timeMs] is a non-negative integer millisecond timestamp.
/// * [x], [y], [z] are finite world-space coordinates.
/// * [pitchDeg], [yawDeg], [rollDeg] are finite Euler angles in
///   degrees, each in `[-3600.0, 3600.0]` (up to ten full turns; no
///   implicit wrap is applied during interpolation).
/// * [fovDeg] (vertical field of view) is in `[5.0, 170.0]`, keeping
///   the perspective projection non-degenerate.
/// * [focusDistance] is in `[0.05, 10000.0]` (strictly positive).
/// * [apertureFStop] is in `[0.7, 64.0]` (strictly positive).
///
/// [interpolation] is the mode used on the interval that *starts* at
/// this keyframe and ends at the next one. The default is
/// [CameraInterpolationMode.easeInOut] (cinematic ease, zero endpoint
/// velocity). `NaN` and `±Infinity` are always rejected; `-0.0` is
/// folded to `0.0`.
final class CameraRig3DKeyframe {
  /// Creates a keyframe after applying the documented guard-rails.
  factory CameraRig3DKeyframe({
    required int timeMs,
    double x = 0.0,
    double y = 0.0,
    double z = 0.0,
    double pitchDeg = 0.0,
    double yawDeg = 0.0,
    double rollDeg = 0.0,
    double fovDeg = CameraRig3DKeyframe.defaultFovDeg,
    double focusDistance = CameraRig3DKeyframe.defaultFocusDistance,
    double apertureFStop = CameraRig3DKeyframe.defaultApertureFStop,
    CameraInterpolationMode interpolation = CameraInterpolationMode.easeInOut,
  }) {
    if (timeMs < 0) {
      throw CameraFxException(
        CameraFxErrorCode.invalidKeyframe,
        'timeMs must be >= 0, got $timeMs',
      );
    }
    return CameraRig3DKeyframe._(
      timeMs: timeMs,
      x: canonicalDouble(x, 'x'),
      y: canonicalDouble(y, 'y'),
      z: canonicalDouble(z, 'z'),
      pitchDeg: requireRange(pitchDeg, 'pitchDeg', minEulerDeg, maxEulerDeg),
      yawDeg: requireRange(yawDeg, 'yawDeg', minEulerDeg, maxEulerDeg),
      rollDeg: requireRange(rollDeg, 'rollDeg', minEulerDeg, maxEulerDeg),
      fovDeg: requireRange(fovDeg, 'fovDeg', minFovDeg, maxFovDeg),
      focusDistance: requireRange(
        focusDistance,
        'focusDistance',
        minFocusDistance,
        maxFocusDistance,
      ),
      apertureFStop: requireRange(
        apertureFStop,
        'apertureFStop',
        minApertureFStop,
        maxApertureFStop,
      ),
      interpolation: interpolation,
    );
  }

  const CameraRig3DKeyframe._({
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
  });

  /// Lower Euler-angle bound, in degrees.
  static const minEulerDeg = -3600.0;

  /// Upper Euler-angle bound, in degrees.
  static const maxEulerDeg = 3600.0;

  /// Minimum vertical field of view, in degrees.
  static const minFovDeg = 5.0;

  /// Maximum vertical field of view, in degrees.
  static const maxFovDeg = 170.0;

  /// Default vertical field of view, in degrees.
  static const defaultFovDeg = 50.0;

  /// Minimum focus distance, in world units.
  static const minFocusDistance = 0.05;

  /// Maximum focus distance, in world units.
  static const maxFocusDistance = 10000.0;

  /// Default focus distance, in world units.
  static const defaultFocusDistance = 5.0;

  /// Minimum aperture (widest opening), in f-stops.
  static const minApertureFStop = 0.7;

  /// Maximum aperture (narrowest opening), in f-stops.
  static const maxApertureFStop = 64.0;

  /// Default cinematic aperture, in f-stops.
  static const defaultApertureFStop = 2.8;

  /// Non-negative timestamp, in integer milliseconds.
  final int timeMs;

  /// World-space X position.
  final double x;

  /// World-space Y position (positive is up).
  final double y;

  /// World-space Z position (positive is toward the viewer when the
  /// camera uses the identity orientation and looks along `-Z`).
  final double z;

  /// Pitch (rotation about the camera-local / world X axis after yaw),
  /// in degrees. Positive pitch looks upward.
  final double pitchDeg;

  /// Yaw (rotation about the world Y axis), in degrees. Positive yaw
  /// is a right-handed rotation: the camera turns toward `-X`.
  final double yawDeg;

  /// Roll (rotation about the camera-local Z axis), in degrees.
  /// Positive roll tilts the camera clockwise when looking along `-Z`.
  final double rollDeg;

  /// Vertical field of view, in degrees. Always in `[5.0, 170.0]`.
  final double fovDeg;

  /// Focus distance, in world units. Always in `[0.05, 10000.0]`.
  final double focusDistance;

  /// Aperture, in f-stops. Always in `[0.7, 64.0]`.
  final double apertureFStop;

  /// Interpolation mode used on the interval starting at this keyframe.
  final CameraInterpolationMode interpolation;

  /// Returns a copy with the provided fields replaced (then re-validated).
  CameraRig3DKeyframe copyWith({
    int? timeMs,
    double? x,
    double? y,
    double? z,
    double? pitchDeg,
    double? yawDeg,
    double? rollDeg,
    double? fovDeg,
    double? focusDistance,
    double? apertureFStop,
    CameraInterpolationMode? interpolation,
  }) {
    return CameraRig3DKeyframe(
      timeMs: timeMs ?? this.timeMs,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      pitchDeg: pitchDeg ?? this.pitchDeg,
      yawDeg: yawDeg ?? this.yawDeg,
      rollDeg: rollDeg ?? this.rollDeg,
      fovDeg: fovDeg ?? this.fovDeg,
      focusDistance: focusDistance ?? this.focusDistance,
      apertureFStop: apertureFStop ?? this.apertureFStop,
      interpolation: interpolation ?? this.interpolation,
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'apertureFStop': apertureFStop,
    'focusDistance': focusDistance,
    'fovDeg': fovDeg,
    'interpolation': interpolation.wireKey,
    'pitchDeg': pitchDeg,
    'rollDeg': rollDeg,
    'timeMs': timeMs,
    'version': 1,
    'x': x,
    'y': y,
    'yawDeg': yawDeg,
    'z': z,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned keyframe object.
  factory CameraRig3DKeyframe.fromJson(Object? json) {
    final map = requireObject(json, 'keyframe');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'Unsupported keyframe version: $version',
      );
    }
    return CameraRig3DKeyframe(
      timeMs: requireInt(requireField(map, 'timeMs'), 'timeMs'),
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
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CameraRig3DKeyframe &&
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
      other.interpolation == interpolation;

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
  );

  @override
  String toString() =>
      'CameraRig3DKeyframe(t=$timeMs, p=($x, $y, $z), '
      'e=($pitchDeg, $yawDeg, $rollDeg), fov=$fovDeg, '
      'focus=$focusDistance, N=$apertureFStop, i=${interpolation.wireKey})';
}
