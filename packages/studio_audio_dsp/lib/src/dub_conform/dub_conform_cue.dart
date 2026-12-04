/// A caller-provided picture / subtitle cue window with an already
/// measured dub or VO duration. Web-safe: no dart:io.
///
/// The planner never invents word-level timings. A cue is usable
/// only when both a source (measured) duration and a target
/// (picture or subtitle) duration can be resolved from the fields
/// the caller actually supplied.
library;

import 'dub_conform_units.dart';

/// One segmented cue window. Durations may be given directly or as
/// start/end pairs; when both styles are present they must agree.
final class DubConformCue {
  DubConformCue({
    required this.id,
    double? sourceDurationSec,
    double? targetDurationSec,
    double? sourceStartSec,
    double? sourceEndSec,
    double? targetStartSec,
    double? targetEndSec,
  }) : sourceDurationSec = _canonicalOptional(
         sourceDurationSec,
         'sourceDurationSec',
       ),
       targetDurationSec = _canonicalOptional(
         targetDurationSec,
         'targetDurationSec',
       ),
       sourceStartSec = _canonicalOptional(sourceStartSec, 'sourceStartSec'),
       sourceEndSec = _canonicalOptional(sourceEndSec, 'sourceEndSec'),
       targetStartSec = _canonicalOptional(targetStartSec, 'targetStartSec'),
       targetEndSec = _canonicalOptional(targetEndSec, 'targetEndSec') {
    requireNonEmpty(id, 'id');
    _validateRange(
      'sourceDurationSec',
      this.sourceDurationSec,
      exclusiveMin: true,
    );
    _validateRange(
      'targetDurationSec',
      this.targetDurationSec,
      exclusiveMin: true,
    );
    _validateRange('sourceStartSec', this.sourceStartSec);
    _validateRange('sourceEndSec', this.sourceEndSec);
    _validateRange('targetStartSec', this.targetStartSec);
    _validateRange('targetEndSec', this.targetEndSec);
    _validatePair(
      start: this.sourceStartSec,
      end: this.sourceEndSec,
      duration: this.sourceDurationSec,
      startName: 'sourceStartSec',
      endName: 'sourceEndSec',
      durationName: 'sourceDurationSec',
    );
    _validatePair(
      start: this.targetStartSec,
      end: this.targetEndSec,
      duration: this.targetDurationSec,
      startName: 'targetStartSec',
      endName: 'targetEndSec',
      durationName: 'targetDurationSec',
    );
  }

  static const jsonKeys = <String>[
    'id',
    'sourceDurationSec',
    'targetDurationSec',
    'sourceStartSec',
    'sourceEndSec',
    'targetStartSec',
    'targetEndSec',
  ];

  /// Stable caller-supplied identifier. Never inferred.
  final String id;

  /// Already-measured dub/VO duration for this cue, in seconds.
  final double? sourceDurationSec;

  /// Picture or subtitle-window duration for this cue, in seconds.
  final double? targetDurationSec;

  final double? sourceStartSec;
  final double? sourceEndSec;
  final double? targetStartSec;
  final double? targetEndSec;

  /// Resolved measured duration, or null when the caller omitted both
  /// a duration and a complete start/end pair.
  double? get resolvedSourceDurationSec {
    if (sourceDurationSec != null) return sourceDurationSec;
    if (sourceStartSec != null && sourceEndSec != null) {
      return canonicalizeDubConformDouble(sourceEndSec! - sourceStartSec!);
    }
    return null;
  }

  /// Resolved target duration, or null when the caller omitted both
  /// a duration and a complete start/end pair.
  double? get resolvedTargetDurationSec {
    if (targetDurationSec != null) return targetDurationSec;
    if (targetStartSec != null && targetEndSec != null) {
      return canonicalizeDubConformDouble(targetEndSec! - targetStartSec!);
    }
    return null;
  }

  /// Resolved target start, derived from end − duration when needed.
  double? get resolvedTargetStartSec {
    if (targetStartSec != null) return targetStartSec;
    final duration = resolvedTargetDurationSec;
    if (targetEndSec != null && duration != null) {
      return canonicalizeDubConformDouble(targetEndSec! - duration);
    }
    return null;
  }

  /// Resolved target end, derived from start + duration when needed.
  double? get resolvedTargetEndSec {
    if (targetEndSec != null) return targetEndSec;
    final duration = resolvedTargetDurationSec;
    if (targetStartSec != null && duration != null) {
      return canonicalizeDubConformDouble(targetStartSec! + duration);
    }
    return null;
  }

  double? get resolvedSourceStartSec {
    if (sourceStartSec != null) return sourceStartSec;
    final duration = resolvedSourceDurationSec;
    if (sourceEndSec != null && duration != null) {
      return canonicalizeDubConformDouble(sourceEndSec! - duration);
    }
    return null;
  }

  double? get resolvedSourceEndSec {
    if (sourceEndSec != null) return sourceEndSec;
    final duration = resolvedSourceDurationSec;
    if (sourceStartSec != null && duration != null) {
      return canonicalizeDubConformDouble(sourceStartSec! + duration);
    }
    return null;
  }

  /// Whether both a measured source duration and a target duration
  /// can be resolved from the supplied fields.
  bool get isComplete =>
      resolvedSourceDurationSec != null && resolvedTargetDurationSec != null;

  static double? _canonicalOptional(double? value, String name) {
    if (value == null) return null;
    requireFinite(value, name);
    return canonicalizeDubConformDouble(value);
  }

  static void _validateRange(
    String name,
    double? value, {
    bool exclusiveMin = false,
  }) {
    if (value == null) return;
    if (exclusiveMin) {
      if (value <= dubConformTimeMin + dubConformEpsilon ||
          value > dubConformTimeMax) {
        throw ArgumentError.value(
          value,
          name,
          'must be in ($dubConformTimeMin, $dubConformTimeMax]',
        );
      }
      return;
    }
    requireInRange(value, name, dubConformTimeMin, dubConformTimeMax);
  }

  static void _validatePair({
    required double? start,
    required double? end,
    required double? duration,
    required String startName,
    required String endName,
    required String durationName,
  }) {
    if (start != null && end != null) {
      final span = end - start;
      if (span <= dubConformEpsilon) {
        throw ArgumentError.value(
          end,
          endName,
          'must be greater than $startName',
        );
      }
      if (duration != null && !nearlyEqual(span, duration)) {
        throw ArgumentError.value(
          duration,
          durationName,
          'must equal $endName - $startName',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'sourceDurationSec': sourceDurationSec,
    'targetDurationSec': targetDurationSec,
    'sourceStartSec': sourceStartSec,
    'sourceEndSec': sourceEndSec,
    'targetStartSec': targetStartSec,
    'targetEndSec': targetEndSec,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DubConformCue fromJson(Map<String, Object?> json) {
    return DubConformCue(
      id: requireJsonStringArg(json, 'id'),
      sourceDurationSec: optionalJsonFiniteArg(json, 'sourceDurationSec'),
      targetDurationSec: optionalJsonFiniteArg(json, 'targetDurationSec'),
      sourceStartSec: optionalJsonFiniteArg(json, 'sourceStartSec'),
      sourceEndSec: optionalJsonFiniteArg(json, 'sourceEndSec'),
      targetStartSec: optionalJsonFiniteArg(json, 'targetStartSec'),
      targetEndSec: optionalJsonFiniteArg(json, 'targetEndSec'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DubConformCue &&
        other.id == id &&
        other.sourceDurationSec == sourceDurationSec &&
        other.targetDurationSec == targetDurationSec &&
        other.sourceStartSec == sourceStartSec &&
        other.sourceEndSec == sourceEndSec &&
        other.targetStartSec == targetStartSec &&
        other.targetEndSec == targetEndSec;
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceDurationSec,
    targetDurationSec,
    sourceStartSec,
    sourceEndSec,
    targetStartSec,
    targetEndSec,
  );
}
