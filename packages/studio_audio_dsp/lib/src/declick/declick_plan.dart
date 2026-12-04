/// Compiled impulse declick plan. Web-safe: no dart:io.
library;

import 'declick_filter.dart';
import 'declick_input.dart';
import 'declick_preset.dart';
import 'declick_preset_id.dart';
import 'declick_reported_impulse.dart';
import 'declick_scope_window.dart';
import 'declick_units.dart';
import 'declick_warning.dart';

/// Input, delivery preset, reported (never-forged) impulse points,
/// merged scope windows, warnings, and the deterministic FFmpeg
/// `-filter_complex` graph produced by [DeclickPlanner].
final class DeclickPlan {
  DeclickPlan({
    required this.preset,
    required this.input,
    required List<DeclickReportedImpulse> reportedImpulses,
    required List<DeclickScopeWindow> scopeWindows,
    required List<DeclickWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
  }) : reportedImpulses = List<DeclickReportedImpulse>.unmodifiable(
         reportedImpulses,
       ),
       scopeWindows = List<DeclickScopeWindow>.unmodifiable(scopeWindows),
       warnings = List<DeclickWarning>.unmodifiable(warnings),
       expectedOutputDurationSec = canonicalizeDeclickDouble(
         expectedOutputDurationSec,
       ) {
    requireInRange(
      this.expectedOutputDurationSec,
      'expectedOutputDurationSec',
      declickEpsilon,
      declickTimeMax,
    );
    if (!nearlyEqual(this.expectedOutputDurationSec, input.durationSec)) {
      throw ArgumentError.value(
        expectedOutputDurationSec,
        'expectedOutputDurationSec',
        'must equal the input duration; adeclick does not change length',
      );
    }
    if (this.reportedImpulses.length != input.impulsePoints.length) {
      throw ArgumentError.value(
        reportedImpulses,
        'reportedImpulses',
        'must echo every caller-supplied impulse point and no others',
      );
    }
    for (var i = 0; i < this.reportedImpulses.length; i++) {
      final reported = this.reportedImpulses[i];
      final source = input.impulsePoints[i];
      if (reported.id != source.id ||
          !nearlyEqual(reported.timeSec, source.timeSec)) {
        throw ArgumentError.value(
          reported.timeSec,
          'reportedImpulses[$i].timeSec',
          'must equal the caller-supplied time; timestamps are never forged',
        );
      }
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesRepair',
    'isReportOnly',
    'isFullSegment',
    'expectedOutputDurationSec',
    'reportedImpulses',
    'scopeWindows',
    'warnings',
    'filter',
  ];

  final DeclickPreset preset;
  final DeclickInput input;
  final List<DeclickReportedImpulse> reportedImpulses;
  final List<DeclickScopeWindow> scopeWindows;
  final List<DeclickWarning> warnings;
  final DeclickFilterSpec filter;
  final double expectedOutputDurationSec;

  DeclickPresetId get presetId => preset.id;

  /// True when the compiled graph applies `adeclick`.
  bool get appliesRepair => filter.usesAdeclick && !preset.reportsOnly;

  /// True when the catalogued report-only preset was used.
  bool get isReportOnly => preset.reportsOnly;

  /// True when the caller did not supply impulse points, so any
  /// repair covers the whole bed and no detection timestamps were
  /// invented.
  bool get isFullSegment => !input.hasImpulsePoints;

  double get durationToleranceSec => preset.durationToleranceSec;

  /// Complete `-filter_complex` script, or empty for report-only.
  String get filterGraph => filter.filterGraph;

  /// Output pad to pass to `ffmpeg -map` when [usesFilterComplex].
  String get outputLabel => filter.outputLabel;

  bool get usesFilterComplex => filter.usesFilterComplex;

  bool get usesAdeclick => filter.usesAdeclick;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesRepair': appliesRepair,
    'isReportOnly': isReportOnly,
    'isFullSegment': isFullSegment,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'reportedImpulses': [
      for (final impulse in reportedImpulses) impulse.toJson(),
    ],
    'scopeWindows': [for (final window in scopeWindows) window.toJson()],
    'warnings': [for (final warning in warnings) warning.toJson()],
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickPlan fromJson(Map<String, Object?> json) {
    final preset = DeclickPreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final plan = DeclickPlan(
      preset: preset,
      input: DeclickInput.fromJson(requireJsonMapArg(json, 'input')),
      reportedImpulses: mapJsonObjectList(
        json,
        'reportedImpulses',
        DeclickReportedImpulse.fromJson,
      ),
      scopeWindows: mapJsonObjectList(
        json,
        'scopeWindows',
        DeclickScopeWindow.fromJson,
      ),
      warnings: mapJsonObjectList(json, 'warnings', DeclickWarning.fromJson),
      filter: DeclickFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
    );
    final appliesRepair = requireJsonBoolArg(json, 'appliesRepair');
    if (appliesRepair != plan.appliesRepair) {
      throw ArgumentError.value(
        appliesRepair,
        'appliesRepair',
        'must match computed value ${plan.appliesRepair}',
      );
    }
    final isReportOnly = requireJsonBoolArg(json, 'isReportOnly');
    if (isReportOnly != plan.isReportOnly) {
      throw ArgumentError.value(
        isReportOnly,
        'isReportOnly',
        'must match computed value ${plan.isReportOnly}',
      );
    }
    final isFullSegment = requireJsonBoolArg(json, 'isFullSegment');
    if (isFullSegment != plan.isFullSegment) {
      throw ArgumentError.value(
        isFullSegment,
        'isFullSegment',
        'must match computed value ${plan.isFullSegment}',
      );
    }
    return plan;
  }

  @override
  bool operator ==(Object other) {
    if (other is! DeclickPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.filter != filter ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.reportedImpulses.length != reportedImpulses.length ||
        other.scopeWindows.length != scopeWindows.length ||
        other.warnings.length != warnings.length) {
      return false;
    }
    for (var i = 0; i < reportedImpulses.length; i++) {
      if (other.reportedImpulses[i] != reportedImpulses[i]) return false;
    }
    for (var i = 0; i < scopeWindows.length; i++) {
      if (other.scopeWindows[i] != scopeWindows[i]) return false;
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
    Object.hashAll(reportedImpulses),
    Object.hashAll(scopeWindows),
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
  );
}
