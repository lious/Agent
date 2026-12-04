/// Deterministic standalone mains-hum notch planner.
/// Web-safe: no dart:io.
library;

import 'mains_hum_notch_error.dart';
import 'mains_hum_notch_filter.dart';
import 'mains_hum_notch_input.dart';
import 'mains_hum_notch_plan.dart';
import 'mains_hum_notch_preset.dart';
import 'mains_hum_notch_preset_id.dart';
import 'mains_hum_notch_units.dart';
import 'mains_hum_notch_warning.dart';

/// Plans a program-level `bandreject` mains-hum notch (or a
/// report-only / invalid-input no-op) on a single audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits `highpass`
/// / `lowpass` / `afftdn` / `deesser` / `equalizer` / `adeclick` /
/// `adeclip` / `acrossfade` / `afade` / `loudnorm` / `adelay` /
/// room-tone bed filters, never forges hum-detection timestamps,
/// never reads a dialogue-cleanup diagnostic profile, never calls
/// DialogueCleanupPlanner / stems / voice_enhance / fx_chain
/// planner APIs or RumbleHighpassPlanner / HissLowpassPlanner,
/// never reuses the occupied preset ids `outdoor_wind_rumble`,
/// `rumble_cut_*`, or `hiss_cut_*`, never silently emits a bare
/// default `bandreject`, and never emits the FFmpeg default of
/// 3000 Hz as a successful apply path. Finite fundamentals inside
/// a documented window but not exact 50.0 / 60.0 are clamped with
/// [MainsHumNotchWarning.frequencyClampedCode]. Values outside
/// both windows, including 0 / 55 / 3000 or non-finite values,
/// return an empty graph with
/// [MainsHumNotchError.invalidMainsFrequencyCode]. A resolved
/// fundamental that is not strictly below Nyquist returns an empty
/// graph with [MainsHumNotchError.frequencyAboveNyquistCode].
/// Out-of-band harmonics are omitted with
/// [MainsHumNotchWarning.harmonicAboveNyquistCode]. The planner
/// itself never launches FFmpeg.
final class MainsHumNotchPlanner {
  const MainsHumNotchPlanner();

  /// Plan a mains-hum notch from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [MainsHumNotchPresetId.humNotch50]).
  MainsHumNotchPlan plan({
    required MainsHumNotchInput input,
    MainsHumNotchPreset? preset,
    MainsHumNotchPresetId? presetId,
  }) {
    final target =
        preset ??
        MainsHumNotchPreset.byId(presetId ?? MainsHumNotchPresetId.humNotch50);

    final geometryError = _geometryError(input);
    if (geometryError != null) {
      return _empty(
        target: target,
        input: input,
        requestedFundamentalHz: input.fundamentalHz ?? target.fundamentalHz,
        appliedFundamentalHz: 0.0,
        requestedIncludeOddHarmonics:
            input.includeOddHarmonics ?? target.includeOddHarmonics,
        appliedIncludeOddHarmonics: false,
        appliedNotchFrequencies: const <double>[],
        appliedWidth: 0.0,
        appliedMix: 0.0,
        warnings: const <MainsHumNotchWarning>[],
        error: geometryError,
      );
    }

    if (target.reportsOnly) {
      return _empty(
        target: target,
        input: input,
        requestedFundamentalHz: target.fundamentalHz,
        appliedFundamentalHz: 0.0,
        requestedIncludeOddHarmonics: target.includeOddHarmonics,
        appliedIncludeOddHarmonics: target.includeOddHarmonics,
        appliedNotchFrequencies: const <double>[],
        appliedWidth: target.width,
        appliedMix: target.mix,
        warnings: <MainsHumNotchWarning>[
          MainsHumNotchWarning.reportOnlyNoFilter(),
        ],
        error: null,
      );
    }

    final requestedFundamental = input.fundamentalHz ?? target.fundamentalHz;
    final appliedFundamental = resolvedMainsFundamentalHz(requestedFundamental);
    if (appliedFundamental == null) {
      return _empty(
        target: target,
        input: input,
        requestedFundamentalHz: requestedFundamental,
        appliedFundamentalHz: 0.0,
        requestedIncludeOddHarmonics:
            input.includeOddHarmonics ?? target.includeOddHarmonics,
        appliedIncludeOddHarmonics: false,
        appliedNotchFrequencies: const <double>[],
        appliedWidth: 0.0,
        appliedMix: 0.0,
        warnings: const <MainsHumNotchWarning>[],
        error: MainsHumNotchError.invalidMainsFrequency(
          requestedFundamentalHz: requestedFundamental,
        ),
      );
    }

    if (!isStrictlyBelowNyquist(appliedFundamental, input.sampleRateHz)) {
      return _empty(
        target: target,
        input: input,
        requestedFundamentalHz: requestedFundamental,
        appliedFundamentalHz: 0.0,
        requestedIncludeOddHarmonics:
            input.includeOddHarmonics ?? target.includeOddHarmonics,
        appliedIncludeOddHarmonics: false,
        appliedNotchFrequencies: const <double>[],
        appliedWidth: 0.0,
        appliedMix: 0.0,
        warnings: const <MainsHumNotchWarning>[],
        error: MainsHumNotchError.frequencyAboveNyquist(
          fundamentalHz: appliedFundamental,
          sampleRateHz: input.sampleRateHz,
        ),
      );
    }

    final warnings = <MainsHumNotchWarning>[];
    if (!isExactResolvedFundamental(requestedFundamental, appliedFundamental)) {
      warnings.add(
        MainsHumNotchWarning.frequencyClamped(
          requestedFundamentalHz: requestedFundamental,
          appliedFundamentalHz: appliedFundamental,
        ),
      );
    }

    final includeOddHarmonics =
        input.includeOddHarmonics ?? target.includeOddHarmonics;
    final catalogNotches = includeOddHarmonics
        ? catalogOddHarmonicNotches(appliedFundamental)
        : <double>[appliedFundamental];
    final emitted = notchesBelowNyquist(catalogNotches, input.sampleRateHz);
    final omitted = [
      for (final frequency in catalogNotches)
        if (!emitted.contains(frequency)) frequency,
    ];
    if (omitted.isNotEmpty) {
      warnings.add(
        MainsHumNotchWarning.harmonicAboveNyquist(
          fundamentalHz: appliedFundamental,
          omittedHz: omitted,
          emittedHz: emitted,
          sampleRateHz: input.sampleRateHz,
        ),
      );
    }

    final filter = MainsHumNotchFilterSpec.compile(
      notchHz: emitted,
      inputIndex: input.inputIndex,
      sampleRateHz: input.sampleRateHz,
    );
    return MainsHumNotchPlan(
      preset: target,
      input: input,
      requestedFundamentalHz: requestedFundamental,
      appliedFundamentalHz: appliedFundamental,
      requestedIncludeOddHarmonics: includeOddHarmonics,
      appliedIncludeOddHarmonics: includeOddHarmonics,
      appliedNotchFrequencies: emitted,
      appliedWidth: mainsHumNotchWidth,
      appliedMix: mainsHumNotchMix,
      warnings: _warningsInCanonicalOrder(warnings),
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
      error: null,
    );
  }

  static MainsHumNotchError? _geometryError(MainsHumNotchInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return MainsHumNotchError.invalidSampleRate(
        sampleRateHz: input.sampleRateHz,
      );
    }
    if (!isValidChannelCount(input.channelCount)) {
      return MainsHumNotchError.invalidChannelCount(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return MainsHumNotchError.invalidDuration(durationSec: input.durationSec);
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return MainsHumNotchError.invalidInputIndex(inputIndex: input.inputIndex);
    }
    return null;
  }

  static MainsHumNotchPlan _empty({
    required MainsHumNotchPreset target,
    required MainsHumNotchInput input,
    required double requestedFundamentalHz,
    required double appliedFundamentalHz,
    required bool requestedIncludeOddHarmonics,
    required bool appliedIncludeOddHarmonics,
    required List<double> appliedNotchFrequencies,
    required double appliedWidth,
    required double appliedMix,
    required List<MainsHumNotchWarning> warnings,
    required MainsHumNotchError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return MainsHumNotchPlan(
      preset: target,
      input: input,
      requestedFundamentalHz: requestedFundamentalHz,
      appliedFundamentalHz: appliedFundamentalHz,
      requestedIncludeOddHarmonics: requestedIncludeOddHarmonics,
      appliedIncludeOddHarmonics: appliedIncludeOddHarmonics,
      appliedNotchFrequencies: appliedNotchFrequencies,
      appliedWidth: appliedWidth,
      appliedMix: appliedMix,
      warnings: warnings,
      filter: MainsHumNotchFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }

  static List<MainsHumNotchWarning> _warningsInCanonicalOrder(
    List<MainsHumNotchWarning> warnings,
  ) {
    final byCode = <String, MainsHumNotchWarning>{
      for (final warning in warnings) warning.code: warning,
    };
    final ordered = <MainsHumNotchWarning>[];
    for (final code in MainsHumNotchWarning.canonicalCodeOrder) {
      final warning = byCode.remove(code);
      if (warning != null) ordered.add(warning);
    }
    ordered.addAll(byCode.values);
    return ordered;
  }
}
