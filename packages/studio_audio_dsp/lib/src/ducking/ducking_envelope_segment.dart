/// Piecewise-linear ducking gain envelope segment. Web-safe: no dart:io.
library;

import 'ducking_units.dart';

/// Envelope phase labels used by [DuckingEnvelopeSegment].
enum DuckingEnvelopePhase {
  idle('idle'),
  attack('attack'),
  hold('hold'),
  release('release');

  const DuckingEnvelopePhase(this.id);

  final String id;

  static DuckingEnvelopePhase fromId(String id) {
    return DuckingEnvelopePhase.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'phase',
        'unknown ducking envelope phase',
      ),
    );
  }
}

/// One continuous linear (in dB) span of a ducking envelope.
///
/// Adjacent segments produced by [SidechainDuckingPlanner] share end
/// and start times and gains so the envelope has no step discontinuity.
final class DuckingEnvelopeSegment {
  DuckingEnvelopeSegment({
    required this.phase,
    required this.startSec,
    required this.endSec,
    required this.startGainDb,
    required this.endGainDb,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'phase',
    'startSec',
    'endSec',
    'startGainDb',
    'endGainDb',
  ];

  final DuckingEnvelopePhase phase;
  final double startSec;
  final double endSec;
  final double startGainDb;
  final double endGainDb;

  double get durationSec => endSec - startSec;

  /// Absolute slope in dB/s; 0 when the segment is shorter than the
  /// time epsilon (should not occur in a planner-built envelope).
  double get slopeDbPerSec {
    if (durationSec <= duckingTimeEpsilonSec) return 0.0;
    return (endGainDb - startGainDb).abs() / durationSec;
  }

  /// Linearly interpolate the dB gain at [timeSec], clamping to the
  /// segment's closed interval.
  double gainDbAt(double timeSec) {
    requireFinite(timeSec, 'timeSec');
    if (timeSec <= startSec) return startGainDb;
    if (timeSec >= endSec) return endGainDb;
    if (durationSec <= duckingTimeEpsilonSec) return endGainDb;
    final t = (timeSec - startSec) / durationSec;
    return startGainDb + (endGainDb - startGainDb) * t;
  }

  void _validate() {
    requireFinite(startSec, 'startSec');
    requireFinite(endSec, 'endSec');
    requireFinite(startGainDb, 'startGainDb');
    requireFinite(endGainDb, 'endGainDb');
    if (startSec < 0) {
      throw ArgumentError.value(startSec, 'startSec', 'must be >= 0');
    }
    if (endSec <= startSec) {
      throw ArgumentError.value(
        endSec,
        'endSec',
        'must be greater than startSec',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'phase': phase.id,
    'startSec': startSec,
    'endSec': endSec,
    'startGainDb': startGainDb,
    'endGainDb': endGainDb,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DuckingEnvelopeSegment fromJson(Map<String, Object?> json) {
    return DuckingEnvelopeSegment(
      phase: DuckingEnvelopePhase.fromId(requireJsonStringArg(json, 'phase')),
      startSec: requireJsonFiniteArg(json, 'startSec'),
      endSec: requireJsonFiniteArg(json, 'endSec'),
      startGainDb: requireJsonFiniteArg(json, 'startGainDb'),
      endGainDb: requireJsonFiniteArg(json, 'endGainDb'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DuckingEnvelopeSegment &&
        other.phase == phase &&
        other.startSec == startSec &&
        other.endSec == endSec &&
        other.startGainDb == startGainDb &&
        other.endGainDb == endGainDb;
  }

  @override
  int get hashCode =>
      Object.hash(phase, startSec, endSec, startGainDb, endGainDb);
}
