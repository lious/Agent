/// Compiled program bookend afade plan. Web-safe: no dart:io.
library;

import 'bookend_afade_curve.dart';
import 'bookend_afade_error.dart';
import 'bookend_afade_filter.dart';
import 'bookend_afade_input.dart';
import 'bookend_afade_preset.dart';
import 'bookend_afade_preset_id.dart';
import 'bookend_afade_units.dart';
import 'bookend_afade_warning.dart';

/// Input, delivery preset, applied fade durations, optional structured
/// error, warnings, and the deterministic FFmpeg `-filter_complex`
/// graph produced by [BookendAfadePlanner].
final class BookendAfadePlan {
  BookendAfadePlan({
    required this.preset,
    required this.input,
    required double appliedFadeInSec,
    required double appliedFadeOutSec,
    required double fadeOutStartSec,
    required this.curve,
    required List<BookendAfadeWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : appliedFadeInSec = canonicalizeBookendAfadeDouble(appliedFadeInSec),
       appliedFadeOutSec = canonicalizeBookendAfadeDouble(appliedFadeOutSec),
       fadeOutStartSec = canonicalizeBookendAfadeDouble(fadeOutStartSec),
       warnings = List<BookendAfadeWarning>.unmodifiable(warnings),
       expectedOutputDurationSec = canonicalizeBookendAfadeDouble(
         expectedOutputDurationSec,
       ) {
    requireInRange(
      this.expectedOutputDurationSec,
      'expectedOutputDurationSec',
      bookendAfadeEpsilon,
      bookendAfadeTimeMax,
    );
    if (!nearlyEqual(this.expectedOutputDurationSec, input.durationSec)) {
      throw ArgumentError.value(
        expectedOutputDurationSec,
        'expectedOutputDurationSec',
        'must equal the input duration; bookend afade does not change length',
      );
    }
    if (error != null && filter.filterGraph.isNotEmpty) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when a structured error is present',
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesFade',
    'isReportOnly',
    'hasError',
    'errorCode',
    'appliedFadeInSec',
    'appliedFadeOutSec',
    'fadeOutStartSec',
    'appliedCurve',
    'expectedOutputDurationSec',
    'warnings',
    'error',
    'filter',
  ];

  final BookendAfadePreset preset;
  final BookendAfadeInput input;
  final double appliedFadeInSec;
  final double appliedFadeOutSec;
  final double fadeOutStartSec;
  final BookendAfadeCurve curve;
  final List<BookendAfadeWarning> warnings;
  final BookendAfadeFilterSpec filter;
  final double expectedOutputDurationSec;
  final BookendAfadeError? error;

  BookendAfadePresetId get presetId => preset.id;

  /// True when the compiled graph applies at least one `afade`.
  bool get appliesFade => filter.usesAfade && !preset.reportsOnly && error == null;

  /// True when the catalogued report-only preset was used.
  bool get isReportOnly => preset.reportsOnly;

  /// True when a structured planner error is attached.
  bool get hasError => error != null;

  /// Stable error code, or null when the plan is ok / report-only.
  String? get errorCode => error?.code;

  double get durationToleranceSec => preset.durationToleranceSec;

  /// Complete `-filter_complex` script, or empty for report-only /
  /// exceeds-duration.
  String get filterGraph => filter.filterGraph;

  /// Output pad to pass to `ffmpeg -map` when [usesFilterComplex].
  String get outputLabel => filter.outputLabel;

  bool get usesFilterComplex => filter.usesFilterComplex;

  bool get usesAfade => filter.usesAfade;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesFade': appliesFade,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'appliedFadeInSec': appliedFadeInSec,
    'appliedFadeOutSec': appliedFadeOutSec,
    'fadeOutStartSec': fadeOutStartSec,
    'appliedCurve': curve.id,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static BookendAfadePlan fromJson(Map<String, Object?> json) {
    final preset = BookendAfadePreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final errorJson = json['error'];
    final plan = BookendAfadePlan(
      preset: preset,
      input: BookendAfadeInput.fromJson(requireJsonMapArg(json, 'input')),
      appliedFadeInSec: requireJsonFiniteArg(json, 'appliedFadeInSec'),
      appliedFadeOutSec: requireJsonFiniteArg(json, 'appliedFadeOutSec'),
      fadeOutStartSec: requireJsonFiniteArg(json, 'fadeOutStartSec'),
      curve: BookendAfadeCurve.fromId(requireJsonStringArg(json, 'appliedCurve')),
      warnings: mapJsonObjectList(json, 'warnings', BookendAfadeWarning.fromJson),
      filter: BookendAfadeFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : BookendAfadeError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesFade = requireJsonBoolArg(json, 'appliesFade');
    if (appliesFade != plan.appliesFade) {
      throw ArgumentError.value(
        appliesFade,
        'appliesFade',
        'must match computed value ${plan.appliesFade}',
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
    if (other is! BookendAfadePlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.appliedFadeInSec != appliedFadeInSec ||
        other.appliedFadeOutSec != appliedFadeOutSec ||
        other.fadeOutStartSec != fadeOutStartSec ||
        other.curve != curve ||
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
    appliedFadeInSec,
    appliedFadeOutSec,
    fadeOutStartSec,
    curve,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
