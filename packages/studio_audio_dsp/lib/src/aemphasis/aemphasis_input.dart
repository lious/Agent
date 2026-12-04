/// Planner input: sample rate, channels, program duration, and
/// optional caller-declared curve type and mode.
/// Web-safe: no dart:io.
library;

import 'aemphasis_units.dart';

/// Everything [AemphasisPlanner] needs to compile an `aemphasis`
/// graph. The planner never reads the clock, never uses a RNG,
/// never opens media, never forges emphasis-detection timestamps,
/// and never reads a dialogue-cleanup or loudness profile to
/// guess the curve. Optional [type] or [mode] override the preset
/// defaults when non-null; when either is supplied, both must be
/// supplied together or the planner returns
/// `insufficientEmphasisSpec` / `invalidEmphasisType` rather than
/// silently filling the missing half.
///
/// Session geometry is applied by the planner as structured
/// errors, not by silently rewriting this input. Invalid values
/// are therefore stored as given so the planner can return an
/// empty graph plus a clear error code.
final class AemphasisInput {
  AemphasisInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    this.type,
    this.mode,
  }) : durationSec = canonicalizeIfFinite(durationSec),
       sampleRateHz = sampleRateHz ?? aemphasisDefaultSampleRateHz,
       channelCount = channelCount ?? aemphasisDefaultChannelCount,
       inputIndex = inputIndex ?? 0;

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'type',
    'mode',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0 for
  /// a successful plan; invalid values become a structured error.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional curve-type override (`cd`, `riaa`, `75fm`, `50fm`).
  /// When null the preset type is used, provided [mode] is also
  /// null. An empty or unknown value is a structured error on the
  /// apply path.
  final String? type;

  /// Optional mode override. This phase's apply path only accepts
  /// `reproduction`. When null the preset mode is used, provided
  /// [type] is also null. An explicit `production` value is
  /// `production_mode_unsupported`.
  final String? mode;

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'type': type,
    'mode': mode,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AemphasisInput fromJson(Map<String, Object?> json) {
    return AemphasisInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      type: optionalJsonStringArg(json, 'type'),
      mode: optionalJsonStringArg(json, 'mode'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AemphasisInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.type == type &&
        other.mode == mode;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    type,
    mode,
  );
}
