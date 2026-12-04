/// Compiled limiter-repair (adeclip) plan. Web-safe: no dart:io.
library;

import 'adeclip_filter.dart';
import 'adeclip_input.dart';
import 'adeclip_preset.dart';
import 'adeclip_preset_id.dart';
import 'adeclip_units.dart';
import 'adeclip_warning.dart';

/// Input, delivery preset, warnings, and the deterministic FFmpeg
/// `-filter_complex` graph produced by [AdeclipPlanner].
final class AdeclipPlan {
  AdeclipPlan({
    required this.preset,
    required this.input,
    required List<AdeclipWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
  }) : warnings = List<AdeclipWarning>.unmodifiable(warnings),
       expectedOutputDurationSec = canonicalizeAdeclipDouble(
         expectedOutputDurationSec,
       ) {
    requireInRange(
      this.expectedOutputDurationSec,
      'expectedOutputDurationSec',
      adeclipEpsilon,
      adeclipTimeMax,
    );
    if (!nearlyEqual(this.expectedOutputDurationSec, input.durationSec)) {
      throw ArgumentError.value(
        expectedOutputDurationSec,
        'expectedOutputDurationSec',
        'must equal the input duration; adeclip does not change length',
      );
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
    'warnings',
    'filter',
  ];

  final AdeclipPreset preset;
  final AdeclipInput input;
  final List<AdeclipWarning> warnings;
  final AdeclipFilterSpec filter;
  final double expectedOutputDurationSec;

  AdeclipPresetId get presetId => preset.id;

  /// True when the compiled graph applies `adeclip`.
  bool get appliesRepair => filter.usesAdeclip && !preset.reportsOnly;

  /// True when the catalogued report-only preset was used.
  bool get isReportOnly => preset.reportsOnly;

  /// Always true for this path: repair covers the whole bed and no
  /// clip-detection timestamps are invented.
  bool get isFullSegment => true;

  double get durationToleranceSec => preset.durationToleranceSec;

  /// Complete `-filter_complex` script, or empty for report-only.
  String get filterGraph => filter.filterGraph;

  /// Output pad to pass to `ffmpeg -map` when [usesFilterComplex].
  String get outputLabel => filter.outputLabel;

  bool get usesFilterComplex => filter.usesFilterComplex;

  bool get usesAdeclip => filter.usesAdeclip;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesRepair': appliesRepair,
    'isReportOnly': isReportOnly,
    'isFullSegment': isFullSegment,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AdeclipPlan fromJson(Map<String, Object?> json) {
    final preset = AdeclipPreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final plan = AdeclipPlan(
      preset: preset,
      input: AdeclipInput.fromJson(requireJsonMapArg(json, 'input')),
      warnings: mapJsonObjectList(json, 'warnings', AdeclipWarning.fromJson),
      filter: AdeclipFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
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
    if (other is! AdeclipPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.filter != filter ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.warnings.length != warnings.length) {
      return false;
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
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
  );
}
