/// Deterministic cubic-bezier evaluation and speed-curve sampling.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:math' as math;

import 'keyframe_easing_preset.dart';
import 'keyframe_exceptions.dart';
import 'keyframe_handle.dart';
import 'keyframe_json.dart';
import 'keyframe_curve_track.dart';
import 'keyframe_point.dart';
import 'keyframe_track_set.dart';

/// One sample of a value curve, used to draw the property graph.
final class KeyframeValueSample {
  /// Creates a finite value sample.
  KeyframeValueSample({
    required int timeUs,
    required double value,
    required double normalizedProgress,
  }) : timeUs = timeUs,
       value = canonicalDouble(value, 'value'),
       normalizedProgress = canonicalDouble(
         normalizedProgress,
         'normalizedProgress',
       ) {
    if (timeUs < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'timeUs must be >= 0, got $timeUs',
      );
    }
  }

  /// Sample time in microseconds.
  final int timeUs;

  /// Evaluated property value at [timeUs].
  final double value;

  /// Sample position in `[0, 1]` along the requested window.
  final double normalizedProgress;

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'normalizedProgress': normalizedProgress,
    'timeUs': timeUs,
    'value': value,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a value sample object.
  factory KeyframeValueSample.fromJson(Object? json) {
    final map = requireObject(json, 'valueSample');
    return KeyframeValueSample(
      timeUs: requireInt(requireField(map, 'timeUs'), 'timeUs'),
      value: requireFinite(requireField(map, 'value'), 'value'),
      normalizedProgress: requireFinite(
        requireField(map, 'normalizedProgress'),
        'normalizedProgress',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeyframeValueSample &&
      other.timeUs == timeUs &&
      other.value == value &&
      other.normalizedProgress == normalizedProgress;

  @override
  int get hashCode => Object.hash(timeUs, value, normalizedProgress);
}

/// One sample of a speed curve, used to draw the velocity graph.
final class KeyframeSpeedSample {
  /// Creates a finite speed sample.
  KeyframeSpeedSample({
    required int timeUs,
    required double value,
    required double speedPerSecond,
    required double normalizedProgress,
  }) : timeUs = timeUs,
       value = canonicalDouble(value, 'value'),
       speedPerSecond = canonicalDouble(speedPerSecond, 'speedPerSecond'),
       normalizedProgress = canonicalDouble(
         normalizedProgress,
         'normalizedProgress',
       ) {
    if (timeUs < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'timeUs must be >= 0, got $timeUs',
      );
    }
  }

  /// Sample time in microseconds.
  final int timeUs;

  /// Evaluated property value at [timeUs].
  final double value;

  /// Instantaneous speed in value units per second.
  final double speedPerSecond;

  /// Sample position in `[0, 1]` along the requested window.
  final double normalizedProgress;

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'normalizedProgress': normalizedProgress,
    'speedPerSecond': speedPerSecond,
    'timeUs': timeUs,
    'value': value,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a speed sample object.
  factory KeyframeSpeedSample.fromJson(Object? json) {
    final map = requireObject(json, 'speedSample');
    return KeyframeSpeedSample(
      timeUs: requireInt(requireField(map, 'timeUs'), 'timeUs'),
      value: requireFinite(requireField(map, 'value'), 'value'),
      speedPerSecond: requireFinite(
        requireField(map, 'speedPerSecond'),
        'speedPerSecond',
      ),
      normalizedProgress: requireFinite(
        requireField(map, 'normalizedProgress'),
        'normalizedProgress',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeyframeSpeedSample &&
      other.timeUs == timeUs &&
      other.value == value &&
      other.speedPerSecond == speedPerSecond &&
      other.normalizedProgress == normalizedProgress;

  @override
  int get hashCode =>
      Object.hash(timeUs, value, speedPerSecond, normalizedProgress);
}

/// A sampled speed or value curve with window metadata, for JSON
/// round-trips of a complete sample sheet.
final class KeyframeCurveSampleSheet {
  /// Canonical schema token written into JSON documents.
  static const schemaId = 'studio.nle_ops.keyframe_sample_sheet.v1';

  /// Creates an immutable sample sheet. [kind] must be `value` or
  /// `speed`.
  KeyframeCurveSampleSheet({
    required this.propertyId,
    required this.kind,
    required this.startUs,
    required this.endUs,
    required List<KeyframeSpeedSample> samples,
  }) : samples = unmodifiableList(samples) {
    if (propertyId.isEmpty) {
      throw const KeyframeCurveException(
        KeyframeErrorCode.emptyIdentifier,
        'propertyId must not be empty',
      );
    }
    if (kind != 'value' && kind != 'speed') {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'Sample sheet kind must be "value" or "speed", got "$kind"',
      );
    }
    if (startUs < 0 || endUs < startUs) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidTimeRange,
        'Sample sheet window must satisfy 0 <= startUs <= endUs, got '
        '[$startUs, $endUs]',
      );
    }
  }

  /// Property id of the sampled track.
  final String propertyId;

  /// `"value"` or `"speed"`.
  final String kind;

  /// Inclusive window start, in microseconds.
  final int startUs;

  /// Inclusive window end, in microseconds.
  final int endUs;

  /// Samples in non-decreasing time order.
  ///
  /// Value sheets still use [KeyframeSpeedSample] with
  /// [KeyframeSpeedSample.speedPerSecond] set to `0.0`.
  final List<KeyframeSpeedSample> samples;

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'endUs': endUs,
    'kind': kind,
    'propertyId': propertyId,
    'samples': [for (final sample in samples) sample.toJson()],
    'schema': schemaId,
    'startUs': startUs,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a sample sheet object.
  factory KeyframeCurveSampleSheet.fromJson(Object? json) {
    final map = requireObject(json, 'sampleSheet');
    final schema = requireString(requireField(map, 'schema'), 'schema');
    if (schema != schemaId) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'Unsupported sample sheet schema: $schema',
      );
    }
    final raw = requireList(requireField(map, 'samples'), 'samples');
    return KeyframeCurveSampleSheet(
      propertyId: requireString(requireField(map, 'propertyId'), 'propertyId'),
      kind: requireString(requireField(map, 'kind'), 'kind'),
      startUs: requireInt(requireField(map, 'startUs'), 'startUs'),
      endUs: requireInt(requireField(map, 'endUs'), 'endUs'),
      samples: [for (final item in raw) KeyframeSpeedSample.fromJson(item)],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeyframeCurveSampleSheet &&
      other.propertyId == propertyId &&
      other.kind == kind &&
      other.startUs == startUs &&
      other.endUs == endUs &&
      listEquals(other.samples, samples);

  @override
  int get hashCode =>
      Object.hash(propertyId, kind, startUs, endUs, Object.hashAll(samples));
}

/// Safeguarded cubic Bezier solver: Newton-Raphson with bisection
/// fallback. Purely deterministic; never divides by zero and never
/// returns a non-finite parameter or value for finite unit inputs.
final class CubicBezierSolver {
  /// Creates a solver. [absoluteTolerance] is the `|x(t) - u|` stop
  /// threshold and [slopeEpsilon] is the `|dx/dt|` floor below which
  /// Newton steps are abandoned.
  const CubicBezierSolver({
    this.absoluteTolerance = 1e-14,
    this.slopeEpsilon = 1e-10,
    this.maxIterations = 64,
  });

  /// Default solver used by [KeyframeCurveEvaluator].
  static const standard = CubicBezierSolver();

  /// Absolute `|x(t) - u|` tolerance. Must be positive and finite.
  final double absoluteTolerance;

  /// `|dx/dt|` floor for a Newton step.
  final double slopeEpsilon;

  /// Combined Newton / bisection iteration budget.
  final int maxIterations;

  /// Solves `x(t) = u` and returns the parameter `t` in `[0, 1]`.
  ///
  /// [u] is clamped to `[0, 1]` after a finiteness check: `u <= 0`
  /// returns `0`, `u >= 1` returns `1`. Handle `x` coordinates are
  /// assumed to already lie in `[0, 1]`, which makes `x(t)` monotone
  /// non-decreasing on the unit interval.
  double parameterAt(
    double u,
    KeyframeHandle outHandle,
    KeyframeHandle inHandle,
  ) {
    final unit = _unit(u, 'u');
    if (unit <= 0.0) {
      return 0.0;
    }
    if (unit >= 1.0) {
      return 1.0;
    }
    final x1 = outHandle.x;
    final x2 = inHandle.x;
    var t = unit;
    var lo = 0.0;
    var hi = 1.0;
    for (var i = 0; i < maxIterations; i++) {
      final x = _axis(t, x1, x2);
      final error = x - unit;
      if (error.abs() <= absoluteTolerance) {
        return t;
      }
      if (error < 0.0) {
        lo = t;
      } else {
        hi = t;
      }
      final dx = _axisDerivative(t, x1, x2);
      final useBisection = dx.abs() < slopeEpsilon || !dx.isFinite;
      var next = useBisection ? double.nan : t - error / dx;
      if (!next.isFinite || next <= lo || next >= hi) {
        next = (lo + hi) * 0.5;
      }
      t = next;
    }
    return t;
  }

  /// Unit-curve value `y` at progress [u], with exact endpoints
  /// (`u <= 0 -> 0`, `u >= 1 -> 1`).
  double evaluate(double u, KeyframeHandle outHandle, KeyframeHandle inHandle) {
    final unit = _unit(u, 'u');
    if (unit <= 0.0) {
      return 0.0;
    }
    if (unit >= 1.0) {
      return 1.0;
    }
    final t = parameterAt(unit, outHandle, inHandle);
    return canonicalDouble(_axis(t, outHandle.y, inHandle.y), 'y');
  }

  /// Unit-curve slope `dy/dx` at progress [u].
  ///
  /// When `|dx/dt|` is below [slopeEpsilon], a centered finite
  /// difference of [evaluate] is used so the result stays finite and
  /// deterministic. Outside `[0, 1]` the slope is `0.0`.
  double slope(double u, KeyframeHandle outHandle, KeyframeHandle inHandle) {
    final unit = _unit(u, 'u');
    if (unit <= 0.0 || unit >= 1.0) {
      // Endpoints of a held or clamped region are reported as 0
      // unless the caller samples the open unit interval. At the
      // exact endpoints of a live segment the evaluator uses a
      // one-sided difference so ease-in-out can still report a
      // finite end tangent.
      if (unit == 0.0 || unit == 1.0) {
        return _endpointSlope(unit, outHandle, inHandle);
      }
      return 0.0;
    }
    return _interiorSlope(unit, outHandle, inHandle);
  }

  double _endpointSlope(
    double unit,
    KeyframeHandle outHandle,
    KeyframeHandle inHandle,
  ) {
    final t = parameterAt(unit, outHandle, inHandle);
    final dx = _axisDerivative(t, outHandle.x, inHandle.x);
    final dy = _axisDerivative(t, outHandle.y, inHandle.y);
    if (dx.abs() >= slopeEpsilon && dx.isFinite) {
      final raw = dy / dx;
      if (raw.isFinite) {
        return canonicalDouble(raw, 'slope');
      }
    }
    return _finiteDifference(unit, outHandle, inHandle);
  }

  double _interiorSlope(
    double unit,
    KeyframeHandle outHandle,
    KeyframeHandle inHandle,
  ) {
    final t = parameterAt(unit, outHandle, inHandle);
    final dx = _axisDerivative(t, outHandle.x, inHandle.x);
    final dy = _axisDerivative(t, outHandle.y, inHandle.y);
    if (dx.abs() >= slopeEpsilon && dx.isFinite) {
      final raw = dy / dx;
      if (raw.isFinite) {
        return canonicalDouble(raw, 'slope');
      }
    }
    return _finiteDifference(unit, outHandle, inHandle);
  }

  double _finiteDifference(
    double unit,
    KeyframeHandle outHandle,
    KeyframeHandle inHandle,
  ) {
    const width = 1e-6;
    final a = math.max(0.0, unit - width);
    final b = math.min(1.0, unit + width);
    final span = b - a;
    if (span <= 0.0) {
      return 0.0;
    }
    final ya = evaluate(a, outHandle, inHandle);
    final yb = evaluate(b, outHandle, inHandle);
    final raw = (yb - ya) / span;
    if (!raw.isFinite) {
      return 0.0;
    }
    return canonicalDouble(raw, 'slope');
  }

  /// Bezier axis `3(1-t)^2 t a + 3(1-t) t^2 b + t^3` (P0=0, P3=1).
  static double _axis(double t, double a, double b) {
    final one = 1.0 - t;
    return (3.0 * one * one * t * a) + (3.0 * one * t * t * b) + (t * t * t);
  }

  /// Derivative of [_axis] with respect to `t`.
  static double _axisDerivative(double t, double a, double b) {
    final one = 1.0 - t;
    return (3.0 * one * one * a) +
        (6.0 * one * t * (b - a)) +
        (3.0 * t * t * (1.0 - b));
  }

  static double _unit(double value, String name) {
    return canonicalDouble(value, name);
  }
}

/// Deterministic evaluator for one or more [KeyframeCurveTrack]s.
final class KeyframeCurveEvaluator {
  /// Creates an evaluator that uses [solver] for cubic segments.
  const KeyframeCurveEvaluator({this.solver = CubicBezierSolver.standard});

  /// Unit-curve solver.
  final CubicBezierSolver solver;

  /// Evaluates [track] at [timeUs].
  ///
  /// An empty track returns [KeyframeCurveTrack.defaultValue]. Times
  /// before the first key clamp to the first value; times after the
  /// last key clamp to the last value. A time that lands exactly on a
  /// key returns that key's value. Interior times use the left key's
  /// easing and handle pair. [KeyframeEasingPreset.hold] keeps the
  /// left value on `[t0, t1)` and jumps at `t1`.
  double evaluateTrack(KeyframeCurveTrack track, int timeUs) {
    if (track.isEmpty) {
      return track.defaultValue;
    }
    final keys = track.keyframes;
    if (timeUs <= keys.first.timeUs) {
      return keys.first.value;
    }
    if (timeUs >= keys.last.timeUs) {
      return keys.last.value;
    }
    final index = _segmentIndex(keys, timeUs);
    final left = keys[index];
    final right = keys[index + 1];
    if (left.easing == KeyframeEasingPreset.hold) {
      // [timeUs] is strictly less than [right.timeUs] here.
      return left.value;
    }
    final duration = right.timeUs - left.timeUs;
    final u = (timeUs - left.timeUs) / duration;
    final y = solver.evaluate(u, left.outHandle, left.inHandle);
    return canonicalDouble(
      left.value + (right.value - left.value) * y,
      'value',
    );
  }

  /// Instantaneous speed of [track] at [timeUs], in value units per
  /// second.
  ///
  /// Outside the first–last key span, or on a hold segment, the speed
  /// is `0.0`. At an interior key the outgoing (right-continuous)
  /// segment is used. A vanishing `dx/dt` is handled by
  /// [CubicBezierSolver.slope] and never produces `NaN` or
  /// `Infinity`.
  double speedPerSecond(KeyframeCurveTrack track, int timeUs) {
    if (track.keyframes.length < 2) {
      return 0.0;
    }
    final keys = track.keyframes;
    if (timeUs < keys.first.timeUs || timeUs >= keys.last.timeUs) {
      return 0.0;
    }
    final index = _segmentIndex(keys, timeUs);
    final left = keys[index];
    final right = keys[index + 1];
    if (left.easing == KeyframeEasingPreset.hold) {
      return 0.0;
    }
    final durationUs = right.timeUs - left.timeUs;
    if (durationUs <= 0) {
      return 0.0;
    }
    final durationSec = durationUs / 1000000.0;
    final delta = right.value - left.value;
    final u = (timeUs - left.timeUs) / durationUs;
    final unitSlope = solver.slope(u, left.outHandle, left.inHandle);
    final raw = unitSlope * (delta / durationSec);
    if (!raw.isFinite) {
      return 0.0;
    }
    return canonicalDouble(raw, 'speedPerSecond');
  }

  /// Evaluates every track in [tracks] at [timeUs].
  ///
  /// The returned map is unmodifiable and ordered by ascending
  /// `propertyId`. Duplicate property ids are rejected.
  Map<String, double> evaluateTracks(
    Iterable<KeyframeCurveTrack> tracks,
    int timeUs,
  ) {
    return evaluateToSnapshot(tracks, timeUs).values;
  }

  /// Like [evaluateTracks] but wraps the result in a snapshot that
  /// can be serialized.
  KeyframeEvaluationSnapshot evaluateToSnapshot(
    Iterable<KeyframeCurveTrack> tracks,
    int timeUs,
  ) {
    final set = tracks is KeyframeTrackSet ? tracks : KeyframeTrackSet(tracks);
    final values = <String, double>{};
    for (final track in set.tracks) {
      values[track.propertyId] = evaluateTrack(track, timeUs);
    }
    return KeyframeEvaluationSnapshot(timeUs: timeUs, values: values);
  }

  /// Samples [track] on `[startUs, endUs]` with [sampleCount] points.
  List<KeyframeValueSample> sampleValueCurve(
    KeyframeCurveTrack track,
    int startUs,
    int endUs,
    int sampleCount,
  ) {
    final times = _sampleTimes(startUs, endUs, sampleCount);
    return [
      for (var i = 0; i < times.length; i++)
        KeyframeValueSample(
          timeUs: times[i],
          value: evaluateTrack(track, times[i]),
          normalizedProgress: _progress(i, sampleCount),
        ),
    ];
  }

  /// Samples value and speed of [track] on `[startUs, endUs]`.
  ///
  /// The returned list has exactly [sampleCount] entries. Timestamps
  /// are non-decreasing, inclusive of both window ends when
  /// [sampleCount] `>= 2`, and always finite.
  List<KeyframeSpeedSample> sampleSpeedCurve(
    KeyframeCurveTrack track,
    int startUs,
    int endUs,
    int sampleCount,
  ) {
    final times = _sampleTimes(startUs, endUs, sampleCount);
    return [
      for (var i = 0; i < times.length; i++)
        KeyframeSpeedSample(
          timeUs: times[i],
          value: evaluateTrack(track, times[i]),
          speedPerSecond: speedPerSecond(track, times[i]),
          normalizedProgress: _progress(i, sampleCount),
        ),
    ];
  }

  /// [sampleValueCurve] wrapped in a serializable sheet.
  KeyframeCurveSampleSheet sampleValueSheet(
    KeyframeCurveTrack track,
    int startUs,
    int endUs,
    int sampleCount,
  ) {
    final samples = sampleValueCurve(track, startUs, endUs, sampleCount);
    return KeyframeCurveSampleSheet(
      propertyId: track.propertyId,
      kind: 'value',
      startUs: startUs,
      endUs: endUs,
      samples: [
        for (final sample in samples)
          KeyframeSpeedSample(
            timeUs: sample.timeUs,
            value: sample.value,
            speedPerSecond: 0.0,
            normalizedProgress: sample.normalizedProgress,
          ),
      ],
    );
  }

  /// [sampleSpeedCurve] wrapped in a serializable sheet.
  KeyframeCurveSampleSheet sampleSpeedSheet(
    KeyframeCurveTrack track,
    int startUs,
    int endUs,
    int sampleCount,
  ) {
    return KeyframeCurveSampleSheet(
      propertyId: track.propertyId,
      kind: 'speed',
      startUs: startUs,
      endUs: endUs,
      samples: sampleSpeedCurve(track, startUs, endUs, sampleCount),
    );
  }

  /// Index `i` such that `keys[i].timeUs <= timeUs < keys[i + 1].timeUs`.
  ///
  /// [timeUs] is assumed to satisfy
  /// `keys.first.timeUs <= timeUs < keys.last.timeUs`.
  static int _segmentIndex(List<KeyframePoint> keys, int timeUs) {
    var lo = 0;
    var hi = keys.length - 2;
    while (lo <= hi) {
      final mid = lo + (hi - lo) ~/ 2;
      if (keys[mid].timeUs <= timeUs && timeUs < keys[mid + 1].timeUs) {
        return mid;
      }
      if (keys[mid].timeUs <= timeUs) {
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return lo.clamp(0, keys.length - 2);
  }

  static List<int> _sampleTimes(int startUs, int endUs, int sampleCount) {
    if (startUs < 0 || endUs < startUs) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidTimeRange,
        'Sample window must satisfy 0 <= startUs <= endUs, got '
        '[$startUs, $endUs]',
      );
    }
    if (sampleCount < 1) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'sampleCount must be >= 1, got $sampleCount',
      );
    }
    if (sampleCount == 1) {
      return [startUs];
    }
    final span = endUs - startUs;
    final times = <int>[];
    for (var i = 0; i < sampleCount; i++) {
      final time = startUs + (span * i / (sampleCount - 1)).round();
      if (times.isNotEmpty && time < times.last) {
        times.add(times.last);
      } else {
        times.add(time);
      }
    }
    return times;
  }

  static double _progress(int index, int sampleCount) {
    if (sampleCount <= 1) {
      return 0.0;
    }
    return canonicalDouble(index / (sampleCount - 1), 'normalizedProgress');
  }
}
