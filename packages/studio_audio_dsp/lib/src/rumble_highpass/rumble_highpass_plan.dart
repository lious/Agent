/// Compiled standalone rumble highpass plan. Web-safe: no dart:io.
library;

import 'rumble_highpass_error.dart';
import 'rumble_highpass_filter.dart';
import 'rumble_highpass_input.dart';
import 'rumble_highpass_preset.dart';
import 'rumble_highpass_preset_id.dart';
import 'rumble_highpass_units.dart';
import 'rumble_highpass_warning.dart';

/// Input, delivery preset, applied cutoff / poles / mix, optional
/// structured error, warnings, and the deterministic FFmpeg
/// `-filter_complex` graph produced by [RumbleHighpassPlanner].
///
/// This plan never invents a detected rumble timestamp. It only
/// records the cutoff the caller (or catalogued preset) already
/// provided.
final class RumbleHighpassPlan {
  RumbleHighpassPlan({
    required this.preset,
    required this.input,
    required double requestedCutoffHz,
    required double appliedCutoffHz,
    required this.requestedPoles,
    required this.appliedPoles,
    required double requestedMix,
    required double appliedMix,
    required List<RumbleHighpassWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : requestedCutoffHz = canonicalizeIfFinite(requestedCutoffHz),
       appliedCutoffHz = canonicalizeIfFinite(appliedCutoffHz),
       requestedMix = canonicalizeIfFinite(requestedMix),
       appliedMix = canonicalizeIfFinite(appliedMix),
       warnings = List<RumbleHighpassWarning>.unmodifiable(warnings),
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
        rumbleHighpassTimeEpsilon,
        rumbleHighpassTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesHighpass',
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

  final RumbleHighpassPreset preset;
  final RumbleHighpassInput input;
  final double requestedCutoffHz;

  /// Applied cutoff in Hertz, or 0 when unused (report-only or
  /// structured error; no `highpass` is emitted).
  final double appliedCutoffHz;
  final int requestedPoles;
  final int appliedPoles;
  final double requestedMix;
  final double appliedMix;
  final List<RumbleHighpassWarning> warnings;
  final RumbleHighpassFilterSpec filter;
  final double expectedOutputDurationSec;
  final RumbleHighpassError? error;

  RumbleHighpassPresetId get presetId => preset.id;

  /// True when the compiled graph applies `highpass`.
  bool get appliesHighpass =>
      filter.usesHighpass && !preset.reportsOnly && error == null;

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

  bool get usesHighpass => filter.usesHighpass;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesHighpass': appliesHighpass,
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

  static RumbleHighpassPlan fromJson(Map<String, Object?> json) {
    final preset = RumbleHighpassPreset.fromJson(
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
    final plan = RumbleHighpassPlan(
      preset: preset,
      input: RumbleHighpassInput.fromJson(requireJsonMapArg(json, 'input')),
      requestedCutoffHz: requireJsonFiniteArg(json, 'requestedCutoffHz'),
      appliedCutoffHz: requireJsonFiniteArg(json, 'appliedCutoffHz'),
      requestedPoles: requireJsonIntArg(json, 'requestedPoles'),
      appliedPoles: requireJsonIntArg(json, 'appliedPoles'),
      requestedMix: requireJsonFiniteArg(json, 'requestedMix'),
      appliedMix: requireJsonFiniteArg(json, 'appliedMix'),
      warnings: mapJsonObjectList(
        json,
        'warnings',
        RumbleHighpassWarning.fromJson,
      ),
      filter: RumbleHighpassFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : RumbleHighpassError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesHighpass = requireJsonBoolArg(json, 'appliesHighpass');
    if (appliesHighpass != plan.appliesHighpass) {
      throw ArgumentError.value(
        appliesHighpass,
        'appliesHighpass',
        'must match computed value ${plan.appliesHighpass}',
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
    if (other is! RumbleHighpassPlan) return false;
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
