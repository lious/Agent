/// One planned retimed cue (or the whole-segment window).
/// Web-safe: no dart:io.
library;

import 'dub_conform_units.dart';

/// Per-segment rate decision, remainder, optional pad, compiled
/// `atempo` factors, and planned landing points.
final class DubConformSegmentPlan {
  DubConformSegmentPlan({
    required this.id,
    required double sourceDurationSec,
    required double targetDurationSec,
    required double requiredRate,
    required double appliedRate,
    required this.rateClamped,
    required double expectedOutputDurationSec,
    required double remainderSec,
    required double padSec,
    required List<double> atempoFactors,
    double? sourceStartSec,
    double? sourceEndSec,
    double? targetStartSec,
    double? targetEndSec,
    double? plannedStartSec,
    double? plannedEndSec,
  }) : sourceDurationSec = canonicalizeDubConformDouble(sourceDurationSec),
       targetDurationSec = canonicalizeDubConformDouble(targetDurationSec),
       requiredRate = canonicalizeDubConformDouble(requiredRate),
       appliedRate = canonicalizeDubConformDouble(appliedRate),
       expectedOutputDurationSec = canonicalizeDubConformDouble(
         expectedOutputDurationSec,
       ),
       remainderSec = canonicalizeDubConformDouble(remainderSec),
       padSec = canonicalizeDubConformDouble(padSec),
       atempoFactors = List<double>.unmodifiable([
         for (final factor in atempoFactors)
           canonicalizeDubConformDouble(factor),
       ]),
       sourceStartSec = _canonicalOptional(sourceStartSec, 'sourceStartSec'),
       sourceEndSec = _canonicalOptional(sourceEndSec, 'sourceEndSec'),
       targetStartSec = _canonicalOptional(targetStartSec, 'targetStartSec'),
       targetEndSec = _canonicalOptional(targetEndSec, 'targetEndSec'),
       plannedStartSec = _canonicalOptional(plannedStartSec, 'plannedStartSec'),
       plannedEndSec = _canonicalOptional(plannedEndSec, 'plannedEndSec') {
    requireNonEmpty(id, 'id');
    requireFinite(this.sourceDurationSec, 'sourceDurationSec');
    requireFinite(this.targetDurationSec, 'targetDurationSec');
    requireFinite(this.requiredRate, 'requiredRate');
    requireFinite(this.appliedRate, 'appliedRate');
    requireFinite(this.expectedOutputDurationSec, 'expectedOutputDurationSec');
    requireFinite(this.remainderSec, 'remainderSec');
    requireFinite(this.padSec, 'padSec');
    if (this.padSec < 0) {
      throw ArgumentError.value(padSec, 'padSec', 'must be >= 0');
    }
  }

  static const jsonKeys = <String>[
    'id',
    'sourceDurationSec',
    'targetDurationSec',
    'requiredRate',
    'appliedRate',
    'rateClamped',
    'expectedOutputDurationSec',
    'remainderSec',
    'padSec',
    'atempoFactors',
    'sourceStartSec',
    'sourceEndSec',
    'targetStartSec',
    'targetEndSec',
    'plannedStartSec',
    'plannedEndSec',
  ];

  /// Cue id, or `whole` for a single-window plan.
  final String id;
  final double sourceDurationSec;
  final double targetDurationSec;
  final double requiredRate;
  final double appliedRate;
  final bool rateClamped;
  final double expectedOutputDurationSec;

  /// `expectedOutputDurationSec - targetDurationSec`. Positive means
  /// the retimed VO overruns the window and was not cropped.
  final double remainderSec;

  /// Silence inserted immediately before this segment in the compiled
  /// graph so a later (or this) landing can stay on its target end
  /// when the VO is still short after clamping. Never used to hide a
  /// crop of dialogue.
  final double padSec;
  final List<double> atempoFactors;
  final double? sourceStartSec;
  final double? sourceEndSec;
  final double? targetStartSec;
  final double? targetEndSec;
  final double? plannedStartSec;
  final double? plannedEndSec;

  static double? _canonicalOptional(double? value, String name) {
    if (value == null) return null;
    requireFinite(value, name);
    return canonicalizeDubConformDouble(value);
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'sourceDurationSec': sourceDurationSec,
    'targetDurationSec': targetDurationSec,
    'requiredRate': requiredRate,
    'appliedRate': appliedRate,
    'rateClamped': rateClamped,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'remainderSec': remainderSec,
    'padSec': padSec,
    'atempoFactors': atempoFactors,
    'sourceStartSec': sourceStartSec,
    'sourceEndSec': sourceEndSec,
    'targetStartSec': targetStartSec,
    'targetEndSec': targetEndSec,
    'plannedStartSec': plannedStartSec,
    'plannedEndSec': plannedEndSec,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DubConformSegmentPlan fromJson(Map<String, Object?> json) {
    return DubConformSegmentPlan(
      id: requireJsonStringArg(json, 'id'),
      sourceDurationSec: requireJsonFiniteArg(json, 'sourceDurationSec'),
      targetDurationSec: requireJsonFiniteArg(json, 'targetDurationSec'),
      requiredRate: requireJsonFiniteArg(json, 'requiredRate'),
      appliedRate: requireJsonFiniteArg(json, 'appliedRate'),
      rateClamped: requireJsonBoolArg(json, 'rateClamped'),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      remainderSec: requireJsonFiniteArg(json, 'remainderSec'),
      padSec: requireJsonFiniteArg(json, 'padSec'),
      atempoFactors: requireJsonDoubleListArg(json, 'atempoFactors'),
      sourceStartSec: optionalJsonFiniteArg(json, 'sourceStartSec'),
      sourceEndSec: optionalJsonFiniteArg(json, 'sourceEndSec'),
      targetStartSec: optionalJsonFiniteArg(json, 'targetStartSec'),
      targetEndSec: optionalJsonFiniteArg(json, 'targetEndSec'),
      plannedStartSec: optionalJsonFiniteArg(json, 'plannedStartSec'),
      plannedEndSec: optionalJsonFiniteArg(json, 'plannedEndSec'),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! DubConformSegmentPlan) return false;
    if (other.id != id ||
        other.sourceDurationSec != sourceDurationSec ||
        other.targetDurationSec != targetDurationSec ||
        other.requiredRate != requiredRate ||
        other.appliedRate != appliedRate ||
        other.rateClamped != rateClamped ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.remainderSec != remainderSec ||
        other.padSec != padSec ||
        other.sourceStartSec != sourceStartSec ||
        other.sourceEndSec != sourceEndSec ||
        other.targetStartSec != targetStartSec ||
        other.targetEndSec != targetEndSec ||
        other.plannedStartSec != plannedStartSec ||
        other.plannedEndSec != plannedEndSec ||
        other.atempoFactors.length != atempoFactors.length) {
      return false;
    }
    for (var i = 0; i < atempoFactors.length; i++) {
      if (other.atempoFactors[i] != atempoFactors[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceDurationSec,
    targetDurationSec,
    requiredRate,
    appliedRate,
    rateClamped,
    expectedOutputDurationSec,
    remainderSec,
    padSec,
    Object.hashAll(atempoFactors),
    sourceStartSec,
    sourceEndSec,
    targetStartSec,
    targetEndSec,
    plannedStartSec,
    plannedEndSec,
  );
}
