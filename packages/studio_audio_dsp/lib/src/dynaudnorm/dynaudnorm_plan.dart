/// Compiled standalone dynaudnorm plan. Web-safe: no dart:io.
library;

import 'dynaudnorm_error.dart';
import 'dynaudnorm_filter.dart';
import 'dynaudnorm_input.dart';
import 'dynaudnorm_preset.dart';
import 'dynaudnorm_preset_id.dart';
import 'dynaudnorm_units.dart';
import 'dynaudnorm_warning.dart';

/// Input, delivery preset, applied window / peak / gain,
/// optional structured error, warnings, and the deterministic
/// FFmpeg `-filter_complex` graph produced by
/// [DynaudnormPlanner].
///
/// This plan never invents a detected loudness window or
/// guesses parameters from a loudness, stereo-widen, or
/// de-emphasis profile. It only records the specification the
/// caller (or catalogued preset) already provided. It never
/// rewrites sample rate or channel count.
final class DynaudnormPlan {
  DynaudnormPlan({
    required this.preset,
    required this.input,
    this.requestedFramelen,
    this.appliedFramelen,
    this.requestedGausssize,
    this.appliedGausssize,
    this.requestedPeak,
    this.appliedPeak,
    this.requestedMaxgain,
    this.appliedMaxgain,
    this.requestedTargetrms,
    this.appliedTargetrms,
    required List<DynaudnormWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : warnings = List<DynaudnormWarning>.unmodifiable(warnings),
       expectedOutputDurationSec = canonicalizeIfFinite(
         expectedOutputDurationSec,
       ),
       expectedOutputSampleRateHz = input.sampleRateHz,
       expectedOutputChannelCount = input.channelCount {
    if (error != null && filter.filterGraph.isNotEmpty) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when a structured error is present',
      );
    }
    if (error == null &&
        filter.filterGraph.isNotEmpty &&
        (appliedFramelen == null ||
            appliedGausssize == null ||
            appliedPeak == null ||
            appliedMaxgain == null)) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when the applied window or peak is unused',
      );
    }
    if (error == null) {
      requireInRange(
        this.expectedOutputDurationSec,
        'expectedOutputDurationSec',
        dynaudnormTimeEpsilon,
        dynaudnormTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesDynaudnorm',
    'isReportOnly',
    'hasError',
    'errorCode',
    'requestedFramelen',
    'appliedFramelen',
    'requestedGausssize',
    'appliedGausssize',
    'requestedPeak',
    'appliedPeak',
    'requestedMaxgain',
    'appliedMaxgain',
    'requestedTargetrms',
    'appliedTargetrms',
    'expectedOutputDurationSec',
    'expectedOutputSampleRateHz',
    'expectedOutputChannelCount',
    'warnings',
    'error',
    'filter',
  ];

  final DynaudnormPreset preset;
  final DynaudnormInput input;

  final int? requestedFramelen;
  final int? appliedFramelen;
  final int? requestedGausssize;
  final int? appliedGausssize;
  final double? requestedPeak;
  final double? appliedPeak;
  final double? requestedMaxgain;
  final double? appliedMaxgain;
  final double? requestedTargetrms;
  final double? appliedTargetrms;

  final List<DynaudnormWarning> warnings;
  final DynaudnormFilterSpec filter;
  final double expectedOutputDurationSec;

  /// Echo of the session sample rate. The planner never rewrites
  /// it (including never raising 48 kHz to 192000).
  final int expectedOutputSampleRateHz;

  /// Echo of the session channel count. Mono stays 1 ch; stereo
  /// stays 2 ch.
  final int expectedOutputChannelCount;

  final DynaudnormError? error;

  DynaudnormPresetId get presetId => preset.id;

  /// True when the compiled graph applies `dynaudnorm`.
  bool get appliesDynaudnorm =>
      filter.usesDynaudnorm && !preset.reportsOnly && error == null;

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

  bool get usesDynaudnorm => filter.usesDynaudnorm;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesDynaudnorm': appliesDynaudnorm,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'requestedFramelen': requestedFramelen,
    'appliedFramelen': appliedFramelen,
    'requestedGausssize': requestedGausssize,
    'appliedGausssize': appliedGausssize,
    'requestedPeak': requestedPeak,
    'appliedPeak': appliedPeak,
    'requestedMaxgain': requestedMaxgain,
    'appliedMaxgain': appliedMaxgain,
    'requestedTargetrms': requestedTargetrms,
    'appliedTargetrms': appliedTargetrms,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'expectedOutputSampleRateHz': expectedOutputSampleRateHz,
    'expectedOutputChannelCount': expectedOutputChannelCount,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DynaudnormPlan fromJson(Map<String, Object?> json) {
    final preset = DynaudnormPreset.fromJson(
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
    final input = DynaudnormInput.fromJson(requireJsonMapArg(json, 'input'));
    final plan = DynaudnormPlan(
      preset: preset,
      input: input,
      requestedFramelen: optionalJsonIntArg(json, 'requestedFramelen'),
      appliedFramelen: optionalJsonIntArg(json, 'appliedFramelen'),
      requestedGausssize: optionalJsonIntArg(json, 'requestedGausssize'),
      appliedGausssize: optionalJsonIntArg(json, 'appliedGausssize'),
      requestedPeak: optionalJsonFiniteArg(json, 'requestedPeak'),
      appliedPeak: optionalJsonFiniteArg(json, 'appliedPeak'),
      requestedMaxgain: optionalJsonFiniteArg(json, 'requestedMaxgain'),
      appliedMaxgain: optionalJsonFiniteArg(json, 'appliedMaxgain'),
      requestedTargetrms: optionalJsonFiniteArg(json, 'requestedTargetrms'),
      appliedTargetrms: optionalJsonFiniteArg(json, 'appliedTargetrms'),
      warnings: mapJsonObjectList(
        json,
        'warnings',
        DynaudnormWarning.fromJson,
      ),
      filter: DynaudnormFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : DynaudnormError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesDynaudnorm = requireJsonBoolArg(json, 'appliesDynaudnorm');
    if (appliesDynaudnorm != plan.appliesDynaudnorm) {
      throw ArgumentError.value(
        appliesDynaudnorm,
        'appliesDynaudnorm',
        'must match computed value ${plan.appliesDynaudnorm}',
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
    final outRate = requireJsonIntArg(json, 'expectedOutputSampleRateHz');
    if (outRate != plan.expectedOutputSampleRateHz) {
      throw ArgumentError.value(
        outRate,
        'expectedOutputSampleRateHz',
        'must match computed value ${plan.expectedOutputSampleRateHz}',
      );
    }
    final outChannels = requireJsonIntArg(json, 'expectedOutputChannelCount');
    if (outChannels != plan.expectedOutputChannelCount) {
      throw ArgumentError.value(
        outChannels,
        'expectedOutputChannelCount',
        'must match computed value ${plan.expectedOutputChannelCount}',
      );
    }
    return plan;
  }

  @override
  bool operator ==(Object other) {
    if (other is! DynaudnormPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.requestedFramelen != requestedFramelen ||
        other.appliedFramelen != appliedFramelen ||
        other.requestedGausssize != requestedGausssize ||
        other.appliedGausssize != appliedGausssize ||
        other.requestedPeak != requestedPeak ||
        other.appliedPeak != appliedPeak ||
        other.requestedMaxgain != requestedMaxgain ||
        other.appliedMaxgain != appliedMaxgain ||
        other.requestedTargetrms != requestedTargetrms ||
        other.appliedTargetrms != appliedTargetrms ||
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
    requestedFramelen,
    appliedFramelen,
    requestedGausssize,
    appliedGausssize,
    requestedPeak,
    appliedPeak,
    requestedMaxgain,
    appliedMaxgain,
    requestedTargetrms,
    appliedTargetrms,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
