/// Sample-accurate volume / pan automation envelopes.
///
/// Keyframe times are in seconds (the same unit [GoldenSignals] and
/// the rest of this package use when they talk about duration). Sample
/// queries take an explicit [sampleRate]. Unordered keys are sorted
/// stably by time; keys that share a timestamp collapse to the last
/// one in the input list. Web-safe: no dart:io.
library;

import 'dsp_math.dart';

enum AutomationInterp { linear, hold }

final class AutomationKeyframe {
  const AutomationKeyframe({
    required this.timeSeconds,
    this.gainDb = 0,
    this.pan = 0,
    this.interp = AutomationInterp.linear,
  });

  final double timeSeconds;
  final double gainDb;

  /// Stereo pan in `[-1, +1]`. Values outside that range are clamped
  /// when the envelope is built.
  final double pan;

  /// Interpolation used from this key to the next one. The last key
  /// is always held.
  final AutomationInterp interp;
}

final class VolumePanPoint {
  const VolumePanPoint({
    required this.gainDb,
    required this.gainLinear,
    required this.pan,
  });

  final double gainDb;
  final double gainLinear;
  final double pan;
}

final class VolumePanAutomation {
  VolumePanAutomation(Iterable<AutomationKeyframe> keys)
    : _keys = _normalize(keys);

  final List<AutomationKeyframe> _keys;

  static const _unity = VolumePanPoint(gainDb: 0, gainLinear: 1, pan: 0);

  List<AutomationKeyframe> get keys => List.unmodifiable(_keys);

  static List<AutomationKeyframe> _normalize(
    Iterable<AutomationKeyframe> keys,
  ) {
    final valid = <AutomationKeyframe>[];
    for (final key in keys) {
      if (!key.timeSeconds.isFinite ||
          !key.gainDb.isFinite ||
          !key.pan.isFinite) {
        continue;
      }
      valid.add(
        AutomationKeyframe(
          timeSeconds: key.timeSeconds,
          gainDb: key.gainDb,
          pan: clampDouble(key.pan, -1, 1),
          interp: key.interp,
        ),
      );
    }
    // Stable sort keeps later same-timestamp keys after earlier ones.
    final indexed = [for (var i = 0; i < valid.length; i++) (i, valid[i])];
    indexed.sort((a, b) {
      final byTime = a.$2.timeSeconds.compareTo(b.$2.timeSeconds);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
    final collapsed = <AutomationKeyframe>[];
    for (final item in indexed) {
      if (collapsed.isNotEmpty &&
          collapsed.last.timeSeconds == item.$2.timeSeconds) {
        collapsed[collapsed.length - 1] = item.$2;
      } else {
        collapsed.add(item.$2);
      }
    }
    return collapsed;
  }

  VolumePanPoint evaluate(double timeSeconds) {
    if (_keys.isEmpty || !timeSeconds.isFinite) return _unity;
    if (timeSeconds <= _keys.first.timeSeconds) {
      return _pointOf(_keys.first);
    }
    if (timeSeconds >= _keys.last.timeSeconds) {
      return _pointOf(_keys.last);
    }
    var lo = 0;
    var hi = _keys.length - 1;
    while (lo + 1 < hi) {
      final mid = (lo + hi) >> 1;
      if (_keys[mid].timeSeconds <= timeSeconds) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final a = _keys[lo];
    final b = _keys[hi];
    if (a.interp == AutomationInterp.hold || b.timeSeconds == a.timeSeconds) {
      return _pointOf(a);
    }
    final t = (timeSeconds - a.timeSeconds) / (b.timeSeconds - a.timeSeconds);
    final gainDb = a.gainDb + (b.gainDb - a.gainDb) * t;
    final pan = clampDouble(a.pan + (b.pan - a.pan) * t, -1, 1);
    return VolumePanPoint(
      gainDb: gainDb,
      gainLinear: dbToLinear(gainDb),
      pan: pan,
    );
  }

  double gainDbAt(double timeSeconds) => evaluate(timeSeconds).gainDb;
  double gainLinearAt(double timeSeconds) => evaluate(timeSeconds).gainLinear;
  double panAt(double timeSeconds) => evaluate(timeSeconds).pan;

  VolumePanPoint atSample(
    int index,
    int sampleRate, {
    double originSeconds = 0,
  }) {
    if (sampleRate <= 0) return _unity;
    return evaluate(originSeconds + index / sampleRate);
  }

  static VolumePanPoint _pointOf(AutomationKeyframe key) {
    return VolumePanPoint(
      gainDb: key.gainDb,
      gainLinear: dbToLinear(key.gainDb),
      pan: key.pan,
    );
  }
}
