/// Planner input: sample rate, channels, duration, and optional
/// already-measured true-peak / clipping flags. Web-safe: no dart:io.
library;

import 'adeclip_units.dart';

/// Everything [AdeclipPlanner] needs to compile an `adeclip` graph.
/// The planner never reads the clock, never uses a RNG, and never
/// opens media. Optional [measuredTruePeak] and [clippingDetected]
/// are already measured by the caller; when the peak is omitted the
/// planner still plans a full-segment repair and never invents
/// clip-detection timestamps.
final class AdeclipInput {
  AdeclipInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    double? measuredTruePeak,
    this.clippingDetected,
  }) : durationSec = canonicalizeAdeclipDouble(durationSec),
       sampleRateHz = requireSampleRate(
         sampleRateHz ?? adeclipDefaultSampleRateHz,
       ),
       channelCount = requireChannelCount(
         channelCount ?? adeclipDefaultChannelCount,
       ),
       inputIndex = requireInputIndex(inputIndex ?? 0),
       measuredTruePeak = measuredTruePeak == null
           ? null
           : canonicalizeAdeclipDouble(measuredTruePeak) {
    _validate();
  }

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'measuredTruePeak',
    'clippingDetected',
  ];

  /// Duration of the audio bed, in seconds. Must be > 0.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Already-measured linear true peak, or null when unmeasured.
  /// The planner never invents a peak or a detection timestamp.
  final double? measuredTruePeak;

  /// Optional already-known clipping flag from the caller. Null
  /// means unspecified; the planner does not open media to decide.
  final bool? clippingDetected;

  /// True when the caller supplied an already-measured true peak.
  bool get hasMeasuredTruePeak => measuredTruePeak != null;

  void _validate() {
    requireInRange(durationSec, 'durationSec', adeclipEpsilon, adeclipTimeMax);
    final peak = measuredTruePeak;
    if (peak != null) {
      requireInRange(peak, 'measuredTruePeak', adeclipPeakAbsMin, adeclipPeakAbsMax);
    }
  }

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'measuredTruePeak': measuredTruePeak,
    'clippingDetected': clippingDetected,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AdeclipInput fromJson(Map<String, Object?> json) {
    return AdeclipInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      measuredTruePeak: optionalJsonFiniteArg(json, 'measuredTruePeak'),
      clippingDetected: optionalJsonBoolArg(json, 'clippingDetected'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AdeclipInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.measuredTruePeak == measuredTruePeak &&
        other.clippingDetected == clippingDetected;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    measuredTruePeak,
    clippingDetected,
  );
}
