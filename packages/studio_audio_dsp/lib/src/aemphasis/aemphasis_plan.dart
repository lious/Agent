/// Compiled standalone de-emphasis plan. Web-safe: no dart:io.
library;

import 'aemphasis_error.dart';
import 'aemphasis_filter.dart';
import 'aemphasis_input.dart';
import 'aemphasis_preset.dart';
import 'aemphasis_preset_id.dart';
import 'aemphasis_units.dart';
import 'aemphasis_warning.dart';

/// Input, delivery preset, applied type / mode, optional
/// structured error, warnings, and the deterministic FFmpeg
/// `-filter_complex` graph produced by [AemphasisPlanner].
///
/// This plan never invents a detected emphasis timestamp or
/// guesses a curve from a dialogue-cleanup or loudness profile.
/// It only records the type and mode the caller (or catalogued
/// preset) already provided.
final class AemphasisPlan {
  AemphasisPlan({
    required this.preset,
    required this.input,
    required this.requestedType,
    required this.appliedType,
    required this.requestedMode,
    required this.appliedMode,
    required List<AemphasisWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : warnings = List<AemphasisWarning>.unmodifiable(warnings),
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
        (appliedType.isEmpty || appliedMode.isEmpty)) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when the applied type or mode is unused',
      );
    }
    if (error == null) {
      requireInRange(
        this.expectedOutputDurationSec,
        'expectedOutputDurationSec',
        aemphasisTimeEpsilon,
        aemphasisTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesAemphasis',
    'isReportOnly',
    'hasError',
    'errorCode',
    'requestedType',
    'appliedType',
    'requestedMode',
    'appliedMode',
    'expectedOutputDurationSec',
    'warnings',
    'error',
    'filter',
  ];

  final AemphasisPreset preset;
  final AemphasisInput input;

  /// Type the caller (or catalogued preset) requested, before
  /// validation.
  final String requestedType;

  /// Applied type, or empty when unused (structured error; no
  /// `aemphasis` is emitted). On the report-only path this is
  /// the echoed type (declared or documented default `cd`).
  final String appliedType;

  /// Mode the caller (or catalogued preset) requested, before
  /// validation.
  final String requestedMode;

  /// Applied mode, or empty when unused (structured error). On
  /// the report-only path this is the echoed mode (declared or
  /// documented default `reproduction`).
  final String appliedMode;

  final List<AemphasisWarning> warnings;
  final AemphasisFilterSpec filter;
  final double expectedOutputDurationSec;
  final AemphasisError? error;

  AemphasisPresetId get presetId => preset.id;

  /// True when the compiled graph applies `aemphasis`.
  bool get appliesAemphasis =>
      filter.usesAemphasis && !preset.reportsOnly && error == null;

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

  bool get usesAemphasis => filter.usesAemphasis;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesAemphasis': appliesAemphasis,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'requestedType': requestedType,
    'appliedType': appliedType,
    'requestedMode': requestedMode,
    'appliedMode': appliedMode,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AemphasisPlan fromJson(Map<String, Object?> json) {
    final preset = AemphasisPreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final errorJson = json['error'];
    final plan = AemphasisPlan(
      preset: preset,
      input: AemphasisInput.fromJson(requireJsonMapArg(json, 'input')),
      requestedType: requireJsonStringArg(json, 'requestedType'),
      appliedType: requireJsonStringArg(json, 'appliedType'),
      requestedMode: requireJsonStringArg(json, 'requestedMode'),
      appliedMode: requireJsonStringArg(json, 'appliedMode'),
      warnings: mapJsonObjectList(json, 'warnings', AemphasisWarning.fromJson),
      filter: AemphasisFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : AemphasisError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesAemphasis = requireJsonBoolArg(json, 'appliesAemphasis');
    if (appliesAemphasis != plan.appliesAemphasis) {
      throw ArgumentError.value(
        appliesAemphasis,
        'appliesAemphasis',
        'must match computed value ${plan.appliesAemphasis}',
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
    if (other is! AemphasisPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.requestedType != requestedType ||
        other.appliedType != appliedType ||
        other.requestedMode != requestedMode ||
        other.appliedMode != appliedMode ||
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
    requestedType,
    appliedType,
    requestedMode,
    appliedMode,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
