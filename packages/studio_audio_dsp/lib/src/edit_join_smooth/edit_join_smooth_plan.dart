/// Compiled editorial edit-join crossfade plan. Web-safe: no dart:io.
library;

import 'edit_join_smooth_filter.dart';
import 'edit_join_smooth_input.dart';
import 'edit_join_smooth_join_plan.dart';
import 'edit_join_smooth_preset.dart';
import 'edit_join_smooth_preset_id.dart';
import 'edit_join_smooth_units.dart';
import 'edit_join_smooth_warning.dart';

/// Input, delivery preset, per-cut decisions, warnings, and the
/// deterministic FFmpeg `-filter_complex` graph produced by
/// [EditJoinSmoothPlanner].
final class EditJoinSmoothPlan {
  EditJoinSmoothPlan({
    required this.preset,
    required this.input,
    required List<EditJoinSmoothJoinPlan> joins,
    required List<EditJoinSmoothWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
  }) : joins = List<EditJoinSmoothJoinPlan>.unmodifiable(joins),
       warnings = List<EditJoinSmoothWarning>.unmodifiable(warnings),
       expectedOutputDurationSec = canonicalizeEditJoinSmoothDouble(
         expectedOutputDurationSec,
       ) {
    if (this.joins.isEmpty) {
      throw ArgumentError.value(joins, 'joins', 'must not be empty');
    }
    requireInRange(
      this.expectedOutputDurationSec,
      'expectedOutputDurationSec',
      editJoinSmoothEpsilon,
      editJoinSmoothTimeMax,
    );
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'canSmooth',
    'isHardCutReport',
    'expectedOutputDurationSec',
    'totalAppliedCrossfadeSec',
    'joins',
    'warnings',
    'filter',
  ];

  final EditJoinSmoothPreset preset;
  final EditJoinSmoothInput input;
  final List<EditJoinSmoothJoinPlan> joins;
  final List<EditJoinSmoothWarning> warnings;
  final EditJoinSmoothFilterSpec filter;
  final double expectedOutputDurationSec;

  EditJoinSmoothPresetId get presetId => preset.id;

  /// True when at least one cut applies a non-zero fade.
  bool get canSmooth => joins.any((join) => join.fadeApplied);

  /// True when the catalogued hard-cut report preset was used.
  bool get isHardCutReport => preset.reportsHardCutOnly;

  double get durationToleranceSec => preset.durationToleranceSec;

  double get totalAppliedCrossfadeSec {
    var total = 0.0;
    for (final join in joins) {
      total += join.appliedCrossfadeSec;
    }
    return canonicalizeEditJoinSmoothDouble(total);
  }

  /// Complete `-filter_complex` script.
  String get filterGraph => filter.filterGraph;

  /// Output pad to pass to `ffmpeg -map`.
  String get outputLabel => filter.outputLabel;

  bool get usesFilterComplex => filter.usesFilterComplex;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'canSmooth': canSmooth,
    'isHardCutReport': isHardCutReport,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'totalAppliedCrossfadeSec': totalAppliedCrossfadeSec,
    'joins': [for (final join in joins) join.toJson()],
    'warnings': [for (final warning in warnings) warning.toJson()],
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothPlan fromJson(Map<String, Object?> json) {
    final preset = EditJoinSmoothPreset.fromJson(
      requireJsonMapArg(json, 'preset'),
    );
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final plan = EditJoinSmoothPlan(
      preset: preset,
      input: EditJoinSmoothInput.fromJson(requireJsonMapArg(json, 'input')),
      joins: mapJsonObjectList(json, 'joins', EditJoinSmoothJoinPlan.fromJson),
      warnings: mapJsonObjectList(
        json,
        'warnings',
        EditJoinSmoothWarning.fromJson,
      ),
      filter: EditJoinSmoothFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
    );
    final canSmooth = requireJsonBoolArg(json, 'canSmooth');
    if (canSmooth != plan.canSmooth) {
      throw ArgumentError.value(
        canSmooth,
        'canSmooth',
        'must match computed value ${plan.canSmooth}',
      );
    }
    final isHard = requireJsonBoolArg(json, 'isHardCutReport');
    if (isHard != plan.isHardCutReport) {
      throw ArgumentError.value(
        isHard,
        'isHardCutReport',
        'must match computed value ${plan.isHardCutReport}',
      );
    }
    final total = requireJsonFiniteArg(json, 'totalAppliedCrossfadeSec');
    if (total != plan.totalAppliedCrossfadeSec) {
      throw ArgumentError.value(
        total,
        'totalAppliedCrossfadeSec',
        'must match computed value ${plan.totalAppliedCrossfadeSec}',
      );
    }
    return plan;
  }

  @override
  bool operator ==(Object other) {
    if (other is! EditJoinSmoothPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.filter != filter ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.joins.length != joins.length ||
        other.warnings.length != warnings.length) {
      return false;
    }
    for (var i = 0; i < joins.length; i++) {
      if (other.joins[i] != joins[i]) return false;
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
    Object.hashAll(joins),
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
  );
}
