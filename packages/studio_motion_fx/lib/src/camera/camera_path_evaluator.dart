/// Deterministic 3D camera-path evaluator with analytic velocities.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'camera_exceptions.dart';
import 'camera_interpolation.dart';
import 'camera_json.dart';
import 'camera_matrix_summary.dart';
import 'camera_path_evaluation.dart';
import 'camera_rig_keyframe.dart';
import 'motion_blur_shutter_spec.dart';

/// Evaluates a strictly time-monotonic sequence of
/// [CameraRig3DKeyframe]s at an arbitrary instant.
///
/// * An empty sequence, a repeated [CameraRig3DKeyframe.timeMs], or a
///   non-increasing timestamp is rejected.
/// * Times strictly before the first keyframe clamp to the first pose
///   with zero velocity and zero motion blur.
/// * Times strictly after the last keyframe clamp to the last pose
///   with zero velocity and zero motion blur.
/// * Times on or inside the path interpolate with the *left*
///   keyframe's [CameraRig3DKeyframe.interpolation]. At the last
///   keyframe the last interval is used (`u = 1`), so [linear]
///   retains its constant segment speed while [easeInOut] /
///   [smoothstep] have zero endpoint velocity.
/// * Euler angles are interpolated component-wise with no shortest-path
///   wrapping, so a 0° → 360° yaw is a full turn.
///
/// All arithmetic is deterministic: no wall-clock time and no unseeded
/// random numbers. `NaN` / `Infinity` are rejected; `-0.0` is folded.
final class CameraPathEvaluator {
  /// Validates [keyframes] and the clip / aspect parameters.
  factory CameraPathEvaluator({
    required List<CameraRig3DKeyframe> keyframes,
    MotionBlurShutterSpec shutter = MotionBlurShutterSpec.cinematic,
    double aspectRatio = CameraPathEvaluator.defaultAspectRatio,
    double nearPlane = CameraPathEvaluator.defaultNearPlane,
    double farPlane = CameraPathEvaluator.defaultFarPlane,
  }) {
    if (keyframes.isEmpty) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidPath,
        'Camera path must contain at least one keyframe',
      );
    }
    for (var i = 0; i < keyframes.length; i++) {
      if (i > 0 && keyframes[i].timeMs <= keyframes[i - 1].timeMs) {
        throw CameraFxException(
          CameraFxErrorCode.invalidPath,
          'Camera path timeMs must be strictly increasing; '
          'index $i has ${keyframes[i].timeMs} after '
          '${keyframes[i - 1].timeMs}',
        );
      }
    }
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
    return CameraPathEvaluator._(
      keyframes: unmodifiableList(keyframes),
      shutter: shutter,
      aspectRatio: aspect,
      nearPlane: near,
      farPlane: far,
    );
  }

  const CameraPathEvaluator._({
    required this.keyframes,
    required this.shutter,
    required this.aspectRatio,
    required this.nearPlane,
    required this.farPlane,
  });

  /// Default frame aspect ratio (`16 / 9`).
  static const defaultAspectRatio = 16.0 / 9.0;

  /// Default near clip plane.
  static const defaultNearPlane = 0.1;

  /// Default far clip plane.
  static const defaultFarPlane = 1000.0;

  /// Strictly time-monotonic keyframe sequence. Never empty.
  final List<CameraRig3DKeyframe> keyframes;

  /// Shutter used to convert velocity into motion-blur intensity.
  final MotionBlurShutterSpec shutter;

  /// Frame aspect ratio `width / height`. Strictly positive.
  final double aspectRatio;

  /// Near clip plane. Strictly positive, and strictly less than
  /// [farPlane].
  final double nearPlane;

  /// Far clip plane.
  final double farPlane;

  /// Number of keyframes on the path.
  int get length => keyframes.length;

  /// Timestamp of the first keyframe, in milliseconds.
  int get firstTimeMs => keyframes.first.timeMs;

  /// Timestamp of the last keyframe, in milliseconds.
  int get lastTimeMs => keyframes.last.timeMs;

  /// Evaluates the path at [timeMs].
  ///
  /// [timeMs] may be an integer or a finite `double` (sub-millisecond
  /// instants are supported). Non-finite values are rejected;
  /// negative instants clamp to the first keyframe.
  CameraPathEvaluation evaluate(num timeMs) {
    final t = canonicalDouble(timeMs.toDouble(), 'timeMs');
    final first = keyframes.first;
    final last = keyframes.last;
    if (t < first.timeMs || keyframes.length == 1) {
      return _hold(t, first);
    }
    if (t > last.timeMs) {
      return _hold(t, last);
    }
    // Largest index i such that keyframes[i].timeMs <= t.
    var i = 0;
    for (var k = 1; k < keyframes.length; k++) {
      if (keyframes[k].timeMs <= t) {
        i = k;
      } else {
        break;
      }
    }
    if (i == keyframes.length - 1) {
      // Exactly at the last keyframe: use the last interval (u = 1).
      return _interpolate(t, keyframes[i - 1], keyframes[i]);
    }
    return _interpolate(t, keyframes[i], keyframes[i + 1]);
  }

  CameraPathEvaluation _hold(double timeMs, CameraRig3DKeyframe pose) {
    return _compose(
      timeMs: timeMs,
      x: pose.x,
      y: pose.y,
      z: pose.z,
      pitchDeg: pose.pitchDeg,
      yawDeg: pose.yawDeg,
      rollDeg: pose.rollDeg,
      fovDeg: pose.fovDeg,
      focusDistance: pose.focusDistance,
      apertureFStop: pose.apertureFStop,
      interpolation: pose.interpolation,
      vx: 0.0,
      vy: 0.0,
      vz: 0.0,
      pitchVelDegPerSec: 0.0,
      yawVelDegPerSec: 0.0,
      rollVelDegPerSec: 0.0,
    );
  }

  CameraPathEvaluation _interpolate(
    double timeMs,
    CameraRig3DKeyframe left,
    CameraRig3DKeyframe right,
  ) {
    final durationMs = (right.timeMs - left.timeMs).toDouble();
    final u = canonicalDouble((timeMs - left.timeMs) / durationMs, 'u');
    final mode = left.interpolation;
    return _compose(
      timeMs: timeMs,
      x: mode.interpolate(left.x, right.x, u),
      y: mode.interpolate(left.y, right.y, u),
      z: mode.interpolate(left.z, right.z, u),
      pitchDeg: mode.interpolate(left.pitchDeg, right.pitchDeg, u),
      yawDeg: mode.interpolate(left.yawDeg, right.yawDeg, u),
      rollDeg: mode.interpolate(left.rollDeg, right.rollDeg, u),
      fovDeg: mode.interpolate(left.fovDeg, right.fovDeg, u),
      focusDistance: mode.interpolate(
        left.focusDistance,
        right.focusDistance,
        u,
      ),
      apertureFStop: mode.interpolate(
        left.apertureFStop,
        right.apertureFStop,
        u,
      ),
      interpolation: mode,
      vx: mode.velocityPerSecond(left.x, right.x, u, durationMs),
      vy: mode.velocityPerSecond(left.y, right.y, u, durationMs),
      vz: mode.velocityPerSecond(left.z, right.z, u, durationMs),
      pitchVelDegPerSec: mode.velocityPerSecond(
        left.pitchDeg,
        right.pitchDeg,
        u,
        durationMs,
      ),
      yawVelDegPerSec: mode.velocityPerSecond(
        left.yawDeg,
        right.yawDeg,
        u,
        durationMs,
      ),
      rollVelDegPerSec: mode.velocityPerSecond(
        left.rollDeg,
        right.rollDeg,
        u,
        durationMs,
      ),
    );
  }

  CameraPathEvaluation _compose({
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
    required double pitchVelDegPerSec,
    required double yawVelDegPerSec,
    required double rollVelDegPerSec,
  }) {
    final linearSpeed = canonicalDouble(
      math.sqrt(vx * vx + vy * vy + vz * vz),
      'linearSpeedUnitsPerSec',
    );
    final angularSpeed = canonicalDouble(
      math.sqrt(
        pitchVelDegPerSec * pitchVelDegPerSec +
            yawVelDegPerSec * yawVelDegPerSec +
            rollVelDegPerSec * rollVelDegPerSec,
      ),
      'angularSpeedDegPerSec',
    );
    final blur = shutter.intensityFor(
      linearSpeedUnitsPerSec: linearSpeed,
      angularSpeedDegPerSec: angularSpeed,
    );
    final matrix = CameraMatrixSummary.fromPose(
      x: x,
      y: y,
      z: z,
      pitchDeg: pitchDeg,
      yawDeg: yawDeg,
      rollDeg: rollDeg,
      fovDeg: fovDeg,
      aspectRatio: aspectRatio,
      nearPlane: nearPlane,
      farPlane: farPlane,
      focusDistance: focusDistance,
      apertureFStop: apertureFStop,
    );
    return CameraPathEvaluation(
      timeMs: timeMs,
      x: x,
      y: y,
      z: z,
      pitchDeg: pitchDeg,
      yawDeg: yawDeg,
      rollDeg: rollDeg,
      fovDeg: fovDeg,
      focusDistance: focusDistance,
      apertureFStop: apertureFStop,
      interpolation: interpolation,
      vx: vx,
      vy: vy,
      vz: vz,
      linearSpeedUnitsPerSec: linearSpeed,
      pitchVelDegPerSec: pitchVelDegPerSec,
      yawVelDegPerSec: yawVelDegPerSec,
      rollVelDegPerSec: rollVelDegPerSec,
      angularSpeedDegPerSec: angularSpeed,
      motionBlurIntensity: blur,
      shutter: shutter,
      matrix: matrix,
    );
  }
}
