/// Deterministic standalone program-silence-pad planner.
/// Web-safe: no dart:io.
library;

import 'apad_error.dart';
import 'apad_filter.dart';
import 'apad_input.dart';
import 'apad_plan.dart';
import 'apad_preset.dart';
import 'apad_preset_id.dart';
import 'apad_units.dart';
import 'apad_warning.dart';

/// Plans a program-level `apad` silence pad (or a report-only /
/// invalid-input / insufficient-spec no-op) on a single mono or
/// stereo audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `loudnorm` / `dynaudnorm` / `alimiter` / `atrim` /
/// `extrastereo` / `aemphasis` / `enable=` / `pad_len` /
/// `whole_len` / `packet_size`, never forges detection
/// timestamps, never reads a loudness, stereo-widen, or ducking
/// profile to guess a pad, never calls DynaudnormPlanner /
/// ExtrastereoPlanner / DialogueCleanupPlanner / stems /
/// voice_enhance / fx_chain planner APIs, never reuses occupied
/// preset ids, never silently emits a bare default `apad`, never
/// mixes `pad_dur` and `whole_dur` in one graph, never clamps an
/// out-of-range value, never changes sample rate or channel
/// count, and never treats a missing pad declaration or
/// `pad_dur=0` as already padded. Unsupported layouts (for
/// example 5.1) return an empty graph with
/// [ApadError.unsupportedChannelLayoutCode]. Missing pad with no
/// preset, or `pad_dur=0`, returns an empty graph with
/// [ApadError.insufficientApadSpecCode]. Invalid values return an
/// empty graph with [ApadError.invalidApadSpecCode]. The planner
/// itself never launches FFmpeg.
final class ApadPlanner {
  const ApadPlanner();

  /// Plan a program-silence pad from [input] and an optional preset.
  ///
  /// When both [preset] and [presetId] are omitted, the caller
  /// must supply a legal `pad_dur` (>0) or `whole_dur` (> source).
  /// A missing pad declaration with no preset is
  /// [ApadError.insufficientApadSpecCode], not a silent default
  /// pad. When a legal custom specification is supplied without a
  /// preset, [ApadPreset.apad1s] (pad path) or
  /// [ApadPreset.apadWhole4s] (whole path) is attached as the plan
  /// carrier; the compiled graph still uses the caller-declared
  /// values. The workbench default suggestion is `apad_1s`.
  ApadPlan plan({
    required ApadInput input,
    ApadPreset? preset,
    ApadPresetId? presetId,
  }) {
    final explicitlySelectedPreset = preset != null || presetId != null;
    final target =
        preset ??
        ApadPreset.byId(presetId ?? ApadPresetId.apad1s);

    final hasCallerPad = input.padDur != null;
    final hasCallerWhole = input.wholeDur != null;

    double? requestedPadDur = input.padDur;
    double? requestedWholeDur = input.wholeDur;
    if (!hasCallerPad && !hasCallerWhole && explicitlySelectedPreset) {
      if (target.usesPadDur) {
        requestedPadDur = target.padDur;
      } else if (target.usesWholeDur) {
        requestedWholeDur = target.wholeDur;
      }
    }

    final geometryError = _geometryError(input);
    if (geometryError != null) {
      return _empty(
        target: target,
        input: input,
        requestedPadDur: requestedPadDur,
        appliedPadDur: null,
        requestedWholeDur: requestedWholeDur,
        appliedWholeDur: null,
        warnings: const <ApadWarning>[],
        error: geometryError,
      );
    }

    if (target.reportsOnly) {
      return _empty(
        target: target,
        input: input,
        requestedPadDur: input.padDur,
        appliedPadDur: input.padDur,
        requestedWholeDur: input.wholeDur,
        appliedWholeDur: input.wholeDur,
        warnings: <ApadWarning>[
          ApadWarning.reportOnlyNoFilter(
            echoedPadDur: input.padDur,
            echoedWholeDur: input.wholeDur,
            sourceDurationSec: input.durationSec,
            channelCount: input.channelCount,
          ),
        ],
        error: null,
      );
    }

    if (hasCallerPad && hasCallerWhole) {
      return _empty(
        target: target,
        input: input,
        requestedPadDur: requestedPadDur,
        appliedPadDur: null,
        requestedWholeDur: requestedWholeDur,
        appliedWholeDur: null,
        warnings: const <ApadWarning>[],
        error: ApadError.invalidApadSpec(
          requestedPadDur: input.padDur,
          requestedWholeDur: input.wholeDur,
          sourceDurationSec: input.durationSec,
        ),
      );
    }

    if (!hasCallerPad && !hasCallerWhole && !explicitlySelectedPreset) {
      return _empty(
        target: target,
        input: input,
        requestedPadDur: requestedPadDur,
        appliedPadDur: null,
        requestedWholeDur: requestedWholeDur,
        appliedWholeDur: null,
        warnings: const <ApadWarning>[],
        error: ApadError.insufficientApadSpec(
          requestedPadDur: input.padDur,
          requestedWholeDur: input.wholeDur,
        ),
      );
    }

    // Resolve apply mode: caller override wins; otherwise catalogued
    // preset mode. Declaring only whole_dur with an apad_1s preset
    // (or only pad_dur with apad_whole_4s) still compiles the
    // caller-declared key and keeps the selected preset as carrier.
    final usePadPath = hasCallerPad ||
        (!hasCallerWhole &&
            explicitlySelectedPreset &&
            target.usesPadDur);
    final useWholePath = hasCallerWhole ||
        (!hasCallerPad &&
            explicitlySelectedPreset &&
            target.usesWholeDur);

    if (usePadPath) {
      final candidate = input.padDur ?? target.padDur!;
      if (isIdentityPadDur(candidate)) {
        return _empty(
          target: hasCallerPad && !explicitlySelectedPreset
              ? ApadPreset.apad1s
              : target,
          input: input,
          requestedPadDur: requestedPadDur ?? candidate,
          appliedPadDur: null,
          requestedWholeDur: requestedWholeDur,
          appliedWholeDur: null,
          warnings: const <ApadWarning>[],
          error: ApadError.insufficientApadSpec(
            requestedPadDur: candidate,
            requestedWholeDur: input.wholeDur,
          ),
        );
      }
      if (isInvalidPadDur(candidate)) {
        return _empty(
          target: hasCallerPad && !explicitlySelectedPreset
              ? ApadPreset.apad1s
              : target,
          input: input,
          requestedPadDur: requestedPadDur ?? candidate,
          appliedPadDur: null,
          requestedWholeDur: requestedWholeDur,
          appliedWholeDur: null,
          warnings: const <ApadWarning>[],
          error: ApadError.invalidApadSpec(
            requestedPadDur: candidate,
            requestedWholeDur: input.wholeDur,
            sourceDurationSec: input.durationSec,
          ),
        );
      }
      final expected = expectedDurationForPadDur(
        input.durationSec,
        candidate,
      );
      if (!isValidDurationSec(expected)) {
        return _empty(
          target: hasCallerPad && !explicitlySelectedPreset
              ? ApadPreset.apad1s
              : target,
          input: input,
          requestedPadDur: requestedPadDur ?? candidate,
          appliedPadDur: null,
          requestedWholeDur: requestedWholeDur,
          appliedWholeDur: null,
          warnings: const <ApadWarning>[],
          error: ApadError.invalidApadSpec(
            requestedPadDur: candidate,
            requestedWholeDur: input.wholeDur,
            sourceDurationSec: input.durationSec,
          ),
        );
      }
      final carrier =
          explicitlySelectedPreset ? target : ApadPreset.apad1s;
      return _applyPad(
        target: carrier,
        input: input,
        requestedPadDur: requestedPadDur ?? candidate,
        appliedPadDur: candidate,
        requestedWholeDur: requestedWholeDur,
        expectedOutputDurationSec: expected,
      );
    }

    if (useWholePath) {
      final candidate = input.wholeDur ?? target.wholeDur!;
      if (isInvalidWholeDur(candidate, input.durationSec)) {
        return _empty(
          target: hasCallerWhole && !explicitlySelectedPreset
              ? ApadPreset.apadWhole4s
              : target,
          input: input,
          requestedPadDur: requestedPadDur,
          appliedPadDur: null,
          requestedWholeDur: requestedWholeDur ?? candidate,
          appliedWholeDur: null,
          warnings: const <ApadWarning>[],
          error: ApadError.invalidApadSpec(
            requestedPadDur: input.padDur,
            requestedWholeDur: candidate,
            sourceDurationSec: input.durationSec,
          ),
        );
      }
      final carrier =
          explicitlySelectedPreset ? target : ApadPreset.apadWhole4s;
      return _applyWhole(
        target: carrier,
        input: input,
        requestedPadDur: requestedPadDur,
        requestedWholeDur: requestedWholeDur ?? candidate,
        appliedWholeDur: candidate,
      );
    }

    // Unreachable when the catalog is well-formed; keep a defensive
    // insufficient path.
    assert(usePadPath || useWholePath);
    return _empty(
      target: target,
      input: input,
      requestedPadDur: requestedPadDur,
      appliedPadDur: null,
      requestedWholeDur: requestedWholeDur,
      appliedWholeDur: null,
      warnings: const <ApadWarning>[],
      error: ApadError.insufficientApadSpec(
        requestedPadDur: input.padDur,
        requestedWholeDur: input.wholeDur,
      ),
    );
  }

  static ApadError? _geometryError(ApadInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return ApadError.invalidSampleRate(sampleRateHz: input.sampleRateHz);
    }
    if (!isValidChannelCount(input.channelCount)) {
      return ApadError.invalidChannelCount(channelCount: input.channelCount);
    }
    if (!isSupportedChannelLayout(input.channelCount)) {
      return ApadError.unsupportedChannelLayout(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return ApadError.invalidDuration(durationSec: input.durationSec);
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return ApadError.invalidInputIndex(inputIndex: input.inputIndex);
    }
    return null;
  }

  static ApadPlan _applyPad({
    required ApadPreset target,
    required ApadInput input,
    required double? requestedPadDur,
    required double appliedPadDur,
    required double? requestedWholeDur,
    required double expectedOutputDurationSec,
  }) {
    final filter = ApadFilterSpec.compilePadDur(
      padDur: appliedPadDur,
      inputIndex: input.inputIndex,
    );
    return ApadPlan(
      preset: target,
      input: input,
      requestedPadDur: requestedPadDur,
      appliedPadDur: appliedPadDur,
      requestedWholeDur: requestedWholeDur,
      appliedWholeDur: null,
      warnings: const <ApadWarning>[],
      filter: filter,
      expectedOutputDurationSec: expectedOutputDurationSec,
      error: null,
    );
  }

  static ApadPlan _applyWhole({
    required ApadPreset target,
    required ApadInput input,
    required double? requestedPadDur,
    required double? requestedWholeDur,
    required double appliedWholeDur,
  }) {
    final filter = ApadFilterSpec.compileWholeDur(
      wholeDur: appliedWholeDur,
      sourceDurationSec: input.durationSec,
      inputIndex: input.inputIndex,
    );
    return ApadPlan(
      preset: target,
      input: input,
      requestedPadDur: requestedPadDur,
      appliedPadDur: null,
      requestedWholeDur: requestedWholeDur,
      appliedWholeDur: appliedWholeDur,
      warnings: const <ApadWarning>[],
      filter: filter,
      expectedOutputDurationSec: appliedWholeDur,
      error: null,
    );
  }

  static ApadPlan _empty({
    required ApadPreset target,
    required ApadInput input,
    required double? requestedPadDur,
    required double? appliedPadDur,
    required double? requestedWholeDur,
    required double? appliedWholeDur,
    required List<ApadWarning> warnings,
    required ApadError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return ApadPlan(
      preset: target,
      input: input,
      requestedPadDur: requestedPadDur,
      appliedPadDur: appliedPadDur,
      requestedWholeDur: requestedWholeDur,
      appliedWholeDur: appliedWholeDur,
      warnings: warnings,
      filter: ApadFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }
}
