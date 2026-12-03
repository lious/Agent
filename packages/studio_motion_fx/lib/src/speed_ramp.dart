import 'dart:math' as math;

import 'json_values.dart';
import 'keyframes.dart';

enum SpeedRampPreset { montage, heroTime, bullet, jumpCut, flashIn, flashOut }

/// Time is source *progress*, in seconds, increasing even for reverse playback.
final class SpeedRampPoint {
  SpeedRampPoint(
    this.sourceProgress,
    this.rate, {
    this.easing = EasingPreset.easeInOut,
    this.hold = false,
  }) {
    finite(sourceProgress, 'sourceProgress');
    finite(rate, 'rate');
    if (sourceProgress < 0 || rate < .0001 || rate > 1000) {
      throw ArgumentError(
        'Invalid rate/progress; use explicit freeze segments for zero speed',
      );
    }
  }
  final double sourceProgress, rate;
  final EasingPreset easing;
  final bool hold;
  Map<String, dynamic> toJson() => {
    'progress': sourceProgress,
    'rate': rate,
    'easing': easing.name,
    'hold': hold,
  };
  factory SpeedRampPoint.fromJson(Map<String, dynamic> j) => SpeedRampPoint(
    number(j['progress']),
    number(j['rate']),
    easing: EasingPreset.values.byName(j['easing'] as String),
    hold: j['hold'] as bool,
  );
}

final class FreezeFrameSegment {
  FreezeFrameSegment({required this.sourceTime, required this.duration}) {
    finite(sourceTime, 'sourceTime');
    finite(duration, 'duration');
    if (sourceTime < 0 || duration <= 0) throw ArgumentError('Invalid freeze');
  }
  final double sourceTime, duration;
  Map<String, dynamic> toJson() => {
    'sourceTime': sourceTime,
    'duration': duration,
  };
  factory FreezeFrameSegment.fromJson(Map<String, dynamic> j) =>
      FreezeFrameSegment(
        sourceTime: number(j['sourceTime']),
        duration: number(j['duration']),
      );
}

final class SpeedRampCurve {
  SpeedRampCurve({
    required List<SpeedRampPoint> points,
    this.reverse = false,
    this.preservePitch = false,
    List<FreezeFrameSegment> freezes = const [],
  }) : points = List.unmodifiable(points),
       freezes = List.unmodifiable(freezes) {
    if (points.length < 2 ||
        points.first.sourceProgress != 0 ||
        points.last.sourceProgress <= 0) {
      throw ArgumentError('Curve must span source progress from 0');
    }
    for (var i = 1; i < points.length; i++) {
      if (points[i].sourceProgress <= points[i - 1].sourceProgress) {
        throw ArgumentError('Unsorted speed keys');
      }
    }
    final times = <double>{};
    for (final f in freezes) {
      if (f.sourceTime > sourceDuration || !times.add(f.sourceTime)) {
        throw ArgumentError('Out-of-range or duplicate freeze');
      }
    }
  }
  factory SpeedRampCurve.preset(
    SpeedRampPreset preset, {
    required double sourceDuration,
    bool reverse = false,
    bool preservePitch = false,
  }) {
    final rates = switch (preset) {
      SpeedRampPreset.montage => [1.0, 2.0, .6, 2.0, 1.0],
      SpeedRampPreset.heroTime => [1.0, 1.0, .25, 1.0, 1.0],
      SpeedRampPreset.bullet => [2.0, .2, .2, .2, 2.0],
      SpeedRampPreset.jumpCut => [1.0, 3.0, 1.0, 3.0, 1.0],
      SpeedRampPreset.flashIn => [4.0, 2.0, 1.0, 1.0, 1.0],
      SpeedRampPreset.flashOut => [1.0, 1.0, 1.0, 2.0, 4.0],
    };
    return SpeedRampCurve(
      points: [
        for (var i = 0; i < 5; i++)
          SpeedRampPoint(
            sourceDuration * i / 4,
            rates[i],
            hold: preset == SpeedRampPreset.jumpCut,
          ),
      ],
      reverse: reverse,
      preservePitch: preservePitch,
    );
  }
  final List<SpeedRampPoint> points;
  final List<FreezeFrameSegment> freezes;
  final bool reverse, preservePitch;
  double get sourceDuration => points.last.sourceProgress;

  /// Pitch preservation is a requested render policy, NOT an implemented DSP.
  bool get requiresPitchProcessing => preservePitch;
  bool get performsAudioProcessing => false;
  double _rate(int index, double progress) {
    final a = points[index], b = points[index + 1];
    if (a.hold) return a.rate;
    final x =
        ((progress - a.sourceProgress) / (b.sourceProgress - a.sourceProgress))
            .clamp(0.0, 1.0);
    // Overshoot is bounded to the admitted positive-rate range.
    return (a.rate +
            (b.rate - a.rate) * CubicBezierEasing.preset(a.easing).evaluate(x))
        .clamp(.0001, 1000.0);
  }

  double rateAtProgress(double progress) {
    finite(progress, 'progress');
    if (progress >= sourceDuration) return points.last.rate;
    for (var i = 0; i < points.length - 1; i++) {
      if (progress < points[i + 1].sourceProgress) return _rate(i, progress);
    }
    return points.first.rate;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'points': points.map((p) => p.toJson()).toList(),
    'reverse': reverse,
    'preservePitch': preservePitch,
    'freezes': freezes.map((f) => f.toJson()).toList(),
  };
  factory SpeedRampCurve.fromJson(Map<String, dynamic> j) {
    version(j);
    return SpeedRampCurve(
      points: (j['points'] as List)
          .map((p) => SpeedRampPoint.fromJson(object(p)))
          .toList(),
      reverse: j['reverse'] as bool,
      preservePitch: j['preservePitch'] as bool,
      freezes: (j['freezes'] as List)
          .map((p) => FreezeFrameSegment.fromJson(object(p)))
          .toList(),
    );
  }
}

/// Integrates d(timeline)/d(sourceProgress)=1/rate, separately across keys.
/// Reverse maps progress to duration-progress; a freeze is explicitly many-to-one.
final class TimeRemapEvaluator {
  TimeRemapEvaluator(this.curve);
  final SpeedRampCurve curve;
  double _progress(double source) =>
      curve.reverse ? curve.sourceDuration - source : source;
  List<FreezeFrameSegment> get _freezes => [
    ...curve.freezes,
  ]..sort((a, b) => _progress(a.sourceTime).compareTo(_progress(b.sourceTime)));
  double _integrate(double end) {
    var result = 0.0;
    for (var i = 0; i < curve.points.length - 1; i++) {
      final a = curve.points[i].sourceProgress,
          b = math.min(end, curve.points[i + 1].sourceProgress);
      if (b <= a) break;
      double f(double x) => 1 / curve._rate(i, x);
      double simpson(double l, double r) =>
          (r - l) * (f(l) + 4 * f((l + r) / 2) + f(r)) / 6;
      double adaptive(
        double l,
        double r,
        double whole,
        double tolerance,
        int depth,
      ) {
        final m = (l + r) / 2,
            left = simpson(l, m),
            right = simpson(m, r),
            delta = left + right - whole;
        if (depth == 0 || delta.abs() <= 15 * tolerance) {
          return left + right + delta / 15;
        }
        return adaptive(l, m, left, tolerance / 2, depth - 1) +
            adaptive(m, r, right, tolerance / 2, depth - 1);
      }

      result += adaptive(a, b, simpson(a, b), 1e-9, 32);
    }
    return result;
  }

  double get totalDuration =>
      _integrate(curve.sourceDuration) +
      curve.freezes.fold<double>(0, (sum, f) => sum + f.duration);
  double sourceToTimeline(double sourceTime, {bool afterFreeze = false}) {
    finite(sourceTime, 'sourceTime');
    if (sourceTime < 0 || sourceTime > curve.sourceDuration) {
      throw RangeError('Outside source');
    }
    final p = _progress(sourceTime);
    return _integrate(p) +
        _freezes
            .where(
              (f) =>
                  _progress(f.sourceTime) < p ||
                  (afterFreeze && _progress(f.sourceTime) == p),
            )
            .fold<double>(0, (s, f) => s + f.duration);
  }

  double timelineToSource(double timelineTime) {
    finite(timelineTime, 'timelineTime');
    final time = timelineTime.clamp(0.0, totalDuration);
    var held = 0.0;
    for (final f in _freezes) {
      final start = _integrate(_progress(f.sourceTime)) + held;
      if (time >= start && time <= start + f.duration) return f.sourceTime;
      if (time > start + f.duration) held += f.duration;
    }
    final target = time - held;
    var low = 0.0, high = curve.sourceDuration;
    for (var i = 0; i < 50; i++) {
      final mid = (low + high) / 2;
      if (_integrate(mid) < target) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final p = (low + high) / 2;
    return curve.reverse ? curve.sourceDuration - p : p;
  }

  double sourceVelocity(double timelineTime) {
    finite(timelineTime, 'timelineTime');
    if (timelineTime < 0 || timelineTime > totalDuration) return 0;
    for (final f in _freezes) {
      final start = sourceToTimeline(f.sourceTime);
      if (timelineTime >= start && timelineTime < start + f.duration) return 0;
    }
    final source = timelineToSource(timelineTime);
    return curve.rateAtProgress(_progress(source)) * (curve.reverse ? -1 : 1);
  }
}
