/// Compiled dub / VO timing-conform plan. Web-safe: no dart:io.
library;

import 'dub_conform_filter.dart';
import 'dub_conform_input.dart';
import 'dub_conform_preset.dart';
import 'dub_conform_preset_id.dart';
import 'dub_conform_segment_plan.dart';
import 'dub_conform_units.dart';
import 'dub_conform_warning.dart';

/// Input measurements, chosen preset, overall and per-segment rates,
/// unapplied remainder, warnings, and the deterministic FFmpeg
/// `atempo` graph produced by [DubConformPlanner].
final class DubConformPlan {
  DubConformPlan({
    required this.preset,
    required this.input,
    required this.canConform,
    required this.rateClamped,
    required double requiredRate,
    required double appliedRate,
    required double measuredDurationSec,
    required double targetDurationSec,
    required double expectedOutputDurationSec,
    required double remainderSec,
    required List<DubConformSegmentPlan> segments,
    required List<DubConformWarning> warnings,
    required this.filter,
  }) : requiredRate = canonicalizeDubConformDouble(requiredRate),
       appliedRate = canonicalizeDubConformDouble(appliedRate),
       measuredDurationSec = canonicalizeDubConformDouble(measuredDurationSec),
       targetDurationSec = canonicalizeDubConformDouble(targetDurationSec),
       expectedOutputDurationSec = canonicalizeDubConformDouble(
         expectedOutputDurationSec,
       ),
       remainderSec = canonicalizeDubConformDouble(remainderSec),
       segments = List<DubConformSegmentPlan>.unmodifiable(segments),
       warnings = List<DubConformWarning>.unmodifiable(warnings) {
    requireFinite(this.requiredRate, 'requiredRate');
    requireFinite(this.appliedRate, 'appliedRate');
    requireFinite(this.measuredDurationSec, 'measuredDurationSec');
    requireFinite(this.targetDurationSec, 'targetDurationSec');
    requireFinite(this.expectedOutputDurationSec, 'expectedOutputDurationSec');
    requireFinite(this.remainderSec, 'remainderSec');
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'canConform',
    'rateClamped',
    'requiredRate',
    'appliedRate',
    'measuredDurationSec',
    'targetDurationSec',
    'expectedOutputDurationSec',
    'remainderSec',
    'segments',
    'warnings',
    'filter',
  ];

  final DubConformPreset preset;
  final DubConformInput input;

  /// False when required durations are missing or a cue is incomplete.
  /// Clamped rates still yield a legal (partial) conform, so they
  /// leave this flag true.
  final bool canConform;
  final bool rateClamped;
  final double requiredRate;
  final double appliedRate;
  final double measuredDurationSec;
  final double targetDurationSec;
  final double expectedOutputDurationSec;

  /// `expectedOutputDurationSec - targetDurationSec`. Positive means
  /// the retimed VO is still longer than the window and was not
  /// cropped.
  final double remainderSec;
  final List<DubConformSegmentPlan> segments;
  final List<DubConformWarning> warnings;
  final DubConformFilterSpec filter;

  DubConformPresetId get presetId => preset.id;

  /// Compiled graph ready for `ffmpeg -af` or `-filter_complex`.
  String get filterGraph => filter.filterGraph;

  bool get usesFilterComplex => filter.usesFilterComplex;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'canConform': canConform,
    'rateClamped': rateClamped,
    'requiredRate': requiredRate,
    'appliedRate': appliedRate,
    'measuredDurationSec': measuredDurationSec,
    'targetDurationSec': targetDurationSec,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'remainderSec': remainderSec,
    'segments': [for (final segment in segments) segment.toJson()],
    'warnings': [for (final warning in warnings) warning.toJson()],
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DubConformPlan fromJson(Map<String, Object?> json) {
    final preset = DubConformPreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    return DubConformPlan(
      preset: preset,
      input: DubConformInput.fromJson(requireJsonMapArg(json, 'input')),
      canConform: requireJsonBoolArg(json, 'canConform'),
      rateClamped: requireJsonBoolArg(json, 'rateClamped'),
      requiredRate: requireJsonFiniteArg(json, 'requiredRate'),
      appliedRate: requireJsonFiniteArg(json, 'appliedRate'),
      measuredDurationSec: requireJsonFiniteArg(json, 'measuredDurationSec'),
      targetDurationSec: requireJsonFiniteArg(json, 'targetDurationSec'),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      remainderSec: requireJsonFiniteArg(json, 'remainderSec'),
      segments: mapJsonObjectList(
        json,
        'segments',
        DubConformSegmentPlan.fromJson,
      ),
      warnings: mapJsonObjectList(json, 'warnings', DubConformWarning.fromJson),
      filter: DubConformFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! DubConformPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.canConform != canConform ||
        other.rateClamped != rateClamped ||
        other.requiredRate != requiredRate ||
        other.appliedRate != appliedRate ||
        other.measuredDurationSec != measuredDurationSec ||
        other.targetDurationSec != targetDurationSec ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.remainderSec != remainderSec ||
        other.filter != filter ||
        other.segments.length != segments.length ||
        other.warnings.length != warnings.length) {
      return false;
    }
    for (var i = 0; i < segments.length; i++) {
      if (other.segments[i] != segments[i]) return false;
    }
    for (var i = 0; i < warnings.length; i++) {
      if (other.warnings[i] != warnings[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    preset,
    input,
    canConform,
    rateClamped,
    requiredRate,
    appliedRate,
    measuredDurationSec,
    targetDurationSec,
    expectedOutputDurationSec,
    remainderSec,
    Object.hashAll(segments),
    Object.hashAll(warnings),
    filter,
  );
}
