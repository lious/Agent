/// Deterministic dialogue cleanup / mastering planner.
/// Web-safe: no dart:io.
library;

import 'dart:math' as math;

import '../dsp_math.dart';
import 'dialogue_cleanup_plan.dart';
import 'dialogue_cleanup_preset.dart';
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

/// Compiles a [DialogueDiagnosticProfile] plus a catalog or custom
/// [DialogueCleanupPreset] into effective stage parameters, a
/// deterministic FFmpeg `-af` graph, improvement estimates and
/// bilingual warnings. The planner never mutates its inputs and never
/// imports dart:io.
final class DialogueCleanupPlanner {
  const DialogueCleanupPlanner();

  /// Representative rumble / plosive frequency used for the high-pass
  /// reduction estimate, in Hz.
  static const rumbleReferenceHz = 40.0;

  /// Low-frequency rumble is "high" at or above this level, in dBFS.
  static const rumbleHighDb = -18.0;

  /// Low-frequency rumble is "severe" at or above this level, in dBFS.
  static const rumbleSevereDb = -10.0;

  /// Extra high-pass cutoff applied when rumble is high, in Hz.
  static const rumbleCutoffBoostHz = 20.0;

  /// Sibilance excess above this value (dB) increases the de-ess cut.
  static const sibilanceAdaptDb = 3.0;

  /// Sibilance excess at or above this value emits [strongSibilance].
  static const sibilanceWarnDb = 6.0;

  /// Margin kept between the gate threshold and integrated LUFS.
  static const speechGuardDb = 8.0;

  /// Margin placed between the noise floor and the adapted threshold.
  static const noiseMarginDb = 8.0;

  /// Integrated-loudness minus noise-floor below this emits [veryLowSnr].
  static const lowSnrDb = 12.0;

  /// True-peak at or above this value emits [severeClipping], in dBTP.
  static const clippingWarnDbTp = -0.1;

  /// RT60 at or above this value emits [strongRoomReverb], in seconds.
  static const reverbWarnSec = 0.6;

  /// Plan a cleanup chain from [profile] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the catalog
  /// (default: [DialogueCleanupPresetId.podcastCloseMic]).
  DialogueCleanupPlan plan({
    required DialogueDiagnosticProfile profile,
    DialogueCleanupPreset? preset,
    DialogueCleanupPresetId? presetId,
  }) {
    final base =
        preset ??
        DialogueCleanupPreset.byId(
          presetId ?? DialogueCleanupPresetId.podcastCloseMic,
        );
    final dePlosive = _adaptDePlosive(base.dePlosive, profile);
    final deEsser = _adaptDeEsser(base.deEsser, profile);
    final noiseGate = _adaptNoiseGate(base.noiseGate, profile);
    final clarityEq = base.clarityEq;
    final master = _adaptMaster(base.master, profile);
    final estimate = _estimate(
      profile: profile,
      dePlosive: dePlosive,
      deEsser: deEsser,
      noiseGate: noiseGate,
      master: master,
    );
    final warnings = _warnings(profile);
    final filterGraph = compileFilterGraph(
      dePlosive: dePlosive,
      deEsser: deEsser,
      noiseGate: noiseGate,
      clarityEq: clarityEq,
      master: master,
      afftdnNoiseFloorDb: profile.noiseFloorDb,
    );
    return DialogueCleanupPlan(
      presetId: base.id,
      profile: profile,
      dePlosive: dePlosive,
      deEsser: deEsser,
      noiseGate: noiseGate,
      clarityEq: clarityEq,
      master: master,
      estimate: estimate,
      warnings: warnings,
      filterGraph: filterGraph,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DialogueCleanupPlan planPreset(
    DialogueCleanupPresetId presetId, {
    required DialogueDiagnosticProfile profile,
  }) {
    return plan(profile: profile, presetId: presetId);
  }

  /// Compile a deterministic FFmpeg 7.1.5 `-af` string from already
  /// adapted (or raw preset) stage objects.
  String compileFilterGraph({
    required DialogueDePlosiveSpec dePlosive,
    required DialogueDeEsserSpec deEsser,
    required DialogueNoiseGateSpec noiseGate,
    required DialogueClarityEqSpec clarityEq,
    required DialogueMasterLimiterSpec master,
    double? afftdnNoiseFloorDb,
  }) {
    final parts = <String>[
      dePlosive.toFilterFragment(),
      noiseGate.toFilterFragment(
        resolvedAfftdnNoiseFloorDb: afftdnNoiseFloorDb,
      ),
    ];
    final eq = clarityEq.toFilterFragment();
    if (eq != null) parts.add(eq);
    final ess = deEsser.toFilterFragment();
    if (ess != null) parts.add(ess);
    parts.add(master.toFilterFragment());
    return parts.join(',');
  }

  DialogueDePlosiveSpec _adaptDePlosive(
    DialogueDePlosiveSpec base,
    DialogueDiagnosticProfile profile,
  ) {
    var cutoffHz = base.cutoffHz;
    var poles = base.poles;
    var cascadeCount = base.cascadeCount;
    if (profile.lowFreqRumbleDb >= rumbleHighDb) {
      cutoffHz = math.min(
        cutoffHz + rumbleCutoffBoostHz,
        dialogueHpfAdaptiveHzMax,
      );
      if (poles < 2) poles = 2;
      cascadeCount = 2;
    }
    return DialogueDePlosiveSpec(
      cutoffHz: canonicalizeFxDouble(cutoffHz),
      poles: poles,
      cascadeCount: cascadeCount,
    );
  }

  DialogueDeEsserSpec _adaptDeEsser(
    DialogueDeEsserSpec base,
    DialogueDiagnosticProfile profile,
  ) {
    var maxReductionDb = base.maxReductionDb;
    var intensity = base.intensity;
    if (profile.sibilanceExcessDb > sibilanceAdaptDb) {
      final extra = profile.sibilanceExcessDb - sibilanceAdaptDb;
      maxReductionDb = math.min(
        maxReductionDb + extra,
        DialogueDeEsserSpec.maxReductionDbMax,
      );
      intensity = math.min(base.intensity + 0.05 * extra, 1.0);
    }
    return base.copyWith(
      maxReductionDb: canonicalizeFxDouble(maxReductionDb),
      intensity: canonicalizeFxDouble(intensity),
    );
  }

  DialogueNoiseGateSpec _adaptNoiseGate(
    DialogueNoiseGateSpec base,
    DialogueDiagnosticProfile profile,
  ) {
    final maxThreshold = math.min(
      DialogueNoiseGateSpec.thresholdDbMax,
      profile.integratedLufs - speechGuardDb,
    );
    var thresholdDb = base.thresholdDb;
    final suggested = profile.noiseFloorDb + noiseMarginDb;
    if (suggested > thresholdDb) {
      thresholdDb = suggested;
    }
    if (thresholdDb > maxThreshold) {
      thresholdDb = maxThreshold;
    }
    thresholdDb = canonicalizeFxDouble(
      clampDouble(
        thresholdDb,
        DialogueNoiseGateSpec.thresholdDbMin,
        DialogueNoiseGateSpec.thresholdDbMax,
      ),
    );
    return base.copyWith(thresholdDb: thresholdDb);
  }

  DialogueMasterLimiterSpec _adaptMaster(
    DialogueMasterLimiterSpec base,
    DialogueDiagnosticProfile profile,
  ) {
    final desiredMakeup = base.targetLufs - profile.integratedLufs;
    if (desiredMakeup <= base.compressorMakeupDb) {
      return base;
    }
    return base.copyWith(
      compressorMakeupDb: canonicalizeFxDouble(
        clampDouble(
          desiredMakeup,
          DialogueMasterLimiterSpec.compressorMakeupDbMin,
          DialogueMasterLimiterSpec.compressorMakeupDbMax,
        ),
      ),
    );
  }

  DialogueImprovementEstimate _estimate({
    required DialogueDiagnosticProfile profile,
    required DialogueDePlosiveSpec dePlosive,
    required DialogueDeEsserSpec deEsser,
    required DialogueNoiseGateSpec noiseGate,
    required DialogueMasterLimiterSpec master,
  }) {
    final rumbleReductionDb = butterworthHighpassReductionDb(
      frequencyHz: rumbleReferenceHz,
      cutoffHz: dePlosive.cutoffHz,
      order: dePlosive.order,
    );
    final sibilanceReductionDb = deEsser.maxReductionDb;
    var snrImprovementDb = 0.0;
    if (profile.noiseFloorDb < noiseGate.thresholdDb) {
      snrImprovementDb += -noiseGate.rangeDb;
    }
    if (noiseGate.afftdnReductionDb > 0) {
      snrImprovementDb += noiseGate.afftdnReductionDb;
    }
    final projectedLufs = profile.integratedLufs + master.compressorMakeupDb;
    final estimatedOutputLufs = math.min(master.targetLufs, projectedLufs);
    final projectedPeak = profile.truePeakDbTp + master.compressorMakeupDb;
    final estimatedOutputTruePeakDbTp = math.min(
      master.truePeakCeilingDbTp,
      projectedPeak,
    );
    return DialogueImprovementEstimate(
      estimatedSnrImprovementDb: snrImprovementDb,
      estimatedRumbleReductionDb: rumbleReductionDb,
      estimatedSibilanceReductionDb: sibilanceReductionDb,
      estimatedOutputLufs: estimatedOutputLufs,
      estimatedOutputTruePeakDbTp: estimatedOutputTruePeakDbTp,
    );
  }

  List<DialogueCleanupWarning> _warnings(DialogueDiagnosticProfile profile) {
    final warnings = <DialogueCleanupWarning>[];
    if (profile.truePeakDbTp >= clippingWarnDbTp) {
      warnings.add(DialogueCleanupWarning.severeClipping());
    }
    if (profile.integratedLufs - profile.noiseFloorDb < lowSnrDb) {
      warnings.add(DialogueCleanupWarning.veryLowSnr());
    }
    final rt60 = profile.reverbRt60Sec;
    if (rt60 != null && rt60 >= reverbWarnSec) {
      warnings.add(DialogueCleanupWarning.strongRoomReverb());
    }
    if (profile.lowFreqRumbleDb >= rumbleHighDb) {
      warnings.add(DialogueCleanupWarning.strongPlosives());
    }
    if (profile.sibilanceExcessDb >= sibilanceWarnDb) {
      warnings.add(DialogueCleanupWarning.strongSibilance());
    }
    return warnings;
  }
}
