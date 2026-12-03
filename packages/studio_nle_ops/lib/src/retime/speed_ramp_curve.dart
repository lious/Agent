/// Monotonic speed-ramp curve with analytic source↔output integrals.
/// Web-safe: no dart:io.
library;

import 'dart:math' as math;

import 'retime_json.dart';
import 'speed_ramp_point.dart';

/// Relative speed difference below which a linear ramp is treated as
/// constant, so `ln(v1/v0)/(v1-v0)` stays numerically stable.
const double _speedEpsilon = 1e-12;

/// A strictly increasing list of [SpeedRampPoint]s that maps source
/// time to output time by integrating `dt = ds / v(s)`.
///
/// Linear ramps use the closed form
/// `Δs · ln(v₁/v₀) / (v₁ − v₀)`, degenerating to `Δs / v₀` when the
/// two rates are equal. Step holds `v₀`. Ease-in-out uses a
/// high-precision adaptive Simpson integral of the smoothstep speed
/// and a strictly monotonic bisection for the inverse.
///
/// Source time `0` is the origin of both timelines. A constant-speed
/// prefix (if the first keyframe is after the origin) and suffix
/// (after the last keyframe) use the first and last rates respectively.
final class SpeedRampCurve {
  SpeedRampCurve({required List<SpeedRampPoint> points})
    : points = unmodifiableList(points) {
    _validatePoints(this.points);
    _outputSecAtPoints = _buildOutputPrefix(this.points);
  }

  /// A single keyframe at the origin: constant [speed] for all time.
  factory SpeedRampCurve.constant(double speed) =>
      SpeedRampCurve(points: [SpeedRampPoint(sourceTimeUs: 0, speed: speed)]);

  static const jsonKeys = <String>['points'];

  /// Ordered keyframes. Always non-empty after construction.
  final List<SpeedRampPoint> points;

  /// Output time (seconds) at each keyframe, plus a leading `0` for
  /// the implicit origin so `_outputSecAtPoints.length == points.length`.
  late final List<double> _outputSecAtPoints;

  static void _validatePoints(List<SpeedRampPoint> points) {
    if (points.isEmpty) {
      throw ArgumentError.value(points, 'points', 'must not be empty');
    }
    var previous = -1;
    for (var i = 0; i < points.length; i++) {
      final time = points[i].sourceTimeUs;
      if (time <= previous) {
        throw ArgumentError.value(
          time,
          'points[$i].sourceTimeUs',
          'must be strictly greater than the previous source time '
              '($previous)',
        );
      }
      previous = time;
    }
  }

  static List<double> _buildOutputPrefix(List<SpeedRampPoint> points) {
    final out = List<double>.filled(points.length, 0);
    // Prefix from 0 to the first keyframe, at the first rate.
    out[0] = _constantIntegral(
      usToSec(points[0].sourceTimeUs),
      points[0].speed,
    );
    for (var i = 0; i < points.length - 1; i++) {
      final deltaS = usToSec(
        points[i + 1].sourceTimeUs - points[i].sourceTimeUs,
      );
      out[i + 1] =
          out[i] +
          _segmentIntegral(
            deltaS,
            points[i].speed,
            points[i + 1].speed,
            points[i].interpolation,
          );
    }
    return List<double>.unmodifiable(out);
  }

  /// `true` when every keyframe has the same rate (constant speed).
  bool get isConstantSpeed {
    final first = points.first.speed;
    for (var i = 1; i < points.length; i++) {
      if ((points[i].speed - first).abs() > _speedEpsilon) return false;
    }
    return true;
  }

  /// The constant rate, or `null` when the curve is not constant.
  double? get constantSpeed => isConstantSpeed ? points.first.speed : null;

  /// Output time in seconds for a source time in seconds.
  double sourceToOutputTime(double sourceTimeSec) =>
      sourceToOutputTimeSec(sourceTimeSec);

  /// Inverse: output time in seconds → source time in seconds.
  double outputToSourceTime(double outputTimeSec) =>
      outputToSourceTimeSec(outputTimeSec);

  double sourceToOutputTimeSec(double sourceTimeSec) {
    requireFinite(sourceTimeSec, 'sourceTimeSec');
    if (sourceTimeSec < 0) {
      throw ArgumentError.value(sourceTimeSec, 'sourceTimeSec', 'must be >= 0');
    }
    if (sourceTimeSec == 0.0) return 0.0;

    final first = points.first;
    if (sourceTimeSec <= first.sourceTimeSec) {
      return _constantIntegral(sourceTimeSec, first.speed);
    }

    for (var i = 0; i < points.length - 1; i++) {
      final left = points[i];
      final right = points[i + 1];
      if (sourceTimeSec <= right.sourceTimeSec) {
        final deltaS = sourceTimeSec - left.sourceTimeSec;
        final span = right.sourceTimeSec - left.sourceTimeSec;
        return _outputSecAtPoints[i] +
            _partialIntegral(
              deltaS,
              span,
              left.speed,
              right.speed,
              left.interpolation,
            );
      }
    }

    final last = points.last;
    final tail = sourceTimeSec - last.sourceTimeSec;
    return _outputSecAtPoints.last + _constantIntegral(tail, last.speed);
  }

  int sourceToOutputTimeUs(int sourceTimeUs) {
    requireNonNegativeInt(sourceTimeUs, 'sourceTimeUs');
    return secToUs(sourceToOutputTimeSec(usToSec(sourceTimeUs)));
  }

  double outputToSourceTimeSec(double outputTimeSec) {
    requireFinite(outputTimeSec, 'outputTimeSec');
    if (outputTimeSec < 0) {
      throw ArgumentError.value(outputTimeSec, 'outputTimeSec', 'must be >= 0');
    }
    if (outputTimeSec == 0.0) return 0.0;

    final firstOut = _outputSecAtPoints.first;
    if (outputTimeSec <= firstOut) {
      return _constantSourceAt(outputTimeSec, points.first.speed);
    }

    for (var i = 0; i < points.length - 1; i++) {
      final rightOut = _outputSecAtPoints[i + 1];
      if (outputTimeSec <= rightOut ||
          (outputTimeSec - rightOut).abs() <= 1e-15) {
        final left = points[i];
        final right = points[i + 1];
        final local = outputTimeSec - _outputSecAtPoints[i];
        final span = right.sourceTimeSec - left.sourceTimeSec;
        return left.sourceTimeSec +
            _partialSourceAt(
              local,
              span,
              left.speed,
              right.speed,
              left.interpolation,
            );
      }
    }

    final last = points.last;
    final tail = outputTimeSec - _outputSecAtPoints.last;
    return last.sourceTimeSec + _constantSourceAt(tail, last.speed);
  }

  int outputToSourceTimeUs(int outputTimeUs) {
    requireNonNegativeInt(outputTimeUs, 'outputTimeUs');
    return secToUs(outputToSourceTimeSec(usToSec(outputTimeUs)));
  }

  /// Total output duration for a source clip of [sourceDurationSec].
  double outputDurationSec(double sourceDurationSec) {
    requireFinite(sourceDurationSec, 'sourceDurationSec');
    if (sourceDurationSec < 0) {
      throw ArgumentError.value(
        sourceDurationSec,
        'sourceDurationSec',
        'must be >= 0',
      );
    }
    return sourceToOutputTimeSec(sourceDurationSec);
  }

  int outputDurationUs(int sourceDurationUs) {
    requireNonNegativeInt(sourceDurationUs, 'sourceDurationUs');
    return sourceToOutputTimeUs(sourceDurationUs);
  }

  /// Average playback rate over `[0, sourceDurationSec]`.
  double averageSpeed(double sourceDurationSec) {
    requireFinite(sourceDurationSec, 'sourceDurationSec');
    if (sourceDurationSec <= 0) {
      throw ArgumentError.value(
        sourceDurationSec,
        'sourceDurationSec',
        'must be > 0',
      );
    }
    final output = outputDurationSec(sourceDurationSec);
    if (output <= 0) {
      throw StateError('output duration must be > 0 for a positive source');
    }
    return canonicalDouble(sourceDurationSec / output, 'averageSpeed');
  }

  Map<String, Object?> toJson() => {
    'points': [for (final point in points) point.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeedRampCurve.fromJson(Map<String, Object?> json) {
    final raw = requireJsonList(json, 'points');
    final parsed = <SpeedRampPoint>[];
    for (var i = 0; i < raw.length; i++) {
      parsed.add(SpeedRampPoint.fromJson(asJsonMap(raw[i], 'points[$i]')));
    }
    return SpeedRampCurve(points: parsed);
  }

  @override
  bool operator ==(Object other) =>
      other is SpeedRampCurve && listEquals(other.points, points);

  @override
  int get hashCode => Object.hashAll(points);
}

double _constantIntegral(double deltaS, double speed) => deltaS / speed;

double _constantSourceAt(double outputDelta, double speed) =>
    outputDelta * speed;

bool _nearlyEqualSpeed(double v0, double v1) =>
    (v1 - v0).abs() <= _speedEpsilon * math.max(v0, v1);

/// Full-segment integral from `v0` to `v1` over [deltaS].
double _segmentIntegral(
  double deltaS,
  double v0,
  double v1,
  SpeedRampInterpolation interpolation,
) {
  if (deltaS == 0.0) return 0.0;
  return switch (interpolation) {
    SpeedRampInterpolation.step => _constantIntegral(deltaS, v0),
    SpeedRampInterpolation.linear => _linearIntegral(deltaS, v0, v1),
    SpeedRampInterpolation.easeInOut => _easeIntegral(deltaS, v0, v1, 1.0),
  };
}

/// Integral from the left keyframe over a prefix of length [deltaS]
/// of a segment whose full span is [span].
double _partialIntegral(
  double deltaS,
  double span,
  double v0,
  double v1,
  SpeedRampInterpolation interpolation,
) {
  if (deltaS <= 0.0) return 0.0;
  if (deltaS >= span) {
    return _segmentIntegral(span, v0, v1, interpolation);
  }
  return switch (interpolation) {
    SpeedRampInterpolation.step => _constantIntegral(deltaS, v0),
    SpeedRampInterpolation.linear => _linearPartialIntegral(
      deltaS,
      span,
      v0,
      v1,
    ),
    SpeedRampInterpolation.easeInOut => _easeIntegral(
      span,
      v0,
      v1,
      deltaS / span,
    ),
  };
}

double _partialSourceAt(
  double outputDelta,
  double span,
  double v0,
  double v1,
  SpeedRampInterpolation interpolation,
) {
  if (outputDelta <= 0.0) return 0.0;
  return switch (interpolation) {
    SpeedRampInterpolation.step => math.min(
      span,
      _constantSourceAt(outputDelta, v0),
    ),
    SpeedRampInterpolation.linear => _linearSourceAt(outputDelta, span, v0, v1),
    SpeedRampInterpolation.easeInOut => _easeSourceAt(
      outputDelta,
      span,
      v0,
      v1,
    ),
  };
}

/// `∫_0^{Δs} ds / (v0 + (v1-v0) s/Δs) = Δs ln(v1/v0) / (v1-v0)`.
double _linearIntegral(double deltaS, double v0, double v1) {
  if (_nearlyEqualSpeed(v0, v1)) {
    return _constantIntegral(deltaS, v0);
  }
  return deltaS * math.log(v1 / v0) / (v1 - v0);
}

/// Integral over a prefix of a linear ramp whose full span is [span].
/// `v(s) = v0 + (v1-v0) s / span`, `t = ln(v(s)/v0) / α`.
double _linearPartialIntegral(
  double deltaS,
  double span,
  double v0,
  double v1,
) {
  if (_nearlyEqualSpeed(v0, v1)) {
    return _constantIntegral(deltaS, v0);
  }
  final alpha = (v1 - v0) / span;
  final vS = v0 + alpha * deltaS;
  return math.log(vS / v0) / alpha;
}

double _linearSourceAt(double outputDelta, double span, double v0, double v1) {
  if (_nearlyEqualSpeed(v0, v1)) {
    return math.min(span, _constantSourceAt(outputDelta, v0));
  }
  final alpha = (v1 - v0) / span;
  // s = v0 (exp(α t) − 1) / α
  final source = v0 * (math.exp(alpha * outputDelta) - 1.0) / alpha;
  if (source <= 0.0) return 0.0;
  if (source >= span) return span;
  return source;
}

double _smoothstep(double u) => u * u * (3.0 - 2.0 * u);

double _easedSpeed(double u, double v0, double v1) =>
    v0 + (v1 - v0) * _smoothstep(u);

/// `Δs ∫_0^{uEnd} du / v(u)` with `v(u) = v0 + (v1-v0) smoothstep(u)`.
double _easeIntegral(double span, double v0, double v1, double uEnd) {
  if (uEnd <= 0.0) return 0.0;
  if (_nearlyEqualSpeed(v0, v1)) {
    return _constantIntegral(span * uEnd.clamp(0.0, 1.0), v0);
  }
  final end = uEnd.clamp(0.0, 1.0);
  return span * _adaptiveSimpson((u) => 1.0 / _easedSpeed(u, v0, v1), 0.0, end);
}

double _easeSourceAt(double outputDelta, double span, double v0, double v1) {
  if (outputDelta <= 0.0) return 0.0;
  if (_nearlyEqualSpeed(v0, v1)) {
    return math.min(span, _constantSourceAt(outputDelta, v0));
  }
  final total = _easeIntegral(span, v0, v1, 1.0);
  if (outputDelta >= total) return span;
  // Strictly monotonic bisection on u ∈ [0, 1].
  var lo = 0.0;
  var hi = 1.0;
  for (var i = 0; i < 80; i++) {
    final mid = 0.5 * (lo + hi);
    final value = _easeIntegral(span, v0, v1, mid);
    if (value < outputDelta) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return span * 0.5 * (lo + hi);
}

double _adaptiveSimpson(
  double Function(double) f,
  double a,
  double b, {
  double eps = 1e-14,
}) {
  double simpson(double left, double right) {
    final mid = 0.5 * (left + right);
    return (right - left) / 6.0 * (f(left) + 4.0 * f(mid) + f(right));
  }

  double recurse(double left, double right, double whole, int depth) {
    final mid = 0.5 * (left + right);
    final leftIntegral = simpson(left, mid);
    final rightIntegral = simpson(mid, right);
    final delta = leftIntegral + rightIntegral - whole;
    if (depth > 40 || delta.abs() <= 15.0 * eps) {
      return leftIntegral + rightIntegral + delta / 15.0;
    }
    return recurse(left, mid, leftIntegral, depth + 1) +
        recurse(mid, right, rightIntegral, depth + 1);
  }

  if (b <= a) return 0.0;
  return recurse(a, b, simpson(a, b), 0);
}
