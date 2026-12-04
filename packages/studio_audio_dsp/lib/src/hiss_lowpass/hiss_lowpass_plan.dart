/// Compiled standalone hiss lowpass plan. Web-safe: no dart:io.
library;

import 'hiss_lowpass_error.dart';
import 'hiss_lowpass_filter.dart';
import 'hiss_lowpass_input.dart';
import 'hiss_lowpass_preset.dart';
import 'hiss_lowpass_preset_id.dart';
import 'hiss_lowpass_units.dart';
import 'hiss_lowpass_warning.dart';

/// Input, delivery preset, applied cutoff / poles / mix, optional
/// structured error, warnings, and the deterministic FFmpeg
/// `-filter_complex` graph produced by [HissLowpassPlanner].
///
/// This plan never invents a detected hiss timestamp. It only
/// records the cutoff the caller (or catalogued preset) already
/// provided.
final class HissLowpassPlan {
  HissLowpassPlan({
    required this.preset,
    required this.input,
    required double requestedCutoffHz,
    required double appliedCutoffHz,
    required this.requestedPoles,
    required this.appliedPoles,
    required double requestedMix,
    required double appliedMix,
    required List<HissLowpassWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : requestedCutoffHz = canonicalizeIfFinite(requestedCutoffHz),
       appliedCutoffHz = canonicalizeIfFinite(appliedCutoffHz),
       requestedMix = canonicalizeIfFinite(requestedMix),
       appliedMix = canonicalizeIfFinite(appliedMix),
       warnings = List<HissLowpassWarning>.unmodifiable(warnings),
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
        nearlyEqual(this.appliedCutoffHz, 0)) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when the applied cutoff is zero / unused',
      );
    }
    if (error == null) {
      requireInRange(
        this.expectedOutputDurationSec,
        'expectedOutputDurationSec',
        hissLowpassTimeEpsilon,
        hissLowpassTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesLowpass',
    'isReportOnly',
    'hasError',
    'errorCode',
    'requestedCutoffHz',
    'appliedCutoffHz',
    'requestedPoles',
    'appliedPoles',
    'requestedMix',
    'appliedMix',
    'expectedOutputDurationSec',
    'warnings',
    'error',
    'filter',
  ];

  final HissLowpassPreset preset;
  final HissLowpassInput input;
  final double requestedCutoffHz;

  /// Applied cutoff in Hertz, or 0 when unused (report-only or
  /// structured error; no `lowpass` is emitted).
  final double appliedCutoffHz;
  final int requestedPoles;
  final int appliedPoles;
  final double requestedMix;
  final double appliedMix;
  final List<HissLowpassWarning> warnings;
  final HissLowpassFilterSpec filter;
  final double expectedOutputDurationSec;
  final HissLowpassError? error;

  HissLowpassPresetId get presetId => preset.id;

  /// True when the compiled graph applies `lowpass`.
  bool get appliesLowpass =>
      filter.usesLowpass && !preset.reportsOnly && error == null;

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

  bool get usesLowpass => filter.usesLowpass;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesLowpass': appliesLowpass,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'requestedCutoffHz': requestedCutoffHz,
    'appliedCutoffHz': appliedCutoffHz,
    'requestedPoles': requestedPoles,
    'appliedPoles': appliedPoles,
    'requestedMix': requestedMix,
    'appliedMix': appliedMix,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static HissLowpassPlan fromJson(Map<String, Object?> json) {
    final preset = HissLowpassPreset.fromJson(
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
    final plan = HissLowpassPlan(
      preset: preset,
      input: HissLowpassInput.fromJson(requireJsonMapArg(json, 'input')),
      requestedCutoffHz: requireJsonFiniteArg(json, 'requestedCutoffHz'),
      appliedCutoffHz: requireJsonFiniteArg(json, 'appliedCutoffHz'),
      requestedPoles: requireJsonIntArg(json, 'requestedPoles'),
      appliedPoles: requireJsonIntArg(json, 'appliedPoles'),
      requestedMix: requireJsonFiniteArg(json, 'requestedMix'),
      appliedMix: requireJsonFiniteArg(json, 'appliedMix'),
      warnings: mapJsonObjectList(
        json,
        'warnings',
        HissLowpassWarning.fromJson,
      ),
      filter: HissLowpassFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : HissLowpassError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesLowpass = requireJsonBoolArg(json, 'appliesLowpass');
    if (appliesLowpass != plan.appliesLowpass) {
      throw ArgumentError.value(
        appliesLowpass,
        'appliesLowpass',
        'must match computed value ${plan.appliesLowpass}',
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
    if (other is! HissLowpassPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.requestedCutoffHz != requestedCutoffHz ||
        other.appliedCutoffHz != appliedCutoffHz ||
        other.requestedPoles != requestedPoles ||
        other.appliedPoles != appliedPoles ||
        other.requestedMix != requestedMix ||
        other.appliedMix != appliedMix ||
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
    requestedCutoffHz,
    appliedCutoffHz,
    requestedPoles,
    appliedPoles,
    requestedMix,
    appliedMix,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
