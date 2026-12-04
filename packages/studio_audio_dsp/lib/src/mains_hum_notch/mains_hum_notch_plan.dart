/// Compiled standalone mains-hum notch plan. Web-safe: no dart:io.
library;

import 'mains_hum_notch_error.dart';
import 'mains_hum_notch_filter.dart';
import 'mains_hum_notch_input.dart';
import 'mains_hum_notch_preset.dart';
import 'mains_hum_notch_preset_id.dart';
import 'mains_hum_notch_units.dart';
import 'mains_hum_notch_warning.dart';

/// Input, delivery preset, applied fundamental / harmonics /
/// notches, optional structured error, warnings, and the
/// deterministic FFmpeg `-filter_complex` graph produced by
/// [MainsHumNotchPlanner].
///
/// This plan never invents a detected hum timestamp. It only
/// records the fundamental the caller (or catalogued preset)
/// already provided.
final class MainsHumNotchPlan {
  MainsHumNotchPlan({
    required this.preset,
    required this.input,
    required double requestedFundamentalHz,
    required double appliedFundamentalHz,
    required this.requestedIncludeOddHarmonics,
    required this.appliedIncludeOddHarmonics,
    required List<double> appliedNotchFrequencies,
    required double appliedWidth,
    required double appliedMix,
    required List<MainsHumNotchWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : requestedFundamentalHz = canonicalizeIfFinite(requestedFundamentalHz),
       appliedFundamentalHz = canonicalizeIfFinite(appliedFundamentalHz),
       appliedNotchFrequencies = List<double>.unmodifiable([
         for (final frequency in appliedNotchFrequencies)
           canonicalizeIfFinite(frequency),
       ]),
       appliedWidth = canonicalizeIfFinite(appliedWidth),
       appliedMix = canonicalizeIfFinite(appliedMix),
       warnings = List<MainsHumNotchWarning>.unmodifiable(warnings),
       expectedOutputDurationSec = canonicalizeIfFinite(
         expectedOutputDurationSec,
       ) {
    if (error != null && filter.filterGraph.isNotEmpty) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when a structured error is present',
      );
    }
    if (error == null &&
        filter.filterGraph.isNotEmpty &&
        nearlyEqual(this.appliedFundamentalHz, 0)) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when the applied fundamental is zero / unused',
      );
    }
    if (error == null) {
      requireInRange(
        this.expectedOutputDurationSec,
        'expectedOutputDurationSec',
        mainsHumNotchTimeEpsilon,
        mainsHumNotchTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesBandreject',
    'isReportOnly',
    'hasError',
    'errorCode',
    'requestedFundamentalHz',
    'appliedFundamentalHz',
    'requestedIncludeOddHarmonics',
    'appliedIncludeOddHarmonics',
    'appliedNotchFrequencies',
    'appliedWidth',
    'appliedMix',
    'expectedOutputDurationSec',
    'warnings',
    'error',
    'filter',
  ];

  final MainsHumNotchPreset preset;
  final MainsHumNotchInput input;
  final double requestedFundamentalHz;

  /// Applied fundamental in Hertz, or 0 when unused (report-only
  /// or structured error; no `bandreject` is emitted).
  final double appliedFundamentalHz;
  final bool requestedIncludeOddHarmonics;
  final bool appliedIncludeOddHarmonics;

  /// Emitted notch frequencies in Hertz, in ascending order. Empty
  /// when report-only or a structured error produced no graph.
  final List<double> appliedNotchFrequencies;
  final double appliedWidth;
  final double appliedMix;
  final List<MainsHumNotchWarning> warnings;
  final MainsHumNotchFilterSpec filter;
  final double expectedOutputDurationSec;
  final MainsHumNotchError? error;

  MainsHumNotchPresetId get presetId => preset.id;

  /// True when the compiled graph applies `bandreject`.
  bool get appliesBandreject =>
      filter.usesBandreject && !preset.reportsOnly && error == null;

  /// True when the catalogued report-only preset was used.
  bool get isReportOnly => preset.reportsOnly;

  /// True when a structured planner error is attached.
  bool get hasError => error != null;

  /// Stable error code, or null when the plan is ok / report-only.
  String? get errorCode => error?.code;

  /// Complete `-filter_complex` script, or empty for report-only /
  /// structured errors.
  String get filterGraph => filter.filterGraph;

  /// Output pad to pass to `ffmpeg -map` when [usesFilterComplex].
  String get outputLabel => filter.outputLabel;

  bool get usesFilterComplex => filter.usesFilterComplex;

  bool get usesBandreject => filter.usesBandreject;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesBandreject': appliesBandreject,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'requestedFundamentalHz': requestedFundamentalHz,
    'appliedFundamentalHz': appliedFundamentalHz,
    'requestedIncludeOddHarmonics': requestedIncludeOddHarmonics,
    'appliedIncludeOddHarmonics': appliedIncludeOddHarmonics,
    'appliedNotchFrequencies': appliedNotchFrequencies,
    'appliedWidth': appliedWidth,
    'appliedMix': appliedMix,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static MainsHumNotchPlan fromJson(Map<String, Object?> json) {
    final preset = MainsHumNotchPreset.fromJson(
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
    final errorJson = json['error'];
    final plan = MainsHumNotchPlan(
      preset: preset,
      input: MainsHumNotchInput.fromJson(requireJsonMapArg(json, 'input')),
      requestedFundamentalHz: requireJsonFiniteArg(
        json,
        'requestedFundamentalHz',
      ),
      appliedFundamentalHz: requireJsonFiniteArg(json, 'appliedFundamentalHz'),
      requestedIncludeOddHarmonics: requireJsonBoolArg(
        json,
        'requestedIncludeOddHarmonics',
      ),
      appliedIncludeOddHarmonics: requireJsonBoolArg(
        json,
        'appliedIncludeOddHarmonics',
      ),
      appliedNotchFrequencies: requireJsonFiniteDoubleList(
        json,
        'appliedNotchFrequencies',
      ),
      appliedWidth: requireJsonFiniteArg(json, 'appliedWidth'),
      appliedMix: requireJsonFiniteArg(json, 'appliedMix'),
      warnings: mapJsonObjectList(
        json,
        'warnings',
        MainsHumNotchWarning.fromJson,
      ),
      filter: MainsHumNotchFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : MainsHumNotchError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesBandreject = requireJsonBoolArg(json, 'appliesBandreject');
    if (appliesBandreject != plan.appliesBandreject) {
      throw ArgumentError.value(
        appliesBandreject,
        'appliesBandreject',
        'must match computed value ${plan.appliesBandreject}',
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
    final hasError = requireJsonBoolArg(json, 'hasError');
    if (hasError != plan.hasError) {
      throw ArgumentError.value(
        hasError,
        'hasError',
        'must match computed value ${plan.hasError}',
      );
    }
    final errorCode = json['errorCode'];
    if (errorCode != plan.errorCode) {
      throw ArgumentError.value(
        errorCode,
        'errorCode',
        'must match computed value ${plan.errorCode}',
      );
    }
    return plan;
  }

  @override
  bool operator ==(Object other) {
    if (other is! MainsHumNotchPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.requestedFundamentalHz != requestedFundamentalHz ||
        other.appliedFundamentalHz != appliedFundamentalHz ||
        other.requestedIncludeOddHarmonics != requestedIncludeOddHarmonics ||
        other.appliedIncludeOddHarmonics != appliedIncludeOddHarmonics ||
        other.appliedWidth != appliedWidth ||
        other.appliedMix != appliedMix ||
        other.filter != filter ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.error != error ||
        other.warnings.length != warnings.length ||
        other.appliedNotchFrequencies.length !=
            appliedNotchFrequencies.length) {
      return false;
    }
    for (var i = 0; i < warnings.length; i++) {
      if (other.warnings[i] != warnings[i]) return false;
    }
    for (var i = 0; i < appliedNotchFrequencies.length; i++) {
      if (other.appliedNotchFrequencies[i] != appliedNotchFrequencies[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    preset,
    input,
    requestedFundamentalHz,
    appliedFundamentalHz,
    requestedIncludeOddHarmonics,
    appliedIncludeOddHarmonics,
    Object.hashAll(appliedNotchFrequencies),
    appliedWidth,
    appliedMix,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
