/// Planner input: sample rate, channels, program duration, and
/// optional caller-declared difference coefficient `m`.
/// Web-safe: no dart:io.
library;

import 'extrastereo_units.dart';

/// Everything [ExtrastereoPlanner] needs to compile an
/// `extrastereo` graph. The planner never reads the clock, never
/// uses a RNG, never opens media, and never guesses `m` from a
/// dialogue-cleanup, loudness, or de-emphasis profile. Optional
/// [m] overrides the catalogued preset when non-null. A missing
/// [m] with no preset, or [m] equal to 1, is a structured
/// `insufficientExtrastereoSpec` rather than a silent widen.
///
/// Session geometry is applied by the planner as structured
/// errors, not by silently rewriting this input. Invalid values
/// are therefore stored as given so the planner can return an
/// empty graph plus a clear error code. Out-of-window [m] values
/// are never clamped.
final class ExtrastereoInput {
  ExtrastereoInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    double? m,
  }) : durationSec = canonicalizeIfFinite(durationSec),
       sampleRateHz = sampleRateHz ?? extrastereoDefaultSampleRateHz,
       channelCount = channelCount ?? extrastereoDefaultChannelCount,
       inputIndex = inputIndex ?? 0,
       m = m == null ? null : canonicalizeIfFinite(m);

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'm',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0 for
  /// a successful plan; invalid values become a structured error.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional difference-coefficient override. When null the
  /// catalogued apply-preset `m` is used, provided a preset was
  /// selected. `m=1` is identity, not an apply success. Values
  /// outside `1 < m ≤ 10` are not clamped.
  final double? m;

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'm': m,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ExtrastereoInput fromJson(Map<String, Object?> json) {
    return ExtrastereoInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      m: optionalJsonFiniteArg(json, 'm'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ExtrastereoInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.m == m;
  }

  @override
  int get hashCode =>
      Object.hash(sampleRateHz, channelCount, durationSec, inputIndex, m);
}
