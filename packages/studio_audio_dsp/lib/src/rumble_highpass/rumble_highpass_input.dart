/// Planner input: sample rate, channels, program duration, and
/// optional cutoff / poles / mix overrides. Web-safe: no dart:io.
library;

import 'rumble_highpass_units.dart';

/// Everything [RumbleHighpassPlanner] needs to compile a `highpass`
/// graph. The planner never reads the clock, never uses a RNG, never
/// opens media, never forges rumble-detection timestamps, and never
/// reads a dialogue-cleanup diagnostic profile. Optional [cutoffHz],
/// [poles], or [mix] override the preset defaults when non-null.
///
/// Session geometry and cutoff / poles / mix range policy are applied
/// by the planner as structured errors or clamp warnings, not by
/// silently rewriting this input. Invalid values are therefore
/// stored as given so the planner can return an empty graph plus a
/// clear error code.
final class RumbleHighpassInput {
  RumbleHighpassInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    double? cutoffHz,
    this.poles,
    double? mix,
  }) : durationSec = canonicalizeIfFinite(durationSec),
       sampleRateHz = sampleRateHz ?? rumbleHighpassDefaultSampleRateHz,
       channelCount = channelCount ?? rumbleHighpassDefaultChannelCount,
       inputIndex = inputIndex ?? 0,
       cutoffHz = canonicalizeOptionalIfFinite(cutoffHz),
       mix = canonicalizeOptionalIfFinite(mix);

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'cutoffHz',
    'poles',
    'mix',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0 for
  /// a successful plan; invalid values become a structured error.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional cutoff override, in Hertz. When null the preset cutoff
  /// is used. Range policy (clamp of finite values outside
  /// [20, 200] Hz, refusal of `<= 0` or non-finite values) is
  /// applied by the planner.
  final double? cutoffHz;

  /// Optional pole-count override. When null the preset (default 2)
  /// is used. Only 1 or 2 are legal; any other value is a structured
  /// error.
  final int? poles;

  /// Optional mix override in 0..1. When null the preset (default
  /// 1.0) is used. Finite out-of-range values are clamped with a
  /// warning; non-finite values are a structured error.
  final double? mix;

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'cutoffHz': cutoffHz,
    'poles': poles,
    'mix': mix,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RumbleHighpassInput fromJson(Map<String, Object?> json) {
    return RumbleHighpassInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      cutoffHz: optionalJsonFiniteOrNonFiniteArg(json, 'cutoffHz'),
      poles: optionalJsonIntArg(json, 'poles'),
      mix: optionalJsonFiniteOrNonFiniteArg(json, 'mix'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RumbleHighpassInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.cutoffHz == cutoffHz &&
        other.poles == poles &&
        other.mix == mix;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    cutoffHz,
    poles,
    mix,
  );
}
