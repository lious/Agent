/// A caller-supplied, already-located impulse point.
/// Web-safe: no dart:io.
library;

import 'declick_units.dart';

/// One already-located click / pop / tick on the source timeline.
/// The planner never invents [timeSec]; it only reports or scopes
/// around points the caller already provided. Optional
/// [measuredPeak] is an already-measured linear peak; the planner
/// will not open media or invent a peak.
final class DeclickImpulsePoint {
  DeclickImpulsePoint({
    required this.id,
    required double timeSec,
    double? measuredPeak,
  }) : timeSec = canonicalizeDeclickDouble(timeSec),
       measuredPeak = measuredPeak == null
           ? null
           : canonicalizeDeclickDouble(measuredPeak) {
    _validate();
  }

  static const jsonKeys = <String>['id', 'timeSec', 'measuredPeak'];

  /// Stable caller-assigned identifier.
  final String id;

  /// Impulse time on the source timeline, in seconds.
  final double timeSec;

  /// Optional already-measured linear peak at [timeSec].
  final double? measuredPeak;

  void _validate() {
    requireNonEmpty(id, 'id');
    requireInRange(timeSec, 'timeSec', declickTimeMin, declickTimeMax);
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
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickImpulsePoint fromJson(Map<String, Object?> json) {
    return DeclickImpulsePoint(
      id: requireJsonStringArg(json, 'id'),
      timeSec: requireJsonFiniteArg(json, 'timeSec'),
      measuredPeak: optionalJsonFiniteArg(json, 'measuredPeak'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DeclickImpulsePoint &&
        other.id == id &&
        other.timeSec == timeSec &&
        other.measuredPeak == measuredPeak;
  }

  @override
  int get hashCode => Object.hash(id, timeSec, measuredPeak);
}
