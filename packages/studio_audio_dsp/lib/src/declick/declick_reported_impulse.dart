/// A reported, never-forged impulse point on a compiled plan.
/// Web-safe: no dart:io.
library;

import 'declick_units.dart';

/// Echo of a caller-supplied impulse point, plus the scope /
/// inspection window the planner applied around it. [timeSec] is
/// always the time the caller provided; the planner never invents
/// a detection timestamp.
final class DeclickReportedImpulse {
  DeclickReportedImpulse({
    required this.id,
    required double timeSec,
    double? measuredPeak,
    required double scopeStartSec,
    required double scopeEndSec,
    required this.clamped,
  }) : timeSec = canonicalizeDeclickDouble(timeSec),
       measuredPeak = measuredPeak == null
           ? null
           : canonicalizeDeclickDouble(measuredPeak),
       scopeStartSec = canonicalizeDeclickDouble(scopeStartSec),
       scopeEndSec = canonicalizeDeclickDouble(scopeEndSec) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'timeSec',
    'measuredPeak',
    'scopeStartSec',
    'scopeEndSec',
    'clamped',
  ];

  final String id;
  final double timeSec;
  final double? measuredPeak;
  final double scopeStartSec;
  final double scopeEndSec;
  final bool clamped;

  void _validate() {
    requireNonEmpty(id, 'id');
    requireInRange(timeSec, 'timeSec', declickTimeMin, declickTimeMax);
    requireInRange(
      scopeStartSec,
      'scopeStartSec',
      declickTimeMin,
      declickTimeMax,
    );
    requireInRange(scopeEndSec, 'scopeEndSec', declickTimeMin, declickTimeMax);
    if (scopeEndSec - scopeStartSec <= declickEpsilon) {
      throw ArgumentError.value(
        scopeEndSec,
        'scopeEndSec',
        'must be > scopeStartSec',
      );
    }
    if (timeSec + declickEpsilon < scopeStartSec ||
        timeSec - declickEpsilon > scopeEndSec) {
      throw ArgumentError.value(
        timeSec,
        'timeSec',
        'must lie inside the scope window',
      );
    }
    final peak = measuredPeak;
    if (peak != null) {
      requireInRange(
        peak,
        'measuredPeak',
        declickPeakAbsMin,
        declickPeakAbsMax,
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'timeSec': timeSec,
    'measuredPeak': measuredPeak,
    'scopeStartSec': scopeStartSec,
    'scopeEndSec': scopeEndSec,
    'clamped': clamped,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickReportedImpulse fromJson(Map<String, Object?> json) {
    return DeclickReportedImpulse(
      id: requireJsonStringArg(json, 'id'),
      timeSec: requireJsonFiniteArg(json, 'timeSec'),
      measuredPeak: optionalJsonFiniteArg(json, 'measuredPeak'),
      scopeStartSec: requireJsonFiniteArg(json, 'scopeStartSec'),
      scopeEndSec: requireJsonFiniteArg(json, 'scopeEndSec'),
      clamped: requireJsonBoolArg(json, 'clamped'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DeclickReportedImpulse &&
        other.id == id &&
        other.timeSec == timeSec &&
        other.measuredPeak == measuredPeak &&
        other.scopeStartSec == scopeStartSec &&
        other.scopeEndSec == scopeEndSec &&
        other.clamped == clamped;
  }

  @override
  int get hashCode => Object.hash(
    id,
    timeSec,
    measuredPeak,
    scopeStartSec,
    scopeEndSec,
    clamped,
  );
}
