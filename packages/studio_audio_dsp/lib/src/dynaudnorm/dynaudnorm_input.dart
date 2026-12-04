/// Planner input: sample rate, channels, program duration, and
/// optional caller-declared window / peak / gain.
/// Web-safe: no dart:io.
library;

import 'dynaudnorm_units.dart';

/// Everything [DynaudnormPlanner] needs to compile a
/// `dynaudnorm` graph. The planner never reads the clock, never
/// uses a RNG, never opens media, and never guesses a window
/// from a loudness, stereo-widen, or de-emphasis profile.
/// Optional [framelen], [gausssize], [peak], and [maxgain]
/// override the catalogued preset when non-null. A missing
/// window or peak specification with no preset is a structured
/// `insufficientDynaudnormSpec` rather than a silent normalize.
/// Optional [targetrms], [compress], and [threshold] default
/// to the catalogued zeros when omitted on an apply path.
///
/// Session geometry is applied by the planner as structured
/// errors, not by silently rewriting this input. Invalid values
/// are therefore stored as given so the planner can return an
/// empty graph plus a clear error code. Out-of-range values are
/// never clamped.
final class DynaudnormInput {
  DynaudnormInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    this.framelen,
    this.gausssize,
    double? peak,
    double? maxgain,
    double? targetrms,
    double? compress,
    double? threshold,
  }) : durationSec = canonicalizeIfFinite(durationSec),
       sampleRateHz = sampleRateHz ?? dynaudnormDefaultSampleRateHz,
       channelCount = channelCount ?? dynaudnormDefaultChannelCount,
       inputIndex = inputIndex ?? 0,
       peak = peak == null ? null : canonicalizeIfFinite(peak),
       maxgain = maxgain == null ? null : canonicalizeIfFinite(maxgain),
       targetrms = targetrms == null ? null : canonicalizeIfFinite(targetrms),
       compress = compress == null ? null : canonicalizeIfFinite(compress),
       threshold = threshold == null ? null : canonicalizeIfFinite(threshold);

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'framelen',
    'gausssize',
    'peak',
    'maxgain',
    'targetrms',
    'compress',
    'threshold',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0 for
  /// a successful plan; invalid values become a structured error.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional frame length in milliseconds. When null the
  /// catalogued apply-preset value is used, provided a preset
  /// was selected. Values outside 10–8000 are not clamped.
  final int? framelen;

  /// Optional Gaussian window size. When null the catalogued
  /// apply-preset value is used, provided a preset was selected.
  /// Must be odd and in 3–301 when declared; even or out-of-range
  /// values are not clamped.
  final int? gausssize;

  /// Optional target peak. When null the catalogued apply-preset
  /// value is used, provided a preset was selected. Values
  /// outside 0–1 are not clamped.
  final double? peak;

  /// Optional max amplification. When null the catalogued
  /// apply-preset value is used, provided a preset was selected.
  /// Values outside 1–100 are not clamped.
  final double? maxgain;

  /// Optional target RMS, 0–1. When null the catalogued default
  /// `0` is used on an apply path.
  final double? targetrms;

  /// Optional compress factor, 0–30. When null the catalogued
  /// default `0` is used on an apply path.
  final double? compress;

  /// Optional threshold, 0–1. When null the catalogued default
  /// `0` is used on an apply path.
  final double? threshold;

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'framelen': framelen,
    'gausssize': gausssize,
    'peak': peak,
    'maxgain': maxgain,
    'targetrms': targetrms,
    'compress': compress,
    'threshold': threshold,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DynaudnormInput fromJson(Map<String, Object?> json) {
    return DynaudnormInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      framelen: optionalJsonIntArg(json, 'framelen'),
      gausssize: optionalJsonIntArg(json, 'gausssize'),
      peak: optionalJsonFiniteArg(json, 'peak'),
      maxgain: optionalJsonFiniteArg(json, 'maxgain'),
      targetrms: optionalJsonFiniteArg(json, 'targetrms'),
      compress: optionalJsonFiniteArg(json, 'compress'),
      threshold: optionalJsonFiniteArg(json, 'threshold'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DynaudnormInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.framelen == framelen &&
        other.gausssize == gausssize &&
        other.peak == peak &&
        other.maxgain == maxgain &&
        other.targetrms == targetrms &&
        other.compress == compress &&
        other.threshold == threshold;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    framelen,
    gausssize,
    peak,
    maxgain,
    targetrms,
    compress,
    threshold,
  );
}
