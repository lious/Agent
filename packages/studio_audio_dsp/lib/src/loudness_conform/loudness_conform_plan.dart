/// Compiled programme loudness conformity plan. Web-safe: no dart:io.
library;

import 'loudness_conform_estimate.dart';
import 'loudness_conform_filter.dart';
import 'loudness_conform_input.dart';
import 'loudness_conform_preset.dart';
import 'loudness_conform_preset_id.dart';
import 'loudness_conform_units.dart';
import 'loudness_conform_warning.dart';

/// Input metrics, delivery target, required gain, limiter decision,
/// estimated output metrics, warnings, and the deterministic FFmpeg
/// `-af loudnorm=...` strings produced by [LoudnessConformPlanner].
final class LoudnessConformPlan {
  LoudnessConformPlan({
    required this.preset,
    required this.input,
    required double requiredGainDb,
    required this.limiterRequired,
    required double limiterThresholdDbTp,
    required this.recommendTwoPass,
    required this.estimate,
    required List<LoudnessConformWarning> warnings,
    required this.filter,
  }) : requiredGainDb = canonicalizeConformDouble(requiredGainDb),
       limiterThresholdDbTp = canonicalizeConformDouble(limiterThresholdDbTp),
       warnings = List<LoudnessConformWarning>.unmodifiable(warnings) {
    requireFinite(this.requiredGainDb, 'requiredGainDb');
    requireFinite(this.limiterThresholdDbTp, 'limiterThresholdDbTp');
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'requiredGainDb',
    'limiterRequired',
    'limiterThresholdDbTp',
    'recommendTwoPass',
    'estimate',
    'warnings',
    'filter',
  ];

  final LoudnessConformPreset preset;
  final LoudnessConformInput input;
  final double requiredGainDb;
  final bool limiterRequired;
  final double limiterThresholdDbTp;
  final bool recommendTwoPass;
  final LoudnessConformEstimate estimate;
  final List<LoudnessConformWarning> warnings;
  final LoudnessConformFilterSpec filter;

  LoudnessConformPresetId get presetId => preset.id;

  /// First-pass measurement filter, ready for `ffmpeg -af`.
  String get firstPassFilter => filter.firstPassFilter;

  /// Second-pass linear filter, ready for `ffmpeg -af`.
  String get secondPassFilter => filter.secondPassFilter;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'requiredGainDb': requiredGainDb,
    'limiterRequired': limiterRequired,
    'limiterThresholdDbTp': limiterThresholdDbTp,
    'recommendTwoPass': recommendTwoPass,
    'estimate': estimate.toJson(),
    'warnings': [for (final warning in warnings) warning.toJson()],
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static LoudnessConformPlan fromJson(Map<String, Object?> json) {
    final rawWarnings = requireJsonListArg(json, 'warnings');
    final warnings = <LoudnessConformWarning>[];
    for (final item in rawWarnings) {
      if (item is Map<String, Object?>) {
        warnings.add(LoudnessConformWarning.fromJson(item));
        continue;
      }
      if (item is Map) {
        warnings.add(
          LoudnessConformWarning.fromJson({
            for (final entry in item.entries) entry.key.toString(): entry.value,
          }),
        );
        continue;
      }
      throw ArgumentError.value(
        item,
        'warnings',
        'each warning must be an object',
      );
    }
    final preset = LoudnessConformPreset.fromJson(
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
    return LoudnessConformPlan(
      preset: preset,
      input: LoudnessConformInput.fromJson(requireJsonMapArg(json, 'input')),
      requiredGainDb: requireJsonFiniteArg(json, 'requiredGainDb'),
      limiterRequired: requireJsonBoolArg(json, 'limiterRequired'),
      limiterThresholdDbTp: requireJsonFiniteArg(json, 'limiterThresholdDbTp'),
      recommendTwoPass: requireJsonBoolArg(json, 'recommendTwoPass'),
      estimate: LoudnessConformEstimate.fromJson(
        requireJsonMapArg(json, 'estimate'),
      ),
      warnings: warnings,
      filter: LoudnessConformFilterSpec.fromJson(
        requireJsonMapArg(json, 'filter'),
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! LoudnessConformPlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.requiredGainDb != requiredGainDb ||
        other.limiterRequired != limiterRequired ||
        other.limiterThresholdDbTp != limiterThresholdDbTp ||
        other.recommendTwoPass != recommendTwoPass ||
        other.estimate != estimate ||
        other.filter != filter ||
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
    requiredGainDb,
    limiterRequired,
    limiterThresholdDbTp,
    recommendTwoPass,
    estimate,
    Object.hashAll(warnings),
    filter,
  );
}
