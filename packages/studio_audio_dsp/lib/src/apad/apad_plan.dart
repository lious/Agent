/// Compiled standalone apad plan. Web-safe: no dart:io.
library;

import 'apad_error.dart';
import 'apad_filter.dart';
import 'apad_input.dart';
import 'apad_preset.dart';
import 'apad_preset_id.dart';
import 'apad_units.dart';
import 'apad_warning.dart';

/// Input, delivery preset, applied `pad_dur` / `whole_dur`,
/// optional structured error, warnings, and the deterministic
/// FFmpeg `-filter_complex` graph produced by [ApadPlanner].
///
/// This plan never invents a detected pad amount or guesses
/// parameters from a loudness, stereo-widen, or ducking
/// profile. It only records the specification the caller (or
/// catalogued preset) already provided. It never rewrites
/// sample rate or channel count.
final class ApadPlan {
  ApadPlan({
    required this.preset,
    required this.input,
    this.requestedPadDur,
    this.appliedPadDur,
    this.requestedWholeDur,
    this.appliedWholeDur,
    required List<ApadWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : warnings = List<ApadWarning>.unmodifiable(warnings),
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
        appliedPadDur == null &&
        appliedWholeDur == null) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when neither applied pad_dur nor whole_dur '
            'is set',
      );
    }
    if (error == null &&
        filter.filterGraph.isNotEmpty &&
        appliedPadDur != null &&
        appliedWholeDur != null) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must not apply both pad_dur and whole_dur',
      );
    }
    if (error == null) {
      requireInRange(
        this.expectedOutputDurationSec,
        'expectedOutputDurationSec',
        apadTimeEpsilon,
        apadTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesApad',
    'isReportOnly',
    'hasError',
    'errorCode',
    'requestedPadDur',
    'appliedPadDur',
    'requestedWholeDur',
    'appliedWholeDur',
    'expectedOutputDurationSec',
    'expectedOutputSampleRateHz',
    'expectedOutputChannelCount',
    'warnings',
    'error',
    'filter',
  ];

  final ApadPreset preset;
  final ApadInput input;

  final double? requestedPadDur;
  final double? appliedPadDur;
  final double? requestedWholeDur;
  final double? appliedWholeDur;

  final List<ApadWarning> warnings;
  final ApadFilterSpec filter;
  final double expectedOutputDurationSec;

  /// Echo of the session sample rate. The planner never rewrites
  /// it (including never raising 48 kHz to 192000).
  final int expectedOutputSampleRateHz;

  /// Echo of the session channel count. Mono stays 1 ch; stereo
  /// stays 2 ch.
  final int expectedOutputChannelCount;

  final ApadError? error;

  ApadPresetId get presetId => preset.id;

  /// True when the compiled graph applies `apad`.
  bool get appliesApad =>
      filter.usesApad && !preset.reportsOnly && error == null;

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

  bool get usesApad => filter.usesApad;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesApad': appliesApad,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'errorCode': errorCode,
    'requestedPadDur': requestedPadDur,
    'appliedPadDur': appliedPadDur,
    'requestedWholeDur': requestedWholeDur,
    'appliedWholeDur': appliedWholeDur,
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'expectedOutputSampleRateHz': expectedOutputSampleRateHz,
    'expectedOutputChannelCount': expectedOutputChannelCount,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ApadPlan fromJson(Map<String, Object?> json) {
    final preset = ApadPreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final errorJson = json['error'];
    final input = ApadInput.fromJson(requireJsonMapArg(json, 'input'));
    final plan = ApadPlan(
      preset: preset,
      input: input,
      requestedPadDur: optionalJsonFiniteArg(json, 'requestedPadDur'),
      appliedPadDur: optionalJsonFiniteArg(json, 'appliedPadDur'),
      requestedWholeDur: optionalJsonFiniteArg(json, 'requestedWholeDur'),
      appliedWholeDur: optionalJsonFiniteArg(json, 'appliedWholeDur'),
      warnings: mapJsonObjectList(json, 'warnings', ApadWarning.fromJson),
      filter: ApadFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : ApadError.fromJson(requireJsonMapArg(json, 'error')),
    );
    final appliesApad = requireJsonBoolArg(json, 'appliesApad');
    if (appliesApad != plan.appliesApad) {
      throw ArgumentError.value(
        appliesApad,
        'appliesApad',
        'must match computed value ${plan.appliesApad}',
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
    if (other is! ApadPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.requestedPadDur != requestedPadDur ||
        other.appliedPadDur != appliedPadDur ||
        other.requestedWholeDur != requestedWholeDur ||
        other.appliedWholeDur != appliedWholeDur ||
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
    requestedPadDur,
    appliedPadDur,
    requestedWholeDur,
    appliedWholeDur,
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
