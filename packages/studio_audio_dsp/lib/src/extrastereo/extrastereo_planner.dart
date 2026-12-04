/// Deterministic standalone stereo-widen planner.
/// Web-safe: no dart:io.
library;

import 'extrastereo_error.dart';
import 'extrastereo_filter.dart';
import 'extrastereo_input.dart';
import 'extrastereo_plan.dart';
import 'extrastereo_preset.dart';
import 'extrastereo_preset_id.dart';
import 'extrastereo_units.dart';
import 'extrastereo_warning.dart';

/// Plans a program-level `extrastereo` stereo widen (or a
/// report-only / invalid-input / insufficient-spec no-op) on a
/// single stereo audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `stereowiden` / `crossfeed` / `bs2b` / `stereotools` /
/// `dialoguenhance` / `aemphasis` / `highpass` / `lowpass` /
/// `bandreject` / `loudnorm` / `adeclick` / `adeclip` /
/// `acrossfade` / `afade` / `adelay` / room-tone bed filters,
/// never forges detection timestamps, never reads a
/// dialogue-cleanup, loudness, or de-emphasis profile to guess
/// `m`, never calls AemphasisPlanner / DialogueCleanupPlanner /
/// stems / voice_enhance / fx_chain planner APIs or
/// RumbleHighpassPlanner / HissLowpassPlanner /
/// MainsHumNotchPlanner, never reuses the occupied preset ids
/// `deemph_*`, `outdoor_wind_rumble`, `rumble_cut_*`,
/// `hiss_cut_*`, or `hum_notch_*`, never silently emits a bare
/// default `extrastereo`, never emits `enable=`, never writes
/// `c=true`, never clamps an out-of-window `m`, and never
/// treats `m=1` or a missing `m` with no preset as already
/// widened. Non-stereo layouts (mono, 2.1, 5.1, and others)
/// return an empty graph with
/// [ExtrastereoError.unsupportedChannelLayoutCode]. Missing
/// `m` with no preset, or `m=1`, returns an empty graph with
/// [ExtrastereoError.insufficientExtrastereoSpecCode]. Invalid
/// `m` values return an empty graph with
/// [ExtrastereoError.invalidExtrastereoSpecCode]. The planner
/// itself never launches FFmpeg.
final class ExtrastereoPlanner {
  const ExtrastereoPlanner();

  /// Plan a stereo widen from [input] and an optional preset.
  ///
  /// When both [preset] and [presetId] are omitted, the caller
  /// must supply a legal `m` in `1 < m ≤ 10`. A missing `m`
  /// with no preset is [ExtrastereoError.insufficientExtrastereoSpecCode],
  /// not a silent default widen. When a legal custom `m` is
  /// supplied without a preset, [ExtrastereoPreset.stereoWidenMild]
  /// is attached as the plan carrier; the compiled graph still
  /// uses the caller-declared `m`.
  ExtrastereoPlan plan({
    required ExtrastereoInput input,
    ExtrastereoPreset? preset,
    ExtrastereoPresetId? presetId,
  }) {
    final explicitlySelectedPreset = preset != null || presetId != null;
    final target =
        preset ??
        ExtrastereoPreset.byId(
          presetId ?? ExtrastereoPresetId.stereoWidenMild,
        );

    final requestedM = input.m ?? (explicitlySelectedPreset ? target.m : null);
    const requestedC = extrastereoDefaultC;

    final geometryError = _geometryError(input);
    if (geometryError != null) {
      return _empty(
        target: target,
        input: input,
        requestedM: requestedM,
        appliedM: null,
        requestedC: requestedC,
        appliedC: null,
        warnings: const <ExtrastereoWarning>[],
        error: geometryError,
      );
    }

    if (target.reportsOnly) {
      final echoedM = input.m ?? extrastereoDefaultM;
      const echoedC = extrastereoDefaultC;
      return _empty(
        target: target,
        input: input,
        requestedM: echoedM,
        appliedM: echoedM,
        requestedC: echoedC,
        appliedC: echoedC,
        warnings: <ExtrastereoWarning>[
          ExtrastereoWarning.reportOnlyNoFilter(
            echoedM: echoedM,
            echoedC: echoedC,
            channelCount: input.channelCount,
          ),
        ],
        error: null,
      );
    }

    if (input.m == null && !explicitlySelectedPreset) {
      return _empty(
        target: target,
        input: input,
        requestedM: requestedM,
        appliedM: null,
        requestedC: requestedC,
        appliedC: null,
        warnings: const <ExtrastereoWarning>[],
        error: ExtrastereoError.insufficientExtrastereoSpec(
          requestedM: input.m,
        ),
      );
    }

    final candidate = input.m ?? target.m;
    if (isIdentityM(candidate)) {
      return _empty(
        target: target,
        input: input,
        requestedM: requestedM,
        appliedM: null,
        requestedC: requestedC,
        appliedC: null,
        warnings: const <ExtrastereoWarning>[],
        error: ExtrastereoError.insufficientExtrastereoSpec(
          requestedM: candidate,
        ),
      );
    }
    if (isInvalidM(candidate)) {
      return _empty(
        target: target,
        input: input,
        requestedM: requestedM,
        appliedM: null,
        requestedC: requestedC,
        appliedC: null,
        warnings: const <ExtrastereoWarning>[],
        error: ExtrastereoError.invalidExtrastereoSpec(requestedM: candidate),
      );
    }

    return _apply(
      target: target,
      input: input,
      requestedM: requestedM,
      appliedM: candidate,
      requestedC: requestedC,
      appliedC: extrastereoDefaultC,
    );
  }

  static ExtrastereoError? _geometryError(ExtrastereoInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return ExtrastereoError.invalidSampleRate(
        sampleRateHz: input.sampleRateHz,
      );
    }
    if (!isValidChannelCount(input.channelCount)) {
      return ExtrastereoError.invalidChannelCount(
        channelCount: input.channelCount,
      );
    }
    if (!isStereoChannelCount(input.channelCount)) {
      return ExtrastereoError.unsupportedChannelLayout(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return ExtrastereoError.invalidDuration(durationSec: input.durationSec);
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return ExtrastereoError.invalidInputIndex(inputIndex: input.inputIndex);
    }
    return null;
  }

  static ExtrastereoPlan _apply({
    required ExtrastereoPreset target,
    required ExtrastereoInput input,
    required double? requestedM,
    required double appliedM,
    required int? requestedC,
    required int appliedC,
  }) {
    final filter = ExtrastereoFilterSpec.compile(
      m: appliedM,
      inputIndex: input.inputIndex,
    );
    return ExtrastereoPlan(
      preset: target,
      input: input,
      requestedM: requestedM,
      appliedM: appliedM,
      requestedC: requestedC,
      appliedC: appliedC,
      warnings: const <ExtrastereoWarning>[],
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
      error: null,
    );
  }

  static ExtrastereoPlan _empty({
    required ExtrastereoPreset target,
    required ExtrastereoInput input,
    required double? requestedM,
    required double? appliedM,
    required int? requestedC,
    required int? appliedC,
    required List<ExtrastereoWarning> warnings,
    required ExtrastereoError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return ExtrastereoPlan(
      preset: target,
      input: input,
      requestedM: requestedM,
      appliedM: appliedM,
      requestedC: requestedC,
      appliedC: appliedC,
      warnings: warnings,
      filter: ExtrastereoFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }
}
