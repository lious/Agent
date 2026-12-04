/// Deterministic standalone de-emphasis planner.
/// Web-safe: no dart:io.
library;

import 'aemphasis_error.dart';
import 'aemphasis_filter.dart';
import 'aemphasis_input.dart';
import 'aemphasis_plan.dart';
import 'aemphasis_preset.dart';
import 'aemphasis_preset_id.dart';
import 'aemphasis_units.dart';
import 'aemphasis_warning.dart';

/// Plans a program-level `aemphasis` de-emphasis (or a
/// report-only / invalid-input no-op) on a single audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `highpass` / `lowpass` / `treble` / `bass` / `equalizer` /
/// `firequalizer` / `bandreject` / `asubcut` / `loudnorm` /
/// `dialoguenhance` / `adeclick` / `adeclip` / `acrossfade` /
/// `afade` / `adelay` / room-tone bed filters, never forges
/// emphasis-detection timestamps, never reads a
/// dialogue-cleanup or loudness profile to guess the curve,
/// never calls DialogueCleanupPlanner / stems / voice_enhance /
/// fx_chain planner APIs or RumbleHighpassPlanner /
/// HissLowpassPlanner / MainsHumNotchPlanner, never reuses the
/// occupied preset ids `outdoor_wind_rumble`, `rumble_cut_*`,
/// `hiss_cut_*`, or `hum_notch_*`, never silently emits a bare
/// default `aemphasis`, never emits `enable=` or `level_in` /
/// `level_out`, and never emits `mode=production` as a
/// successful apply path. Unknown or empty types return an
/// empty graph with
/// [AemphasisError.invalidEmphasisTypeCode]. Missing or
/// insufficient type/mode declarations return an empty graph
/// with [AemphasisError.insufficientEmphasisSpecCode]. An
/// explicit production mode returns an empty graph with
/// [AemphasisError.productionModeUnsupportedCode]. The planner
/// itself never launches FFmpeg.
final class AemphasisPlanner {
  const AemphasisPlanner();

  /// Plan a de-emphasis curve from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [AemphasisPresetId.deemphCd]).
  AemphasisPlan plan({
    required AemphasisInput input,
    AemphasisPreset? preset,
    AemphasisPresetId? presetId,
  }) {
    final target =
        preset ?? AemphasisPreset.byId(presetId ?? AemphasisPresetId.deemphCd);

    final requestedType = _requestedToken(input.type, target.type);
    final requestedMode = _requestedToken(input.mode, target.mode);

    final geometryError = _geometryError(input);
    if (geometryError != null) {
      return _empty(
        target: target,
        input: input,
        requestedType: requestedType,
        appliedType: '',
        requestedMode: requestedMode,
        appliedMode: '',
        warnings: const <AemphasisWarning>[],
        error: geometryError,
      );
    }

    if (target.reportsOnly) {
      final echoedType = _echoedToken(input.type, aemphasisDefaultType);
      final echoedMode = _echoedToken(input.mode, aemphasisDefaultMode);
      return _empty(
        target: target,
        input: input,
        requestedType: echoedType,
        appliedType: echoedType,
        requestedMode: echoedMode,
        appliedMode: echoedMode,
        warnings: <AemphasisWarning>[
          AemphasisWarning.reportOnlyNoFilter(
            echoedType: echoedType,
            echoedMode: echoedMode,
          ),
        ],
        error: null,
      );
    }

    final typeOverride = input.type != null;
    final modeOverride = input.mode != null;
    if (typeOverride || modeOverride) {
      final trimmedType = (input.type ?? '').trim();
      final trimmedMode = (input.mode ?? '').trim();
      if (trimmedType.isEmpty || !isAcceptedApplyType(trimmedType)) {
        return _empty(
          target: target,
          input: input,
          requestedType: requestedType,
          appliedType: '',
          requestedMode: requestedMode,
          appliedMode: '',
          warnings: const <AemphasisWarning>[],
          error: AemphasisError.invalidEmphasisType(
            requestedType: input.type ?? '',
          ),
        );
      }
      if (trimmedMode.isEmpty ||
          (!isReproductionMode(trimmedMode) &&
              !isProductionMode(trimmedMode))) {
        return _empty(
          target: target,
          input: input,
          requestedType: requestedType,
          appliedType: '',
          requestedMode: requestedMode,
          appliedMode: '',
          warnings: const <AemphasisWarning>[],
          error: AemphasisError.insufficientEmphasisSpec(
            requestedType: input.type,
            requestedMode: input.mode,
          ),
        );
      }
      if (isProductionMode(trimmedMode)) {
        return _empty(
          target: target,
          input: input,
          requestedType: requestedType,
          appliedType: '',
          requestedMode: requestedMode,
          appliedMode: '',
          warnings: const <AemphasisWarning>[],
          error: AemphasisError.productionModeUnsupported(
            requestedType: trimmedType,
            requestedMode: trimmedMode,
          ),
        );
      }
      return _apply(
        target: target,
        input: input,
        requestedType: requestedType,
        appliedType: trimmedType,
        requestedMode: requestedMode,
        appliedMode: trimmedMode,
      );
    }

    return _apply(
      target: target,
      input: input,
      requestedType: requestedType,
      appliedType: target.type,
      requestedMode: requestedMode,
      appliedMode: target.mode,
    );
  }

  static String _requestedToken(String? override, String fallback) {
    return override ?? fallback;
  }

  static String _echoedToken(String? declared, String documentedDefault) {
    if (declared == null || declared.trim().isEmpty) {
      return documentedDefault;
    }
    return declared.trim();
  }

  static AemphasisError? _geometryError(AemphasisInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return AemphasisError.invalidSampleRate(sampleRateHz: input.sampleRateHz);
    }
    if (!isValidChannelCount(input.channelCount)) {
      return AemphasisError.invalidChannelCount(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return AemphasisError.invalidDuration(durationSec: input.durationSec);
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return AemphasisError.invalidInputIndex(inputIndex: input.inputIndex);
    }
    return null;
  }

  static AemphasisPlan _apply({
    required AemphasisPreset target,
    required AemphasisInput input,
    required String requestedType,
    required String appliedType,
    required String requestedMode,
    required String appliedMode,
  }) {
    final filter = AemphasisFilterSpec.compile(
      type: appliedType,
      mode: appliedMode,
      inputIndex: input.inputIndex,
    );
    return AemphasisPlan(
      preset: target,
      input: input,
      requestedType: requestedType,
      appliedType: appliedType,
      requestedMode: requestedMode,
      appliedMode: appliedMode,
      warnings: const <AemphasisWarning>[],
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
      error: null,
    );
  }

  static AemphasisPlan _empty({
    required AemphasisPreset target,
    required AemphasisInput input,
    required String requestedType,
    required String appliedType,
    required String requestedMode,
    required String appliedMode,
    required List<AemphasisWarning> warnings,
    required AemphasisError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return AemphasisPlan(
      preset: target,
      input: input,
      requestedType: requestedType,
      appliedType: appliedType,
      requestedMode: requestedMode,
      appliedMode: appliedMode,
      warnings: warnings,
      filter: AemphasisFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }
}
