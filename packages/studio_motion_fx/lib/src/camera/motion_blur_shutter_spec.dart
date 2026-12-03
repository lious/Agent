/// Motion-blur shutter specification (angle, samples, exposure).
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'camera_exceptions.dart';
import 'camera_json.dart';

/// Immutable shutter used to convert instantaneous camera velocity
/// into a normalized motion-blur intensity.
///
/// * [shutterAngleDeg] is in `[0.0, 360.0]`. The default `180.0` is
///   the cinematic 180° shutter. A value of `0.0` disables motion blur
///   entirely (intensity is identically `0.0`).
/// * [shutterDutyCycle] equals [shutterAngleDeg] `/ 360.0` and is the
///   open-shutter fraction of a frame.
/// * [sampleCount] is the reconstruction sample count, in `[1, 64]`.
///   The default is `8`.
/// * [referenceFps] is a strictly positive frame-rate reference used
///   only to convert the shutter angle into an exposure duration:
///   `exposureSeconds = shutterDutyCycle / referenceFps`. Default
///   `30.0`.
/// * [intensityScale] is an optional non-negative multiplier applied
///   to the evaluated motion-blur intensity, in `[0.0, 8.0]`. Default
///   `1.0`.
/// * [phaseDeg] is an optional shutter phase in `[0.0, 360.0]`,
///   default `0.0`. It is stored and round-tripped but does not change
///   the scalar intensity (phase is a reconstruction concern).
///
/// `NaN` and `±Infinity` are rejected. `-0.0` is folded to `0.0`.
final class MotionBlurShutterSpec {
  /// Creates a shutter specification after applying the documented
  /// guard-rails.
  factory MotionBlurShutterSpec({
    double shutterAngleDeg = MotionBlurShutterSpec.defaultShutterAngleDeg,
    int sampleCount = MotionBlurShutterSpec.defaultSampleCount,
    double referenceFps = MotionBlurShutterSpec.defaultReferenceFps,
    double intensityScale = MotionBlurShutterSpec.defaultIntensityScale,
    double phaseDeg = 0.0,
  }) {
    if (sampleCount < minSampleCount || sampleCount > maxSampleCount) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'sampleCount must be in [$minSampleCount, $maxSampleCount], '
        'got $sampleCount',
      );
    }
    return MotionBlurShutterSpec._(
      shutterAngleDeg: requireRange(
        shutterAngleDeg,
        'shutterAngleDeg',
        minShutterAngleDeg,
        maxShutterAngleDeg,
      ),
      sampleCount: sampleCount,
      referenceFps: requireRange(
        referenceFps,
        'referenceFps',
        minReferenceFps,
        maxReferenceFps,
      ),
      intensityScale: requireRange(
        intensityScale,
        'intensityScale',
        minIntensityScale,
        maxIntensityScale,
      ),
      phaseDeg: requireRange(phaseDeg, 'phaseDeg', 0.0, 360.0),
    );
  }

  const MotionBlurShutterSpec._({
    required this.shutterAngleDeg,
    required this.sampleCount,
    required this.referenceFps,
    required this.intensityScale,
    required this.phaseDeg,
  });

  /// Cinematic 180° shutter at 30 fps with 8 samples and unit scale.
  static const cinematic = MotionBlurShutterSpec._(
    shutterAngleDeg: defaultShutterAngleDeg,
    sampleCount: defaultSampleCount,
    referenceFps: defaultReferenceFps,
    intensityScale: defaultIntensityScale,
    phaseDeg: 0.0,
  );

  /// Minimum shutter angle (motion blur disabled).
  static const minShutterAngleDeg = 0.0;

  /// Maximum shutter angle (fully open shutter).
  static const maxShutterAngleDeg = 360.0;

  /// Default cinematic shutter angle.
  static const defaultShutterAngleDeg = 180.0;

  /// Minimum reconstruction sample count.
  static const minSampleCount = 1;

  /// Maximum reconstruction sample count.
  static const maxSampleCount = 64;

  /// Default reconstruction sample count.
  static const defaultSampleCount = 8;

  /// Minimum reference frame rate.
  static const minReferenceFps = 1.0;

  /// Maximum reference frame rate.
  static const maxReferenceFps = 240.0;

  /// Default reference frame rate.
  static const defaultReferenceFps = 30.0;

  /// Minimum intensity scale.
  static const minIntensityScale = 0.0;

  /// Maximum intensity scale.
  static const maxIntensityScale = 8.0;

  /// Default intensity scale (no gain).
  static const defaultIntensityScale = 1.0;

  /// Exposure travel in world units that maps to intensity `1.0` when
  /// angular travel is zero. Kept conservative so typical test speeds
  /// do not saturate before a 360° shutter.
  static const referenceLinearBlurUnits = 2.0;

  /// Exposure rotation in degrees that maps to intensity `1.0` when
  /// linear travel is zero.
  static const referenceAngularBlurDeg = 45.0;

  /// Shutter angle in degrees. Always in `[0.0, 360.0]`.
  final double shutterAngleDeg;

  /// Reconstruction sample count. Always in `[1, 64]`.
  final int sampleCount;

  /// Reference frame rate used to compute [exposureSeconds].
  final double referenceFps;

  /// Multiplier applied to the evaluated motion-blur intensity.
  final double intensityScale;

  /// Optional shutter phase, in degrees. Always in `[0.0, 360.0]`.
  final double phaseDeg;

  /// Open-shutter fraction of a frame: [shutterAngleDeg] `/ 360.0`.
  double get shutterDutyCycle =>
      canonicalDouble(shutterAngleDeg / 360.0, 'shutterDutyCycle');

  /// Exposure duration in seconds:
  /// `([shutterAngleDeg] / 360.0) / [referenceFps]`.
  ///
  /// Identically `0.0` when the shutter is closed.
  double get exposureSeconds =>
      canonicalDouble(shutterDutyCycle / referenceFps, 'exposureSeconds');

  /// Whether the shutter is closed (no motion blur).
  bool get isClosed => shutterAngleDeg == 0.0;

  /// Deterministic, normalized motion-blur intensity in `[0.0, 1.0]`.
  ///
  /// Combines [shutterDutyCycle] / [exposureSeconds] with the
  /// instantaneous linear and angular speeds. Returns `0.0` when the
  /// shutter is closed, when [intensityScale] is `0.0`, or when the
  /// camera is stationary. Intensity grows monotonically with shutter
  /// angle and with speed, and is safely clamped into `[0.0, 1.0]`.
  ///
  /// [sampleCount] is a reconstruction quality parameter and does not
  /// change this scalar (so shutter-angle monotonicity stays clean);
  /// it is still recorded on every evaluation snapshot.
  double intensityFor({
    required double linearSpeedUnitsPerSec,
    required double angularSpeedDegPerSec,
  }) {
    final linear = canonicalDouble(
      linearSpeedUnitsPerSec,
      'linearSpeedUnitsPerSec',
    );
    final angular = canonicalDouble(
      angularSpeedDegPerSec,
      'angularSpeedDegPerSec',
    );
    if (isClosed || intensityScale == 0.0) {
      return 0.0;
    }
    final absLinear = linear.abs();
    final absAngular = angular.abs();
    if (absLinear == 0.0 && absAngular == 0.0) {
      return 0.0;
    }
    final exposure = exposureSeconds;
    final linearBlur = absLinear * exposure / referenceLinearBlurUnits;
    final angularBlur = absAngular * exposure / referenceAngularBlurDeg;
    final raw = _hypot(linearBlur, angularBlur) * intensityScale;
    return clampRange(raw, 'motionBlurIntensity', 0.0, 1.0);
  }

  /// Returns a copy with the provided fields replaced (then re-validated).
  MotionBlurShutterSpec copyWith({
    double? shutterAngleDeg,
    int? sampleCount,
    double? referenceFps,
    double? intensityScale,
    double? phaseDeg,
  }) {
    return MotionBlurShutterSpec(
      shutterAngleDeg: shutterAngleDeg ?? this.shutterAngleDeg,
      sampleCount: sampleCount ?? this.sampleCount,
      referenceFps: referenceFps ?? this.referenceFps,
      intensityScale: intensityScale ?? this.intensityScale,
      phaseDeg: phaseDeg ?? this.phaseDeg,
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'intensityScale': intensityScale,
    'phaseDeg': phaseDeg,
    'referenceFps': referenceFps,
    'sampleCount': sampleCount,
    'shutterAngleDeg': shutterAngleDeg,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned shutter object.
  factory MotionBlurShutterSpec.fromJson(Object? json) {
    final map = requireObject(json, 'shutter');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'Unsupported shutter version: $version',
      );
    }
    return MotionBlurShutterSpec(
      shutterAngleDeg: requireFinite(
        requireField(map, 'shutterAngleDeg'),
        'shutterAngleDeg',
      ),
      sampleCount: requireInt(requireField(map, 'sampleCount'), 'sampleCount'),
      referenceFps: requireFinite(
        requireField(map, 'referenceFps'),
        'referenceFps',
      ),
      intensityScale: requireFinite(
        requireField(map, 'intensityScale'),
        'intensityScale',
      ),
      phaseDeg: requireFinite(requireField(map, 'phaseDeg'), 'phaseDeg'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MotionBlurShutterSpec &&
      other.shutterAngleDeg == shutterAngleDeg &&
      other.sampleCount == sampleCount &&
      other.referenceFps == referenceFps &&
      other.intensityScale == intensityScale &&
      other.phaseDeg == phaseDeg;

  @override
  int get hashCode => Object.hash(
    shutterAngleDeg,
    sampleCount,
    referenceFps,
    intensityScale,
    phaseDeg,
  );

  @override
  String toString() =>
      'MotionBlurShutterSpec(angle=$shutterAngleDeg, '
      'samples=$sampleCount, fps=$referenceFps, '
      'scale=$intensityScale, phase=$phaseDeg)';
}

/// Finite hypotenuse \(\sqrt{a^{2} + b^{2}}\) with `-0.0` folded.
double _hypot(double a, double b) {
  final absA = a.abs();
  final absB = b.abs();
  if (absA == 0.0 && absB == 0.0) {
    return 0.0;
  }
  return canonicalDouble(math.sqrt(absA * absA + absB * absB), 'hypot');
}
