/// Compiled generic A/V delay plan. Web-safe: no dart:io.
library;

import 'av_delay_error.dart';
import 'av_delay_filter.dart';
import 'av_delay_input.dart';
import 'av_delay_preset.dart';
import 'av_delay_preset_id.dart';
import 'av_delay_units.dart';
import 'av_delay_warning.dart';

/// Input, delivery preset, applied delays, optional structured
/// error, warnings, and the deterministic FFmpeg `-filter_complex`
/// graph produced by [AvDelayPlanner].
///
/// This plan never invents a detected A/V offset timestamp. It only
/// records delays the caller (or catalogued preset) already provided.
final class AvDelayPlan {
  AvDelayPlan({
    required this.preset,
    required this.input,
    required List<double> requestedDelaysMs,
    required List<double> appliedDelaysMs,
    required this.usesAll,
    required List<AvDelayWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : requestedDelaysMs = List<double>.unmodifiable(
         requestedDelaysMs.map(canonicalizeAvDelayDouble),
       ),
       appliedDelaysMs = List<double>.unmodifiable(
         appliedDelaysMs.map(canonicalizeAvDelayDouble),
       ),
       warnings = List<AvDelayWarning>.unmodifiable(warnings),
       expectedOutputDurationSec = canonicalizeAvDelayDouble(
         expectedOutputDurationSec,
       ) {
    if (this.requestedDelaysMs.isEmpty) {
      throw ArgumentError.value(
        requestedDelaysMs,
        'requestedDelaysMs',
        'must not be empty',
      );
    }
    requireInRange(
      this.expectedOutputDurationSec,
      'expectedOutputDurationSec',
      avDelayTimeEpsilon,
      avDelayTimeMax + (avDelayMsMax / 1000.0) + 1.0,
    );
    if (error != null && filter.filterGraph.isNotEmpty) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when a structured error is present',
      );
    }
    if (error == null &&
        filter.filterGraph.isNotEmpty &&
        this.appliedDelaysMs.every((delay) => nearlyEqualMs(delay, 0))) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when every applied delay is zero',
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesDelay',
    'isReportOnly',
    'hasError',
    'errorCode',
    'requestedDelaysMs',
    'appliedDelaysMs',
    'appliedMaxDelayMs',
    'usesAll',
    'expectedOutputDurationSec',
    'warnings',
    'error',
    'filter',
  ];

  final AvDelayPreset preset;
  final AvDelayInput input;
  final List<double> requestedDelaysMs;
  final List<double> appliedDelaysMs;
  final bool usesAll;
  final List<AvDelayWarning> warnings;
  final AvDelayFilterSpec filter;
  final double expectedOutputDurationSec;
  final AvDelayError? error;

  AvDelayPresetId get presetId => preset.id;

  /// True when the compiled graph applies `adelay`.
  bool get appliesDelay =>
      filter.usesAdelay && !preset.reportsOnly && error == null;

  /// True when the catalogued report-only preset was used.
  bool get isReportOnly => preset.reportsOnly;

  /// True when a structured planner error is attached.
  bool get hasError => error != null;

  /// Stable error code, or null when the plan is ok / report-only /
  /// all-zero.
  String? get errorCode => error?.code;

  /// Maximum applied delay in milliseconds (0 when nothing is applied).
  double get appliedMaxDelayMs {
    if (appliedDelaysMs.isEmpty) return 0.0;
    var maxDelay = appliedDelaysMs.first;
    for (final delay in appliedDelaysMs.skip(1)) {
      if (delay > maxDelay) maxDelay = delay;
    }
    return maxDelay;
  }

  double get shiftToleranceSec => preset.shiftToleranceSec;

  /// Complete `-filter_complex` script, or empty for report-only /
  /// all-zero / negative-delay.
  String get filterGraph => filter.filterGraph;

  /// Output pad to pass to `ffmpeg -map` when [usesFilterComplex].
  String get outputLabel => filter.outputLabel;

  bool get usesFilterComplex => filter.usesFilterComplex;

  bool get usesAdelay => filter.usesAdelay;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesDelay': appliesDelay,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'requestedDelaysMs': requestedDelaysMs,
    'appliedDelaysMs': appliedDelaysMs,
    'appliedMaxDelayMs': appliedMaxDelayMs,
    'usesAll': usesAll,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AvDelayPlan fromJson(Map<String, Object?> json) {
    final preset = AvDelayPreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final errorJson = json['error'];
    final requested = optionalJsonFiniteListArg(json, 'requestedDelaysMs');
    final applied = optionalJsonFiniteListArg(json, 'appliedDelaysMs');
    if (requested == null || applied == null) {
      throw ArgumentError.value(
        json,
        'requestedDelaysMs/appliedDelaysMs',
        'must be present as finite-number lists',
      );
    }
    final plan = AvDelayPlan(
      preset: preset,
      input: AvDelayInput.fromJson(requireJsonMapArg(json, 'input')),
      requestedDelaysMs: requested,
      appliedDelaysMs: applied,
      usesAll: requireJsonBoolArg(json, 'usesAll'),
      warnings: mapJsonObjectList(json, 'warnings', AvDelayWarning.fromJson),
      filter: AvDelayFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : AvDelayError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesDelay = requireJsonBoolArg(json, 'appliesDelay');
    if (appliesDelay != plan.appliesDelay) {
      throw ArgumentError.value(
        appliesDelay,
        'appliesDelay',
        'must match computed value ${plan.appliesDelay}',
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
    final appliedMax = requireJsonFiniteArg(json, 'appliedMaxDelayMs');
    if (!nearlyEqualMs(appliedMax, plan.appliedMaxDelayMs)) {
      throw ArgumentError.value(
        appliedMax,
        'appliedMaxDelayMs',
        'must match computed value ${plan.appliedMaxDelayMs}',
      );
    }
    return plan;
  }

  @override
  bool operator ==(Object other) {
    if (other is! AvDelayPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.usesAll != usesAll ||
        other.filter != filter ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.error != error ||
        other.warnings.length != warnings.length ||
        other.requestedDelaysMs.length != requestedDelaysMs.length ||
        other.appliedDelaysMs.length != appliedDelaysMs.length) {
      return false;
    }
    for (var i = 0; i < warnings.length; i++) {
      if (other.warnings[i] != warnings[i]) return false;
    }
    for (var i = 0; i < requestedDelaysMs.length; i++) {
      if (other.requestedDelaysMs[i] != requestedDelaysMs[i]) return false;
    }
    for (var i = 0; i < appliedDelaysMs.length; i++) {
      if (other.appliedDelaysMs[i] != appliedDelaysMs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    preset,
    input,
    Object.hashAll(requestedDelaysMs),
    Object.hashAll(appliedDelaysMs),
    usesAll,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
