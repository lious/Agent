/// Deterministic standalone dynaudnorm planner.
/// Web-safe: no dart:io.
library;

import 'dynaudnorm_error.dart';
import 'dynaudnorm_filter.dart';
import 'dynaudnorm_input.dart';
import 'dynaudnorm_plan.dart';
import 'dynaudnorm_preset.dart';
import 'dynaudnorm_preset_id.dart';
import 'dynaudnorm_units.dart';
import 'dynaudnorm_warning.dart';

/// Plans a program-level `dynaudnorm` dynamic loudness
/// normalization (or a report-only / invalid-input /
/// insufficient-spec no-op) on a single mono or stereo audio
/// stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `loudnorm` / `alimiter` / `asoftclip` / `speechnorm` /
/// `silenceremove` / `extrastereo` / `aemphasis` / `highpass` /
/// `lowpass` / `bandreject` / `adeclick` / `adeclip` /
/// `acrossfade` / `afade` / `adelay`, never forges detection
/// timestamps, never reads a loudness, stereo-widen, or
/// de-emphasis profile to guess a window, never calls
/// ExtrastereoPlanner / AemphasisPlanner /
/// DialogueCleanupPlanner / stems / voice_enhance / fx_chain
/// planner APIs, never reuses occupied preset ids, never
/// silently emits a bare default `dynaudnorm`, never emits
/// `enable=` / `channels` / `overlap` / `curve`, never writes
/// boolean `true` spellings, never clamps an out-of-range or
/// even window, never changes sample rate or channel count,
/// and never treats a missing window or peak specification
/// with no preset as already normalized. Unsupported layouts
/// (for example 5.1) return an empty graph with
/// [DynaudnormError.unsupportedChannelLayoutCode]. Missing
/// window or peak (or maxgain) with no preset returns an empty
/// graph with [DynaudnormError.insufficientDynaudnormSpecCode].
/// Invalid values return an empty graph with
/// [DynaudnormError.invalidDynaudnormSpecCode]. The planner
/// itself never launches FFmpeg.
final class DynaudnormPlanner {
  const DynaudnormPlanner();

  /// Plan a dynaudnorm apply from [input] and an optional preset.
  ///
  /// When both [preset] and [presetId] are omitted, the caller
  /// must supply a complete legal window, peak, and maxgain.
  /// A missing window or peak specification with no preset is
  /// [DynaudnormError.insufficientDynaudnormSpecCode], not a
  /// silent default normalize. When a legal custom
  /// specification is supplied without a preset,
  /// [DynaudnormPreset.dynaudnormMild] is attached as the plan
  /// carrier; the compiled graph still uses the caller-declared
  /// values. The workbench default suggestion is
  /// `dynaudnorm_mild`.
  DynaudnormPlan plan({
    required DynaudnormInput input,
    DynaudnormPreset? preset,
    DynaudnormPresetId? presetId,
  }) {
    final explicitlySelectedPreset = preset != null || presetId != null;
    final target =
        preset ??
        DynaudnormPreset.byId(
          presetId ?? DynaudnormPresetId.dynaudnormMild,
        );

    final requestedFramelen =
        input.framelen ?? (explicitlySelectedPreset ? target.framelen : null);
    final requestedGausssize =
        input.gausssize ??
        (explicitlySelectedPreset ? target.gausssize : null);
    final requestedPeak =
        input.peak ?? (explicitlySelectedPreset ? target.peak : null);
    final requestedMaxgain =
        input.maxgain ?? (explicitlySelectedPreset ? target.maxgain : null);
    final requestedTargetrms =
        input.targetrms ??
        (explicitlySelectedPreset ? target.targetrms : null);

    final geometryError = _geometryError(input);
    if (geometryError != null) {
      return _empty(
        target: target,
        input: input,
        requestedFramelen: requestedFramelen,
        appliedFramelen: null,
        requestedGausssize: requestedGausssize,
        appliedGausssize: null,
        requestedPeak: requestedPeak,
        appliedPeak: null,
        requestedMaxgain: requestedMaxgain,
        appliedMaxgain: null,
        requestedTargetrms: requestedTargetrms,
        appliedTargetrms: null,
        warnings: const <DynaudnormWarning>[],
        error: geometryError,
      );
    }

    if (target.reportsOnly) {
      final echoedFramelen = input.framelen ?? target.framelen;
      final echoedGausssize = input.gausssize ?? target.gausssize;
      final echoedPeak = input.peak ?? target.peak;
      final echoedMaxgain = input.maxgain ?? target.maxgain;
      final echoedTargetrms = input.targetrms ?? target.targetrms;
      return _empty(
        target: target,
        input: input,
        requestedFramelen: echoedFramelen,
        appliedFramelen: echoedFramelen,
        requestedGausssize: echoedGausssize,
        appliedGausssize: echoedGausssize,
        requestedPeak: echoedPeak,
        appliedPeak: echoedPeak,
        requestedMaxgain: echoedMaxgain,
        appliedMaxgain: echoedMaxgain,
        requestedTargetrms: echoedTargetrms,
        appliedTargetrms: echoedTargetrms,
        warnings: <DynaudnormWarning>[
          DynaudnormWarning.reportOnlyNoFilter(
            echoedFramelen: echoedFramelen,
            echoedGausssize: echoedGausssize,
            echoedPeak: echoedPeak,
            echoedMaxgain: echoedMaxgain,
            channelCount: input.channelCount,
          ),
        ],
        error: null,
      );
    }

    final hasWindow = requestedFramelen != null && requestedGausssize != null;
    final hasPeak = requestedPeak != null;
    final hasMaxgain = requestedMaxgain != null;
    if (!explicitlySelectedPreset && (!hasWindow || !hasPeak || !hasMaxgain)) {
      return _empty(
        target: target,
        input: input,
        requestedFramelen: requestedFramelen,
        appliedFramelen: null,
        requestedGausssize: requestedGausssize,
        appliedGausssize: null,
        requestedPeak: requestedPeak,
        appliedPeak: null,
        requestedMaxgain: requestedMaxgain,
        appliedMaxgain: null,
        requestedTargetrms: requestedTargetrms,
        appliedTargetrms: null,
        warnings: const <DynaudnormWarning>[],
        error: DynaudnormError.insufficientDynaudnormSpec(
          requestedFramelen: input.framelen,
          requestedGausssize: input.gausssize,
          requestedPeak: input.peak,
          requestedMaxgain: input.maxgain,
        ),
      );
    }

    final candidateFramelen = input.framelen ?? target.framelen;
    final candidateGausssize = input.gausssize ?? target.gausssize;
    final candidatePeak = input.peak ?? target.peak;
    final candidateMaxgain = input.maxgain ?? target.maxgain;
    final candidateTargetrms = input.targetrms ?? target.targetrms;
    final candidateCompress = input.compress ?? target.compress;
    final candidateThreshold = input.threshold ?? target.threshold;

    if (!isLegalFramelen(candidateFramelen) ||
        !isLegalGausssize(candidateGausssize) ||
        !isLegalPeak(candidatePeak) ||
        !isLegalMaxgain(candidateMaxgain) ||
        !isLegalTargetrms(candidateTargetrms) ||
        !isLegalCompress(candidateCompress) ||
        !isLegalThreshold(candidateThreshold)) {
      return _empty(
        target: target,
        input: input,
        requestedFramelen: requestedFramelen,
        appliedFramelen: null,
        requestedGausssize: requestedGausssize,
        appliedGausssize: null,
        requestedPeak: requestedPeak,
        appliedPeak: null,
        requestedMaxgain: requestedMaxgain,
        appliedMaxgain: null,
        requestedTargetrms: requestedTargetrms,
        appliedTargetrms: null,
        warnings: const <DynaudnormWarning>[],
        error: DynaudnormError.invalidDynaudnormSpec(
          requestedFramelen: candidateFramelen,
          requestedGausssize: candidateGausssize,
          requestedPeak: candidatePeak,
          requestedMaxgain: candidateMaxgain,
          requestedTargetrms: candidateTargetrms,
          requestedCompress: candidateCompress,
          requestedThreshold: candidateThreshold,
        ),
      );
    }

    return _apply(
      target: target,
      input: input,
      requestedFramelen: requestedFramelen,
      appliedFramelen: candidateFramelen,
      requestedGausssize: requestedGausssize,
      appliedGausssize: candidateGausssize,
      requestedPeak: requestedPeak,
      appliedPeak: candidatePeak,
      requestedMaxgain: requestedMaxgain,
      appliedMaxgain: candidateMaxgain,
      requestedTargetrms: requestedTargetrms ?? candidateTargetrms,
      appliedTargetrms: candidateTargetrms,
      appliedCompress: candidateCompress,
      appliedThreshold: candidateThreshold,
    );
  }

  static DynaudnormError? _geometryError(DynaudnormInput input) {
    if (!isValidSampleRate(input.sampleRateHz)) {
      return DynaudnormError.invalidSampleRate(
        sampleRateHz: input.sampleRateHz,
      );
    }
    if (!isValidChannelCount(input.channelCount)) {
      return DynaudnormError.invalidChannelCount(
        channelCount: input.channelCount,
      );
    }
    if (!isSupportedChannelLayout(input.channelCount)) {
      return DynaudnormError.unsupportedChannelLayout(
        channelCount: input.channelCount,
      );
    }
    if (!isValidDurationSec(input.durationSec)) {
      return DynaudnormError.invalidDuration(durationSec: input.durationSec);
    }
    if (!isValidInputIndex(input.inputIndex)) {
      return DynaudnormError.invalidInputIndex(inputIndex: input.inputIndex);
    }
    return null;
  }

  static DynaudnormPlan _apply({
    required DynaudnormPreset target,
    required DynaudnormInput input,
    required int? requestedFramelen,
    required int appliedFramelen,
    required int? requestedGausssize,
    required int appliedGausssize,
    required double? requestedPeak,
    required double appliedPeak,
    required double? requestedMaxgain,
    required double appliedMaxgain,
    required double? requestedTargetrms,
    required double appliedTargetrms,
    required double appliedCompress,
    required double appliedThreshold,
  }) {
    final filter = DynaudnormFilterSpec.compile(
      framelen: appliedFramelen,
      gausssize: appliedGausssize,
      peak: appliedPeak,
      maxgain: appliedMaxgain,
      targetrms: appliedTargetrms,
      coupling: dynaudnormDefaultCoupling,
      correctdc: dynaudnormDefaultCorrectDc,
      altboundary: dynaudnormDefaultAltboundary,
      compress: appliedCompress,
      threshold: appliedThreshold,
      inputIndex: input.inputIndex,
    );
    return DynaudnormPlan(
      preset: target,
      input: input,
      requestedFramelen: requestedFramelen,
      appliedFramelen: appliedFramelen,
      requestedGausssize: requestedGausssize,
      appliedGausssize: appliedGausssize,
      requestedPeak: requestedPeak,
      appliedPeak: appliedPeak,
      requestedMaxgain: requestedMaxgain,
      appliedMaxgain: appliedMaxgain,
      requestedTargetrms: requestedTargetrms,
      appliedTargetrms: appliedTargetrms,
      warnings: const <DynaudnormWarning>[],
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
      error: null,
    );
  }

  static DynaudnormPlan _empty({
    required DynaudnormPreset target,
    required DynaudnormInput input,
    required int? requestedFramelen,
    required int? appliedFramelen,
    required int? requestedGausssize,
    required int? appliedGausssize,
    required double? requestedPeak,
    required double? appliedPeak,
    required double? requestedMaxgain,
    required double? appliedMaxgain,
    required double? requestedTargetrms,
    required double? appliedTargetrms,
    required List<DynaudnormWarning> warnings,
    required DynaudnormError? error,
  }) {
    final expected = isValidDurationSec(input.durationSec)
        ? input.durationSec
        : 0.0;
    return DynaudnormPlan(
      preset: target,
      input: input,
      requestedFramelen: requestedFramelen,
      appliedFramelen: appliedFramelen,
      requestedGausssize: requestedGausssize,
      appliedGausssize: appliedGausssize,
      requestedPeak: requestedPeak,
      appliedPeak: appliedPeak,
      requestedMaxgain: requestedMaxgain,
      appliedMaxgain: appliedMaxgain,
      requestedTargetrms: requestedTargetrms,
      appliedTargetrms: appliedTargetrms,
      warnings: warnings,
      filter: DynaudnormFilterSpec.empty(),
      expectedOutputDurationSec: expected,
      error: error,
    );
  }
}
