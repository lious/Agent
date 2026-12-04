/// Planner input: a picture or subtitle target window and an
/// already-measured dub / VO duration, or segmented cue windows.
/// Web-safe: no dart:io.
library;

import 'dub_conform_cue.dart';
import 'dub_conform_units.dart';

/// Whole-segment and/or cue-window measurements supplied by the
/// caller. Optional [minRate] / [maxRate] / [preferLandingPoints]
/// override the chosen preset. The planner never invents timings
/// that are not present on this object.
final class DubConformInput {
  DubConformInput({
    double? targetDurationSec,
    double? measuredDurationSec,
    double? minRate,
    double? maxRate,
    this.preferLandingPoints,
    List<DubConformCue> cues = const <DubConformCue>[],
  }) : targetDurationSec = _canonicalOptional(
         targetDurationSec,
         'targetDurationSec',
       ),
       measuredDurationSec = _canonicalOptional(
         measuredDurationSec,
         'measuredDurationSec',
       ),
       minRate = _canonicalOptional(minRate, 'minRate'),
       maxRate = _canonicalOptional(maxRate, 'maxRate'),
       cues = List<DubConformCue>.unmodifiable(cues) {
    _validate();
  }

  static const jsonKeys = <String>[
    'targetDurationSec',
    'measuredDurationSec',
    'minRate',
    'maxRate',
    'preferLandingPoints',
    'cues',
  ];

  /// Picture or subtitle-window duration, in seconds. Required when
  /// [cues] is empty.
  final double? targetDurationSec;

  /// Already-measured dub / VO duration, in seconds. Required when
  /// [cues] is empty. Never inferred from ASR.
  final double? measuredDurationSec;

  /// Optional inclusive minimum tempo override.
  final double? minRate;

  /// Optional inclusive maximum tempo override.
  final double? maxRate;

  /// Optional landing-point-priority override.
  final bool? preferLandingPoints;

  /// Segmented cue windows already measured by the caller.
  final List<DubConformCue> cues;

  static double? _canonicalOptional(double? value, String name) {
    if (value == null) return null;
    requireFinite(value, name);
    return canonicalizeDubConformDouble(value);
  }

  void _validate() {
    if (targetDurationSec != null) {
      if (targetDurationSec! <= dubConformTimeMin + dubConformEpsilon ||
          targetDurationSec! > dubConformTimeMax) {
        throw ArgumentError.value(
          targetDurationSec,
          'targetDurationSec',
          'must be in ($dubConformTimeMin, $dubConformTimeMax]',
        );
      }
    }
    if (measuredDurationSec != null) {
      if (measuredDurationSec! <= dubConformTimeMin + dubConformEpsilon ||
          measuredDurationSec! > dubConformTimeMax) {
        throw ArgumentError.value(
          measuredDurationSec,
          'measuredDurationSec',
          'must be in ($dubConformTimeMin, $dubConformTimeMax]',
        );
      }
    }
    if (minRate != null) {
      requireInRange(
        minRate!,
        'minRate',
        dubConformRateAbsMin,
        dubConformRateAbsMax,
      );
    }
    if (maxRate != null) {
      requireInRange(
        maxRate!,
        'maxRate',
        dubConformRateAbsMin,
        dubConformRateAbsMax,
      );
    }
    if (minRate != null &&
        maxRate != null &&
        minRate! - maxRate! > dubConformEpsilon) {
      throw ArgumentError.value(minRate, 'minRate', 'must be <= maxRate');
    }
    final seen = <String>{};
    for (final cue in cues) {
      if (!seen.add(cue.id)) {
        throw ArgumentError.value(cue.id, 'cues', 'cue ids must be unique');
      }
    }
  }

  Map<String, Object?> toJson() => {
    'targetDurationSec': targetDurationSec,
    'measuredDurationSec': measuredDurationSec,
    'minRate': minRate,
    'maxRate': maxRate,
    'preferLandingPoints': preferLandingPoints,
    'cues': [for (final cue in cues) cue.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DubConformInput fromJson(Map<String, Object?> json) {
    return DubConformInput(
      targetDurationSec: optionalJsonFiniteArg(json, 'targetDurationSec'),
      measuredDurationSec: optionalJsonFiniteArg(json, 'measuredDurationSec'),
      minRate: optionalJsonFiniteArg(json, 'minRate'),
      maxRate: optionalJsonFiniteArg(json, 'maxRate'),
      preferLandingPoints: optionalJsonBoolArg(json, 'preferLandingPoints'),
      cues: mapJsonObjectList(json, 'cues', DubConformCue.fromJson),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! DubConformInput) return false;
    if (other.targetDurationSec != targetDurationSec ||
        other.measuredDurationSec != measuredDurationSec ||
        other.minRate != minRate ||
        other.maxRate != maxRate ||
        other.preferLandingPoints != preferLandingPoints ||
        other.cues.length != cues.length) {
      return false;
    }
    for (var i = 0; i < cues.length; i++) {
      if (other.cues[i] != cues[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    targetDurationSec,
    measuredDurationSec,
    minRate,
    maxRate,
    preferLandingPoints,
    Object.hashAll(cues),
  );
}
