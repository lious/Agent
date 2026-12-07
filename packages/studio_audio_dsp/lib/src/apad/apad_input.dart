/// Planner input: sample rate, channels, program duration, and
/// optional caller-declared `pad_dur` / `whole_dur`.
/// Web-safe: no dart:io.
library;

import 'apad_units.dart';

/// Everything [ApadPlanner] needs to compile an `apad` graph. The
/// planner never reads the clock, never uses a RNG, never opens
/// media, and never guesses a pad from a loudness, stereo-widen,
/// or ducking profile. Optional [padDur] or [wholeDur] overrides
/// the catalogued preset when non-null. A missing pad declaration
/// with no preset, or [padDur] equal to 0, is a structured
/// `insufficientApadSpec` rather than a silent pad. Declaring both
/// [padDur] and [wholeDur] is `invalidApadSpec`.
///
/// Session geometry is applied by the planner as structured
/// errors, not by silently rewriting this input. Invalid values
/// are therefore stored as given so the planner can return an
/// empty graph plus a clear error code. Out-of-range values are
/// never clamped.
final class ApadInput {
  ApadInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    double? padDur,
    double? wholeDur,
  }) : durationSec = canonicalizeIfFinite(durationSec),
       sampleRateHz = sampleRateHz ?? apadDefaultSampleRateHz,
       channelCount = channelCount ?? apadDefaultChannelCount,
       inputIndex = inputIndex ?? 0,
       padDur = padDur == null ? null : canonicalizeIfFinite(padDur),
       wholeDur = wholeDur == null ? null : canonicalizeIfFinite(wholeDur);

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'padDur',
    'wholeDur',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0 for
  /// a successful plan; invalid values become a structured error.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional seconds of silence to append. When null the
  /// catalogued apply-preset `pad_dur` is used, provided a pad
  /// preset was selected. `pad_dur=0` is identity, not an apply
  /// success. Negative / non-finite values are not clamped.
  final double? padDur;

  /// Optional target total duration in seconds. When null the
  /// catalogued apply-preset `whole_dur` is used, provided a whole
  /// preset was selected. Values ≤ source duration are not clamped.
  final double? wholeDur;

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'padDur': padDur,
    'wholeDur': wholeDur,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ApadInput fromJson(Map<String, Object?> json) {
    return ApadInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      padDur: optionalJsonFiniteArg(json, 'padDur'),
      wholeDur: optionalJsonFiniteArg(json, 'wholeDur'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ApadInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.padDur == padDur &&
        other.wholeDur == wholeDur;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    padDur,
    wholeDur,
  );
}
