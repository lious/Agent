/// Immutable per-frame camera-motion increment sample.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'stabilization_exceptions.dart';
import 'stabilization_json.dart';

/// One frame of incremental camera motion used as planner input.
///
/// [dx] and [dy] are normalized translations (fractions of frame width
/// and height). [rotationDeg] is a relative rotation in degrees.
/// [scale] is a strictly positive relative scale factor (default
/// `1.0`). [frameIndex] is a non-negative integer; within a trajectory
/// the planner requires strictly increasing indices.
final class CameraMotionFrameSample {
  /// Creates a motion sample after applying the documented guard-rails.
  factory CameraMotionFrameSample({
    required int frameIndex,
    double dx = 0.0,
    double dy = 0.0,
    double rotationDeg = 0.0,
    double scale = 1.0,
  }) {
    requireNonNegativeInt(frameIndex, 'frameIndex');
    final scaleValue = canonicalDouble(scale, 'scale');
    if (scaleValue <= 0.0) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'scale must be > 0, got $scale',
      );
    }
    return CameraMotionFrameSample._(
      frameIndex: frameIndex,
      dx: canonicalDouble(dx, 'dx'),
      dy: canonicalDouble(dy, 'dy'),
      rotationDeg: canonicalDouble(rotationDeg, 'rotationDeg'),
      scale: scaleValue,
    );
  }

  const CameraMotionFrameSample._({
    required this.frameIndex,
    required this.dx,
    required this.dy,
    required this.rotationDeg,
    required this.scale,
  });

  /// Non-negative frame index.
  final int frameIndex;

  /// Normalized horizontal translation increment (frame-width units).
  final double dx;

  /// Normalized vertical translation increment (frame-height units).
  final double dy;

  /// Relative rotation increment, in degrees.
  final double rotationDeg;

  /// Relative scale increment. Always a strictly positive finite number.
  final double scale;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'dx': dx,
    'dy': dy,
    'frameIndex': frameIndex,
    'rotationDeg': rotationDeg,
    'scale': scale,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned motion-sample object.
  factory CameraMotionFrameSample.fromJson(Object? json) {
    final map = requireObject(json, 'sample');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'Unsupported sample version: $version',
      );
    }
    return CameraMotionFrameSample(
      frameIndex: requireInt(requireField(map, 'frameIndex'), 'frameIndex'),
      dx: requireFinite(requireField(map, 'dx'), 'dx'),
      dy: requireFinite(requireField(map, 'dy'), 'dy'),
      rotationDeg: requireFinite(
        requireField(map, 'rotationDeg'),
        'rotationDeg',
      ),
      scale: requireFinite(requireField(map, 'scale'), 'scale'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CameraMotionFrameSample &&
      other.frameIndex == frameIndex &&
      other.dx == dx &&
      other.dy == dy &&
      other.rotationDeg == rotationDeg &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(frameIndex, dx, dy, rotationDeg, scale);

  @override
  String toString() =>
      'CameraMotionFrameSample(i=$frameIndex, d=($dx, $dy), '
      'r=$rotationDeg, s=$scale)';
}
