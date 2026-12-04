/// Deterministic programme loudness conformity planner.
/// Web-safe: no dart:io.
library;

import 'loudness_conform_estimate.dart';
import 'loudness_conform_filter.dart';
import 'loudness_conform_input.dart';
import 'loudness_conform_plan.dart';
import 'loudness_conform_preset.dart';
import 'loudness_conform_preset_id.dart';
import 'loudness_conform_units.dart';
import 'loudness_conform_warning.dart';

/// Compiles already-measured programme loudness figures plus a
/// catalogued [LoudnessConformPreset] into a required gain, a
/// true-peak limiter threshold, estimated output metrics, bilingual
/// warnings, and deterministic FFmpeg `-af loudnorm=...` strings.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, and never imports dart:io.
///
/// Two-pass rule: a linear second pass with `measured_*` parameters
/// is more accurate than a one-pass dynamic `loudnorm`. This planner
/// always receives integrated / LRA / true-peak measurements, so
/// [LoudnessConformPlan.recommendTwoPass] is always true. The plan
/// also exposes a first-pass measurement filter (`print_format=json`)
/// so a caller can re-measure on the real file and rebuild the
/// second-pass string with [LoudnessConformFilterSpec.compileSecondPass].
final class LoudnessConformPlanner {
  const LoudnessConformPlanner();

  /// Plan conformity from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the catalog
  /// (default: [LoudnessConformPresetId.ebuR128Broadcast]).
  LoudnessConformPlan plan({
    required LoudnessConformInput input,
    LoudnessConformPreset? preset,
    LoudnessConformPresetId? presetId,
  }) {
    final target =
        preset ??
        LoudnessConformPreset.byId(
          presetId ?? LoudnessConformPresetId.ebuR128Broadcast,
        );
    final requiredGainDb = target.targetIntegratedLufs - input.integratedLufs;
    final predictedTruePeakDbTp = input.truePeakDbTp + requiredGainDb;
    final limiterRequired =
        predictedTruePeakDbTp >
        target.truePeakCeilingDbTp + loudnessConformEpsilonDb;
    final limiterThresholdDbTp = target.truePeakCeilingDbTp;
    final estimatedTruePeakDbTp = limiterRequired
        ? target.truePeakCeilingDbTp
        : predictedTruePeakDbTp;
    final estimatedLra = input.loudnessRangeLu > target.loudnormTargetLra
        ? target.loudnormTargetLra
        : input.loudnessRangeLu;
    final estimate = LoudnessConformEstimate(
      estimatedIntegratedLufs: target.targetIntegratedLufs,
      estimatedShortTermLufs: input.shortTermLufs + requiredGainDb,
      estimatedLoudnessRangeLu: estimatedLra,
      estimatedTruePeakDbTp: estimatedTruePeakDbTp,
    );
    final filter = LoudnessConformFilterSpec.compile(
      preset: target,
      measuredIntegratedLufs: input.integratedLufs,
      measuredLra: input.loudnessRangeLu,
      measuredTruePeakDbTp: input.truePeakDbTp,
      measuredThreshLufs: input.effectiveMeasuredThreshLufs,
      offset: input.effectiveOffset,
      linear: true,
    );
    return LoudnessConformPlan(
      preset: target,
      input: input,
      requiredGainDb: requiredGainDb,
      limiterRequired: limiterRequired,
      limiterThresholdDbTp: limiterThresholdDbTp,
      recommendTwoPass: true,
      estimate: estimate,
      warnings: _warnings(
        input: input,
        target: target,
        requiredGainDb: requiredGainDb,
        limiterRequired: limiterRequired,
      ),
      filter: filter,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  LoudnessConformPlan planPreset(
    LoudnessConformPresetId presetId, {
    required LoudnessConformInput input,
  }) {
    return plan(input: input, presetId: presetId);
  }

  List<LoudnessConformWarning> _warnings({
    required LoudnessConformInput input,
    required LoudnessConformPreset target,
    required double requiredGainDb,
    required bool limiterRequired,
  }) {
    final warnings = <LoudnessConformWarning>[];
    if (target.integratedInTolerance(input.integratedLufs) &&
        target.truePeakInTolerance(input.truePeakDbTp)) {
      warnings.add(LoudnessConformWarning.alreadyInWindow());
    }
    if (requiredGainDb <=
        loudnessConformLargeAttenuationDb + loudnessConformEpsilonDb) {
      warnings.add(LoudnessConformWarning.largeAttenuation());
    }
    if (requiredGainDb >=
        loudnessConformLargeBoostDb - loudnessConformEpsilonDb) {
      warnings.add(LoudnessConformWarning.largeBoost());
    }
    if (!target.loudnessRangeWithinCap(input.loudnessRangeLu)) {
      warnings.add(LoudnessConformWarning.lraExceedsCap());
    }
    if (limiterRequired) {
      warnings.add(LoudnessConformWarning.truePeakOvershoot());
    }
    return List<LoudnessConformWarning>.unmodifiable(warnings);
  }
}
