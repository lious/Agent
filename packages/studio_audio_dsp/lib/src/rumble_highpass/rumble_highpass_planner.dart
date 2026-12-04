/// Deterministic standalone rumble highpass planner.
/// Web-safe: no dart:io.
library;

import 'rumble_highpass_error.dart';
import 'rumble_highpass_filter.dart';
import 'rumble_highpass_input.dart';
import 'rumble_highpass_plan.dart';
import 'rumble_highpass_preset.dart';
import 'rumble_highpass_preset_id.dart';
import 'rumble_highpass_units.dart';
import 'rumble_highpass_warning.dart';

/// Plans a program-level `highpass` rumble cut (or a report-only /
/// invalid-input no-op) on a single audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits `afftdn` /
/// `adeclick` / `adeclip` / `acrossfade` / `afade` / `loudnorm` /
/// `adelay` / `lowpass` / room-tone bed filters, never forges rumble
/// detection timestamps, never reads a dialogue-cleanup diagnostic
/// profile, never calls DialogueCleanupPlanner / stems /
/// voice_enhance / fx_chain planner APIs, never reuses the occupied
/// preset id `outdoor_wind_rumble`, and never silently emits
/// `highpass=f=0` or the FFmpeg default of 3000 Hz as a successful
/// apply path. Finite cutoffs outside [20, 200] Hz are clamped with
/// [RumbleHighpassWarning.cutoffClampedCode]. Zero or non-finite
/// cutoffs return an empty graph with
/// [RumbleHighpassError.invalidCutoffCode]. The planner itself never
/// launches FFmpeg.
final class RumbleHighpassPlanner {
  const RumbleHighpassPlanner();

  /// Plan a rumble highpass from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [RumbleHighpassPresetId.rumbleCut40]).
  RumbleHighpassPlan plan({
    required RumbleHighpassInput input,
    RumbleHighpassPreset? preset,
    RumbleHighpassPresetId? presetId,
  }) {
    final target =
        preset ??
        RumbleHighpassPreset.byId(
          presetId ?? RumbleHighpassPresetId.rumbleCut40,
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
        warnings: const <RumbleHighpassWarning>[],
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
        warnings: <RumbleHighpassWarning>[
          RumbleHighpassWarning.reportOnlyNoFilter(),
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
        warnings: const <RumbleHighpassWarning>[],
        error: RumbleHighpassError.invalidCutoff(
          requestedCutoffHz: requestedCutoff,
        ),
      );
    }

    final appliedCutoff = clampCutoffHz(requestedCutoff);
    final warnings = <RumbleHighpassWarning>[];
    if (!nearlyEqual(requestedCutoff, appliedCutoff)) {
      warnings.add(
        RumbleHighpassWarning.cutoffClamped(
          requestedCutoffHz: requestedCutoff,
          appliedCutoffHz: appliedCutoff,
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
        warnings: const <RumbleHighpassWarning>[],
        error: RumbleHighpassError.invalidPoles(requestedPoles: requestedPoles),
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
        warnings: const <RumbleHighpassWarning>[],
        error: RumbleHighpassError.invalidMix(requestedMix: requestedMix),
      );
    }

    final appliedMix = clampMix(requestedMix);
    if (!nearlyEqual(requestedMix, appliedMix)) {
      warnings.add(
        RumbleHighpassWarning.mixClamped(
          requestedMix: requestedMix,
          appliedMix: appliedMix,
        ),
      );
    }

    final filter = RumbleHighpassFilterSpec.compile(
      cutoffHz: appliedCutoff,
      poles: requestedPoles,
      mix: appliedMix,
      inputIndex: input.inputIndex,
    );
    return RumbleHighpassPlan(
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

  static RumbleHighpassError? _geometryError(RumbleHighpassInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return RumbleHighpassError.invalidSampleRate(
        sampleRateHz: input.sampleRateHz,
      );
    }
    if (!isValidChannelCount(input.channelCount)) {
      return RumbleHighpassError.invalidChannelCount(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return RumbleHighpassError.invalidDuration(
        durationSec: input.durationSec,
      );
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return RumbleHighpassError.invalidInputIndex(
        inputIndex: input.inputIndex,
      );
    }
    return null;
  }

  static RumbleHighpassPlan _empty({
    required RumbleHighpassPreset target,
    required RumbleHighpassInput input,
    required double requestedCutoffHz,
    required double appliedCutoffHz,
    required int requestedPoles,
    required int appliedPoles,
    required double requestedMix,
    required double appliedMix,
    required List<RumbleHighpassWarning> warnings,
    required RumbleHighpassError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return RumbleHighpassPlan(
      preset: target,
      input: input,
      requestedCutoffHz: requestedCutoffHz,
      appliedCutoffHz: appliedCutoffHz,
      requestedPoles: requestedPoles,
      appliedPoles: appliedPoles,
      requestedMix: requestedMix,
      appliedMix: appliedMix,
      warnings: warnings,
      filter: RumbleHighpassFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }

  static List<RumbleHighpassWarning> _warningsInCanonicalOrder(
    List<RumbleHighpassWarning> warnings,
  ) {
    final byCode = <String, RumbleHighpassWarning>{
      for (final warning in warnings) warning.code: warning,
    };
    final ordered = <RumbleHighpassWarning>[];
    for (final code in RumbleHighpassWarning.canonicalCodeOrder) {
      final warning = byCode.remove(code);
      if (warning != null) ordered.add(warning);
    }
    ordered.addAll(byCode.values);
    return ordered;
  }
}
