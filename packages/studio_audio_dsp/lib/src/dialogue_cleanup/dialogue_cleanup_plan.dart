/// Compiled dialogue cleanup plan. Web-safe: no dart:io.
library;

import 'dialogue_cleanup_preset_id.dart';
import 'dialogue_cleanup_units.dart';
import 'dialogue_cleanup_warning.dart';
import 'dialogue_clarity_eq_spec.dart';
import 'dialogue_de_esser_spec.dart';
import 'dialogue_de_plosive_spec.dart';
import 'dialogue_diagnostic_profile.dart';
import 'dialogue_improvement_estimate.dart';
import 'dialogue_master_limiter_spec.dart';
import 'dialogue_noise_gate_spec.dart';

/// Final effective stage parameters, improvement estimates, warnings,
/// and the deterministic FFmpeg `-af` filter graph produced by
/// [DialogueCleanupPlanner].
final class DialogueCleanupPlan {
  DialogueCleanupPlan({
    required this.presetId,
    required this.profile,
    required this.dePlosive,
    required this.deEsser,
    required this.noiseGate,
    required this.clarityEq,
    required this.master,
    required this.estimate,
    required List<DialogueCleanupWarning> warnings,
    required this.filterGraph,
  }) : warnings = List<DialogueCleanupWarning>.unmodifiable(warnings) {
    requireNonEmpty(filterGraph, 'filterGraph');
  }

  static const jsonKeys = <String>[
    'presetId',
    'profile',
    'dePlosive',
    'deEsser',
    'noiseGate',
    'clarityEq',
    'master',
    'estimate',
    'warnings',
    'filterGraph',
  ];

  final DialogueCleanupPresetId presetId;
  final DialogueDiagnosticProfile profile;
  final DialogueDePlosiveSpec dePlosive;
  final DialogueDeEsserSpec deEsser;
  final DialogueNoiseGateSpec noiseGate;
  final DialogueClarityEqSpec clarityEq;
  final DialogueMasterLimiterSpec master;
  final DialogueImprovementEstimate estimate;
  final List<DialogueCleanupWarning> warnings;

  /// Comma-separated FFmpeg 7.1.5 `-af` chain.
  final String filterGraph;

  Map<String, Object?> toJson() => {
    'presetId': presetId.id,
    'profile': profile.toJson(),
    'dePlosive': dePlosive.toJson(),
    'deEsser': deEsser.toJson(),
    'noiseGate': noiseGate.toJson(),
    'clarityEq': clarityEq.toJson(),
    'master': master.toJson(),
    'estimate': estimate.toJson(),
    'warnings': [for (final warning in warnings) warning.toJson()],
    'filterGraph': filterGraph,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueCleanupPlan fromJson(Map<String, Object?> json) {
    final rawWarnings = requireJsonListArg(json, 'warnings');
    final warnings = <DialogueCleanupWarning>[];
    for (final item in rawWarnings) {
      if (item is Map<String, Object?>) {
        warnings.add(DialogueCleanupWarning.fromJson(item));
        continue;
      }
      if (item is Map) {
        warnings.add(
          DialogueCleanupWarning.fromJson({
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
    return DialogueCleanupPlan(
      presetId: DialogueCleanupPresetId.fromId(
        requireJsonStringArg(json, 'presetId'),
      ),
      profile: DialogueDiagnosticProfile.fromJson(
        requireJsonMapArg(json, 'profile'),
      ),
      dePlosive: DialogueDePlosiveSpec.fromJson(
        requireJsonMapArg(json, 'dePlosive'),
      ),
      deEsser: DialogueDeEsserSpec.fromJson(requireJsonMapArg(json, 'deEsser')),
      noiseGate: DialogueNoiseGateSpec.fromJson(
        requireJsonMapArg(json, 'noiseGate'),
      ),
      clarityEq: DialogueClarityEqSpec.fromJson(
        requireJsonMapArg(json, 'clarityEq'),
      ),
      master: DialogueMasterLimiterSpec.fromJson(
        requireJsonMapArg(json, 'master'),
      ),
      estimate: DialogueImprovementEstimate.fromJson(
        requireJsonMapArg(json, 'estimate'),
      ),
      warnings: warnings,
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! DialogueCleanupPlan) return false;
    if (other.presetId != presetId ||
        other.profile != profile ||
        other.dePlosive != dePlosive ||
        other.deEsser != deEsser ||
        other.noiseGate != noiseGate ||
        other.clarityEq != clarityEq ||
        other.master != master ||
        other.estimate != estimate ||
        other.filterGraph != filterGraph ||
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
    presetId,
    profile,
    dePlosive,
    deEsser,
    noiseGate,
    clarityEq,
    master,
    estimate,
    Object.hashAll(warnings),
    filterGraph,
  );
}
