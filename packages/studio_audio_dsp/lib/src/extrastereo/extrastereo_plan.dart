/// Compiled standalone stereo-widen plan. Web-safe: no dart:io.
library;

import 'extrastereo_error.dart';
import 'extrastereo_filter.dart';
import 'extrastereo_input.dart';
import 'extrastereo_preset.dart';
import 'extrastereo_preset_id.dart';
import 'extrastereo_units.dart';
import 'extrastereo_warning.dart';

/// Input, delivery preset, applied `m` / `c`, optional
/// structured error, warnings, and the deterministic FFmpeg
/// `-filter_complex` graph produced by [ExtrastereoPlanner].
///
/// This plan never invents a detected widen amount or guesses
/// `m` from a dialogue-cleanup, loudness, or de-emphasis
/// profile. It only records the coefficient the caller (or
/// catalogued preset) already provided.
final class ExtrastereoPlan {
  ExtrastereoPlan({
    required this.preset,
    required this.input,
    this.requestedM,
    this.appliedM,
    this.requestedC,
    this.appliedC,
    required List<ExtrastereoWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : warnings = List<ExtrastereoWarning>.unmodifiable(warnings),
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
        (appliedM == null || appliedC == null)) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when the applied m or c is unused',
      );
    }
    if (error == null) {
      requireInRange(
        this.expectedOutputDurationSec,
        'expectedOutputDurationSec',
        extrastereoTimeEpsilon,
        extrastereoTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesExtrastereo',
    'isReportOnly',
    'hasError',
    'errorCode',
    'requestedM',
    'appliedM',
    'requestedC',
    'appliedC',
    'expectedOutputDurationSec',
    'warnings',
    'error',
    'filter',
  ];

  final ExtrastereoPreset preset;
  final ExtrastereoInput input;

  /// Difference coefficient the caller (or catalogued preset)
  /// requested, before validation. Null when no value was
  /// declared and no preset supplied one.
  final double? requestedM;

  /// Applied difference coefficient, or null when unused
  /// (structured error; no `extrastereo` is emitted). On the
  /// report-only path this is the echoed `m` (declared or
  /// documented default `2.5`).
  final double? appliedM;

  /// Clipping flag the caller (or catalogued preset) requested,
  /// before validation. Null when unused.
  final int? requestedC;

  /// Applied clipping flag, or null when unused. On the
  /// report-only and apply paths this is `1`.
  final int? appliedC;

  final List<ExtrastereoWarning> warnings;
  final ExtrastereoFilterSpec filter;
  final double expectedOutputDurationSec;
  final ExtrastereoError? error;

  ExtrastereoPresetId get presetId => preset.id;

  /// True when the compiled graph applies `extrastereo`.
  bool get appliesExtrastereo =>
      filter.usesExtrastereo && !preset.reportsOnly && error == null;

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

  bool get usesExtrastereo => filter.usesExtrastereo;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesExtrastereo': appliesExtrastereo,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'requestedM': requestedM,
    'appliedM': appliedM,
    'requestedC': requestedC,
    'appliedC': appliedC,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ExtrastereoPlan fromJson(Map<String, Object?> json) {
    final preset = ExtrastereoPreset.fromJson(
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
    final plan = ExtrastereoPlan(
      preset: preset,
      input: ExtrastereoInput.fromJson(requireJsonMapArg(json, 'input')),
      requestedM: optionalJsonFiniteArg(json, 'requestedM'),
      appliedM: optionalJsonFiniteArg(json, 'appliedM'),
      requestedC: optionalJsonIntArg(json, 'requestedC'),
      appliedC: optionalJsonIntArg(json, 'appliedC'),
      warnings: mapJsonObjectList(
        json,
        'warnings',
        ExtrastereoWarning.fromJson,
      ),
      filter: ExtrastereoFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : ExtrastereoError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesExtrastereo = requireJsonBoolArg(json, 'appliesExtrastereo');
    if (appliesExtrastereo != plan.appliesExtrastereo) {
      throw ArgumentError.value(
        appliesExtrastereo,
        'appliesExtrastereo',
        'must match computed value ${plan.appliesExtrastereo}',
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
    if (other is! ExtrastereoPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.requestedM != requestedM ||
        other.appliedM != appliedM ||
        other.requestedC != requestedC ||
        other.appliedC != appliedC ||
        other.filter != filter ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.error != error ||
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
    requestedM,
    appliedM,
    requestedC,
    appliedC,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
