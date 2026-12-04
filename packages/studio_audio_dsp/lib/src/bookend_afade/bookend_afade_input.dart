/// Planner input: sample rate, channels, program duration, and
/// optional fade / curve overrides. Web-safe: no dart:io.
library;

import 'bookend_afade_curve.dart';
import 'bookend_afade_units.dart';

/// Everything [BookendAfadePlanner] needs to compile an `afade`
/// bookend graph. The planner never reads the clock, never uses a
/// RNG, and never opens media. Optional [fadeInSec], [fadeOutSec],
/// and [curve] override the preset defaults when non-null. The
/// planner never invents fade-detection timestamps.
final class BookendAfadeInput {
  BookendAfadeInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    double? fadeInSec,
    double? fadeOutSec,
    this.curve,
  }) : durationSec = canonicalizeBookendAfadeDouble(durationSec),
       sampleRateHz = requireSampleRate(
         sampleRateHz ?? bookendAfadeDefaultSampleRateHz,
       ),
       channelCount = requireChannelCount(
         channelCount ?? bookendAfadeDefaultChannelCount,
       ),
       inputIndex = requireInputIndex(inputIndex ?? 0),
       fadeInSec = fadeInSec == null
           ? null
           : canonicalizeBookendAfadeDouble(fadeInSec),
       fadeOutSec = fadeOutSec == null
           ? null
           : canonicalizeBookendAfadeDouble(fadeOutSec) {
    _validate();
  }

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'fadeInSec',
    'fadeOutSec',
    'curve',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional fade-in override in seconds. When null the preset is used.
  final double? fadeInSec;

  /// Optional fade-out override in seconds. When null the preset is used.
  final double? fadeOutSec;

  /// Optional curve override. When null the preset curve is used.
  final BookendAfadeCurve? curve;

  void _validate() {
    requireInRange(
      durationSec,
      'durationSec',
      bookendAfadeEpsilon,
      bookendAfadeTimeMax,
    );
    final fadeIn = fadeInSec;
    if (fadeIn != null) {
      requireInRange(
        fadeIn,
        'fadeInSec',
        bookendAfadeTimeMin,
        bookendAfadeTimeMax,
      );
    }
    final fadeOut = fadeOutSec;
    if (fadeOut != null) {
      requireInRange(
        fadeOut,
        'fadeOutSec',
        bookendAfadeTimeMin,
        bookendAfadeTimeMax,
      );
    }
  }

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'fadeInSec': fadeInSec,
    'fadeOutSec': fadeOutSec,
    'curve': curve?.id,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static BookendAfadeInput fromJson(Map<String, Object?> json) {
    final curveRaw = json['curve'];
    return BookendAfadeInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      fadeInSec: optionalJsonFiniteArg(json, 'fadeInSec'),
      fadeOutSec: optionalJsonFiniteArg(json, 'fadeOutSec'),
      curve: curveRaw == null
          ? null
          : BookendAfadeCurve.fromId(requireJsonStringArg(json, 'curve')),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BookendAfadeInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.fadeInSec == fadeInSec &&
        other.fadeOutSec == fadeOutSec &&
        other.curve == curve;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    fadeInSec,
    fadeOutSec,
    curve,
  );
}
