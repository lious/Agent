/// Deterministic standalone hiss lowpass planner.
/// Web-safe: no dart:io.
library;

import 'hiss_lowpass_error.dart';
import 'hiss_lowpass_filter.dart';
import 'hiss_lowpass_input.dart';
import 'hiss_lowpass_plan.dart';
import 'hiss_lowpass_preset.dart';
import 'hiss_lowpass_preset_id.dart';
import 'hiss_lowpass_units.dart';
import 'hiss_lowpass_warning.dart';

/// Plans a program-level `lowpass` hiss cut (or a report-only /
/// invalid-input no-op) on a single audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits `highpass`
/// / `afftdn` / `deesser` / `adeclick` / `adeclip` / `acrossfade` /
/// `afade` / `loudnorm` / `adelay` / room-tone bed filters, never
/// forges hiss detection timestamps, never reads a dialogue-cleanup
/// diagnostic profile, never calls DialogueCleanupPlanner / stems /
/// voice_enhance / fx_chain planner APIs or RumbleHighpassPlanner,
/// never reuses the occupied preset id `outdoor_wind_rumble` or
/// rumble ids `rumble_cut_40` / `rumble_cut_80` / `rumble_cut_120`,
/// and never silently emits `lowpass=f=0` or the FFmpeg default of
/// 500 Hz as a successful apply path. Finite cutoffs outside the
/// session's applied hiss range are clamped with
/// [HissLowpassWarning.cutoffClampedCode]. Zero or non-finite
/// cutoffs return an empty graph with
/// [HissLowpassError.invalidCutoffCode]. Sessions whose
/// Nyquist-safe cap is below 6000 Hz return an empty graph with
/// [HissLowpassError.nyquistBelowHissRangeCode]. The planner itself
/// never launches FFmpeg.
final class HissLowpassPlanner {
  const HissLowpassPlanner();

  /// Plan a hiss lowpass from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [HissLowpassPresetId.hissCut8k]).
  HissLowpassPlan plan({
    required HissLowpassInput input,
    HissLowpassPreset? preset,
    HissLowpassPresetId? presetId,
  }) {
    final target =
        preset ??
        HissLowpassPreset.byId(
          presetId ?? HissLowpassPresetId.hissCut8k,
        );

    final geometryError = _geometryError(input);
    if (geometryError != null) {
      return _empty(
        target: target,
        input: input,
        requestedCutoffHz: input.cutoffHz ?? target.cutoffHz,
        appliedCutoffHz: 0.0,
        requestedPoles: input.poles ?? target.poles,
        appliedPoles: 0,
        requestedMix: input.mix ?? target.mix,
        appliedMix: 0.0,
        warnings: const <HissLowpassWarning>[],
        error: geometryError,
      );
    }

    if (target.reportsOnly) {
      return _empty(
        target: target,
        input: input,
        requestedCutoffHz: target.cutoffHz,
        appliedCutoffHz: 0.0,
        requestedPoles: target.poles,
        appliedPoles: target.poles,
        requestedMix: target.mix,
        appliedMix: target.mix,
        warnings: <HissLowpassWarning>[
          HissLowpassWarning.reportOnlyNoFilter(),
        ],
        error: null,
      );
    }

    final requestedCutoff = input.cutoffHz ?? target.cutoffHz;
    if (!requestedCutoff.isFinite || requestedCutoff <= 0) {
      return _empty(
        target: target,
        input: input,
        requestedCutoffHz: requestedCutoff,
        appliedCutoffHz: 0.0,
        requestedPoles: input.poles ?? target.poles,
        appliedPoles: 0,
        requestedMix: input.mix ?? target.mix,
        appliedMix: 0.0,
        warnings: const <HissLowpassWarning>[],
        error: HissLowpassError.invalidCutoff(
          requestedCutoffHz: requestedCutoff,
        ),
      );
    }

    if (nyquistBelowHissRange(input.sampleRateHz)) {
      return _empty(
        target: target,
        input: input,
        requestedCutoffHz: requestedCutoff,
        appliedCutoffHz: 0.0,
        requestedPoles: input.poles ?? target.poles,
        appliedPoles: 0,
        requestedMix: input.mix ?? target.mix,
        appliedMix: 0.0,
        warnings: const <HissLowpassWarning>[],
        error: HissLowpassError.nyquistBelowHissRange(
          sampleRateHz: input.sampleRateHz,
        ),
      );
    }

    final appliedCutoff = clampCutoffHz(requestedCutoff, input.sampleRateHz);
    final warnings = <HissLowpassWarning>[];
    if (!nearlyEqual(requestedCutoff, appliedCutoff)) {
      warnings.add(
        HissLowpassWarning.cutoffClamped(
          requestedCutoffHz: requestedCutoff,
          appliedCutoffHz: appliedCutoff,
          sampleRateHz: input.sampleRateHz,
        ),
      );
    }

    final requestedPoles = input.poles ?? target.poles;
    if (!isLegalPoles(requestedPoles)) {
      return _empty(
        target: target,
        input: input,
        requestedCutoffHz: requestedCutoff,
        appliedCutoffHz: 0.0,
        requestedPoles: requestedPoles,
        appliedPoles: 0,
        requestedMix: input.mix ?? target.mix,
        appliedMix: 0.0,
        warnings: const <HissLowpassWarning>[],
        error: HissLowpassError.invalidPoles(requestedPoles: requestedPoles),
      );
    }

    final requestedMix = input.mix ?? target.mix;
    if (!requestedMix.isFinite) {
      return _empty(
        target: target,
        input: input,
        requestedCutoffHz: requestedCutoff,
        appliedCutoffHz: 0.0,
        requestedPoles: requestedPoles,
        appliedPoles: 0,
        requestedMix: requestedMix,
        appliedMix: 0.0,
        warnings: const <HissLowpassWarning>[],
        error: HissLowpassError.invalidMix(requestedMix: requestedMix),
      );
    }

    final appliedMix = clampMix(requestedMix);
    if (!nearlyEqual(requestedMix, appliedMix)) {
      warnings.add(
        HissLowpassWarning.mixClamped(
          requestedMix: requestedMix,
          appliedMix: appliedMix,
        ),
      );
    }

    final filter = HissLowpassFilterSpec.compile(
      cutoffHz: appliedCutoff,
      poles: requestedPoles,
      mix: appliedMix,
      inputIndex: input.inputIndex,
      sampleRateHz: input.sampleRateHz,
    );
    return HissLowpassPlan(
      preset: target,
      input: input,
      requestedCutoffHz: requestedCutoff,
      appliedCutoffHz: appliedCutoff,
      requestedPoles: requestedPoles,
      appliedPoles: requestedPoles,
      requestedMix: requestedMix,
      appliedMix: appliedMix,
      warnings: _warningsInCanonicalOrder(warnings),
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
      error: null,
    );
  }

  static HissLowpassError? _geometryError(HissLowpassInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return HissLowpassError.invalidSampleRate(
        sampleRateHz: input.sampleRateHz,
      );
    }
    if (!isValidChannelCount(input.channelCount)) {
      return HissLowpassError.invalidChannelCount(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return HissLowpassError.invalidDuration(
        durationSec: input.durationSec,
      );
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return HissLowpassError.invalidInputIndex(
        inputIndex: input.inputIndex,
      );
    }
    return null;
  }

  static HissLowpassPlan _empty({
    required HissLowpassPreset target,
    required HissLowpassInput input,
    required double requestedCutoffHz,
    required double appliedCutoffHz,
    required int requestedPoles,
    required int appliedPoles,
    required double requestedMix,
    required double appliedMix,
    required List<HissLowpassWarning> warnings,
    required HissLowpassError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return HissLowpassPlan(
      preset: target,
      input: input,
      requestedCutoffHz: requestedCutoffHz,
      appliedCutoffHz: appliedCutoffHz,
      requestedPoles: requestedPoles,
      appliedPoles: appliedPoles,
      requestedMix: requestedMix,
      appliedMix: appliedMix,
      warnings: warnings,
      filter: HissLowpassFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }

  static List<HissLowpassWarning> _warningsInCanonicalOrder(
    List<HissLowpassWarning> warnings,
  ) {
    final byCode = <String, HissLowpassWarning>{
      for (final warning in warnings) warning.code: warning,
    };
    final ordered = <HissLowpassWarning>[];
    for (final code in HissLowpassWarning.canonicalCodeOrder) {
      final warning = byCode.remove(code);
      if (warning != null) ordered.add(warning);
    }
    ordered.addAll(byCode.values);
    return ordered;
  }
}
