/// A single speed-ramp keyframe. Web-safe: no dart:io.
library;

import 'retime_json.dart';

/// Minimum allowed playback rate (5% speed).
const double minSpeedRampRate = 0.05;

/// Maximum allowed playback rate (64×).
const double maxSpeedRampRate = 64.0;

/// How speed is interpolated from this point to the next.
///
/// Wire names are the enum names. The default is [linear], which is
/// the interpolation used by the closed-form source↔output integral.
enum SpeedRampInterpolation {
  /// Speed interpolates linearly from this point's rate to the next.
  linear,

  /// Hold this point's rate until the next keyframe, then jump.
  step,

  /// Smoothstep (`3u² − 2u³`) ease-in-out on the speed itself.
  easeInOut;

  String get wireName => name;

  static SpeedRampInterpolation fromWire(String raw) {
    for (final value in SpeedRampInterpolation.values) {
      if (value.wireName == raw) return value;
    }
    throw ArgumentError.value(
      raw,
      'interpolation',
      'unknown SpeedRampInterpolation',
    );
  }

  static SpeedRampInterpolation fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'interpolation', 'must be a string');
    }
    return fromWire(json);
  }
}

/// One keyframe on a [SpeedRampCurve]: a source time and a strictly
/// positive playback rate.
final class SpeedRampPoint {
  SpeedRampPoint({
    required int sourceTimeUs,
    required double speed,
    this.interpolation = SpeedRampInterpolation.linear,
  }) : sourceTimeUs = _validateTime(sourceTimeUs),
       speed = _validateSpeed(speed);

  /// Convenience constructor taking the source time in seconds.
  factory SpeedRampPoint.seconds({
    required double sourceTimeSec,
    required double speed,
    SpeedRampInterpolation interpolation = SpeedRampInterpolation.linear,
  }) {
    requireFinite(sourceTimeSec, 'sourceTimeSec');
    if (sourceTimeSec < 0) {
      throw ArgumentError.value(sourceTimeSec, 'sourceTimeSec', 'must be >= 0');
    }
    return SpeedRampPoint(
      sourceTimeUs: secToUs(sourceTimeSec),
      speed: speed,
      interpolation: interpolation,
    );
  }

  static const jsonKeys = <String>['sourceTimeUs', 'speed', 'interpolation'];

  /// Source time of this keyframe, in microseconds from the clip origin.
  final int sourceTimeUs;

  /// Playback rate at this keyframe. Values in
  /// `[minSpeedRampRate], [maxSpeedRampRate]` (`0.05..64.0`).
  final double speed;

  /// Interpolation used on the open interval ending at the next point.
  final SpeedRampInterpolation interpolation;

  double get sourceTimeSec => usToSec(sourceTimeUs);

  static int _validateTime(int sourceTimeUs) {
    requireNonNegativeInt(sourceTimeUs, 'sourceTimeUs');
    return sourceTimeUs;
  }

  static double _validateSpeed(double speed) {
    requireInRange(speed, 'speed', minSpeedRampRate, maxSpeedRampRate);
    if (speed <= 0) {
      throw ArgumentError.value(speed, 'speed', 'must be > 0');
    }
    return canonicalDouble(speed, 'speed');
  }

  Map<String, Object?> toJson() => {
    'sourceTimeUs': sourceTimeUs,
    'speed': speed,
    'interpolation': interpolation.wireName,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeedRampPoint.fromJson(Map<String, Object?> json) => SpeedRampPoint(
    sourceTimeUs: requireJsonInt(json, 'sourceTimeUs'),
    speed: requireJsonFinite(json, 'speed'),
    interpolation: SpeedRampInterpolation.fromJson(json['interpolation']),
  );

  @override
  bool operator ==(Object other) =>
      other is SpeedRampPoint &&
      other.sourceTimeUs == sourceTimeUs &&
      other.speed == speed &&
      other.interpolation == interpolation;

  @override
  int get hashCode => Object.hash(sourceTimeUs, speed, interpolation);

  @override
  String toString() =>
      'SpeedRampPoint(sourceTimeUs: $sourceTimeUs, speed: $speed, '
      'interpolation: ${interpolation.wireName})';
}
