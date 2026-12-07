/// Compiled audio finisher-bake plan. Web-safe: no dart:io.
library;

import 'finisher_bake_error.dart';
import 'finisher_bake_filter.dart';
import 'finisher_bake_input.dart';
import 'finisher_bake_preset.dart';
import 'finisher_bake_preset_id.dart';
import 'finisher_bake_units.dart';
import 'finisher_bake_warning.dart';

/// One applied / rewritten bake segment recorded on a plan.
final class AudioFinisherBakeSegment {
  AudioFinisherBakeSegment({
    required this.segmentPresetId,
    required this.family,
    required this.sourceFilterGraph,
    required this.rewrittenFilterGraph,
  }) {
    requireNonEmpty(segmentPresetId, 'segmentPresetId');
    requireNonEmpty(sourceFilterGraph, 'sourceFilterGraph');
    requireNonEmpty(rewrittenFilterGraph, 'rewrittenFilterGraph');
  }

  static const jsonKeys = <String>[
    'segmentPresetId',
    'family',
    'sourceFilterGraph',
    'rewrittenFilterGraph',
  ];

  final String segmentPresetId;
  final AudioFinisherBakeSegmentFamily family;
  final String sourceFilterGraph;
  final String rewrittenFilterGraph;

  Map<String, Object?> toJson() => {
    'segmentPresetId': segmentPresetId,
    'family': family.id,
    'sourceFilterGraph': sourceFilterGraph,
    'rewrittenFilterGraph': rewrittenFilterGraph,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFinisherBakeSegment fromJson(Map<String, Object?> json) {
    final familyId = requireJsonStringArg(json, 'family');
    final family = AudioFinisherBakeSegmentFamily.values.firstWhere(
      (value) => value.id == familyId,
      orElse: () => throw ArgumentError.value(
        familyId,
        'family',
        'unknown audio finisher-bake segment family',
      ),
    );
    return AudioFinisherBakeSegment(
      segmentPresetId: requireJsonStringArg(json, 'segmentPresetId'),
      family: family,
      sourceFilterGraph: requireJsonStringArg(json, 'sourceFilterGraph'),
      rewrittenFilterGraph: requireJsonStringArg(json, 'rewrittenFilterGraph'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AudioFinisherBakeSegment &&
        other.segmentPresetId == segmentPresetId &&
        other.family == family &&
        other.sourceFilterGraph == sourceFilterGraph &&
        other.rewrittenFilterGraph == rewrittenFilterGraph;
  }

  @override
  int get hashCode => Object.hash(
    segmentPresetId,
    family,
    sourceFilterGraph,
    rewrittenFilterGraph,
  );
}

/// Input, bake preset, applied / skipped segments, optional
/// structured error, warnings, and the deterministic FFmpeg
/// `-filter_complex` graph produced by [AudioFinisherBakePlanner].
///
/// This plan never invents a second `dynaudnorm=` / `apad=` semantic
/// and never rewrites sample rate or channel count.
final class AudioFinisherBakePlan {
  AudioFinisherBakePlan({
    required this.preset,
    required this.input,
    required List<String> requestedSegmentPresetIds,
    required List<String> appliedSegmentPresetIds,
    required List<String> skippedSegmentPresetIds,
    required List<AudioFinisherBakeSegment> segments,
    required List<AudioFinisherBakeWarning> warnings,
    required this.filter,
    required double expectedOutputDurationSec,
    this.error,
  }) : requestedSegmentPresetIds =
           List<String>.unmodifiable(requestedSegmentPresetIds),
       appliedSegmentPresetIds =
           List<String>.unmodifiable(appliedSegmentPresetIds),
       skippedSegmentPresetIds =
           List<String>.unmodifiable(skippedSegmentPresetIds),
       segments = List<AudioFinisherBakeSegment>.unmodifiable(segments),
       warnings = List<AudioFinisherBakeWarning>.unmodifiable(warnings),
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
        appliedSegmentPresetIds.isEmpty) {
      throw ArgumentError.value(
        filter.filterGraph,
        'filterGraph',
        'must be empty when no segment was applied',
      );
    }
    if (error == null && filter.filterGraph.isNotEmpty) {
      requireInRange(
        this.expectedOutputDurationSec,
        'expectedOutputDurationSec',
        audioFinisherBakeTimeEpsilon,
        audioFinisherBakeTimeMax,
      );
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'appliesBake',
    'isReportOnly',
    'hasError',
    'ok',
    'errorCode',
    'requestedSegmentPresetIds',
    'appliedSegmentPresetIds',
    'skippedSegmentPresetIds',
    'segments',
    'expectedOutputDurationSec',
    'expectedOutputSampleRateHz',
    'expectedOutputChannelCount',
    'warnings',
    'error',
    'filter',
  ];

  final AudioFinisherBakePreset preset;
  final AudioFinisherBakeInput input;
  final List<String> requestedSegmentPresetIds;
  final List<String> appliedSegmentPresetIds;
  final List<String> skippedSegmentPresetIds;
  final List<AudioFinisherBakeSegment> segments;
  final List<AudioFinisherBakeWarning> warnings;
  final AudioFinisherBakeFilterSpec filter;
  final double expectedOutputDurationSec;
  final int expectedOutputSampleRateHz;
  final int expectedOutputChannelCount;
  final AudioFinisherBakeError? error;

  AudioFinisherBakePresetId get presetId => preset.id;

  /// True when the compiled graph applies at least one stitched
  /// child planner short graph.
  bool get appliesBake =>
      filter.usesFilterComplex && !preset.reportsOnly && error == null;

  bool get isReportOnly => preset.reportsOnly;

  bool get hasError => error != null;

  /// True when the plan has no structured error.
  bool get ok => error == null;

  String? get errorCode => error?.code;

  String get filterGraph => filter.filterGraph;

  String get outputLabel => filter.outputLabel;

  bool get usesFilterComplex => filter.usesFilterComplex;

  bool get usesDynaudnorm => filter.usesDynaudnorm;

  bool get usesApad => filter.usesApad;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'appliesBake': appliesBake,
    'isReportOnly': isReportOnly,
    'hasError': hasError,
    'ok': ok,
    'errorCode': errorCode,
    'requestedSegmentPresetIds': List<String>.from(requestedSegmentPresetIds),
    'appliedSegmentPresetIds': List<String>.from(appliedSegmentPresetIds),
    'skippedSegmentPresetIds': List<String>.from(skippedSegmentPresetIds),
    'segments': [for (final segment in segments) segment.toJson()],
    'expectedOutputDurationSec': expectedOutputDurationSec,
    'expectedOutputSampleRateHz': expectedOutputSampleRateHz,
    'expectedOutputChannelCount': expectedOutputChannelCount,
    'warnings': [for (final warning in warnings) warning.toJson()],
    'error': error?.toJson(),
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFinisherBakePlan fromJson(Map<String, Object?> json) {
    final preset = AudioFinisherBakePreset.fromJson(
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
    final input = AudioFinisherBakeInput.fromJson(
      requireJsonMapArg(json, 'input'),
    );
    final plan = AudioFinisherBakePlan(
      preset: preset,
      input: input,
      requestedSegmentPresetIds:
          optionalJsonStringListArg(json, 'requestedSegmentPresetIds') ??
              const <String>[],
      appliedSegmentPresetIds:
          optionalJsonStringListArg(json, 'appliedSegmentPresetIds') ??
              const <String>[],
      skippedSegmentPresetIds:
          optionalJsonStringListArg(json, 'skippedSegmentPresetIds') ??
              const <String>[],
      segments: mapJsonObjectList(
        json,
        'segments',
        AudioFinisherBakeSegment.fromJson,
      ),
      warnings: mapJsonObjectList(
        json,
        'warnings',
        AudioFinisherBakeWarning.fromJson,
      ),
      filter: AudioFinisherBakeFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
      expectedOutputDurationSec: requireJsonFiniteArg(
        json,
        'expectedOutputDurationSec',
      ),
      error: errorJson == null
          ? null
          : AudioFinisherBakeError.fromJson(requireJsonMapArg(json, 'error')),
    );
    for (final key in <String>[
      'appliesBake',
      'isReportOnly',
      'hasError',
      'ok',
    ]) {
      final expected = switch (key) {
        'appliesBake' => plan.appliesBake,
        'isReportOnly' => plan.isReportOnly,
        'hasError' => plan.hasError,
        'ok' => plan.ok,
        _ => throw StateError(key),
      };
      final actual = requireJsonBoolArg(json, key);
      if (actual != expected) {
        throw ArgumentError.value(
          actual,
          key,
          'must match computed value $expected',
        );
      }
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
    if (other is! AudioFinisherBakePlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.filter != filter ||
        other.expectedOutputDurationSec != expectedOutputDurationSec ||
        other.error != error ||
        other.warnings.length != warnings.length ||
        other.segments.length != segments.length ||
        !listEquals(
          other.requestedSegmentPresetIds,
          requestedSegmentPresetIds,
        ) ||
        !listEquals(other.appliedSegmentPresetIds, appliedSegmentPresetIds) ||
        !listEquals(other.skippedSegmentPresetIds, skippedSegmentPresetIds)) {
      return false;
    }
    for (var i = 0; i < warnings.length; i++) {
      if (other.warnings[i] != warnings[i]) return false;
    }
    for (var i = 0; i < segments.length; i++) {
      if (other.segments[i] != segments[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    preset,
    input,
    Object.hashAll(requestedSegmentPresetIds),
    Object.hashAll(appliedSegmentPresetIds),
    Object.hashAll(skippedSegmentPresetIds),
    Object.hashAll(segments),
    Object.hashAll(warnings),
    filter,
    expectedOutputDurationSec,
    error,
  );
}
