/// Planner input: sample rate, channels, program duration, and
/// optional ordered child segment preset ids.
/// Web-safe: no dart:io.
library;

import 'finisher_bake_units.dart';

/// Everything [AudioFinisherBakePlanner] needs to stitch a bake
/// graph. The planner never reads the clock, never uses a RNG,
/// never opens media, and never guesses segments from a loudness
/// profile. Optional [segmentPresetIds] override a catalogued bake
/// preset's ordered list when non-null.
///
/// Session geometry is applied by the planner as structured
/// errors, not by silently rewriting this input. Invalid values
/// are therefore stored as given so the planner can return an
/// empty graph plus a clear error code. Out-of-range values are
/// never clamped. Dynaudnorm does not change duration, so
/// [durationSec] is always the source program duration even when
/// an apad segment follows.
final class AudioFinisherBakeInput {
  AudioFinisherBakeInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    List<String>? segmentPresetIds,
  }) : durationSec = canonicalizeIfFinite(durationSec),
       sampleRateHz = sampleRateHz ?? audioFinisherBakeDefaultSampleRateHz,
       channelCount = channelCount ?? audioFinisherBakeDefaultChannelCount,
       inputIndex = inputIndex ?? 0,
       segmentPresetIds = segmentPresetIds == null
           ? null
           : List<String>.unmodifiable(segmentPresetIds);

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'segmentPresetIds',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0 for
  /// a successful plan; invalid values become a structured error.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional ordered child planner preset ids. When null the
  /// catalogued bake-preset list is used, provided a bake preset
  /// was selected.
  final List<String>? segmentPresetIds;

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'segmentPresetIds': segmentPresetIds == null
        ? null
        : List<String>.from(segmentPresetIds!),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFinisherBakeInput fromJson(Map<String, Object?> json) {
    return AudioFinisherBakeInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      segmentPresetIds: optionalJsonStringListArg(json, 'segmentPresetIds'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AudioFinisherBakeInput &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        ((other.segmentPresetIds == null && segmentPresetIds == null) ||
            (other.segmentPresetIds != null &&
                segmentPresetIds != null &&
                listEquals(other.segmentPresetIds!, segmentPresetIds!)));
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    segmentPresetIds == null ? null : Object.hashAll(segmentPresetIds!),
  );
}
