/// Per-gap fill decision produced by [RoomTonePlanner].
/// Web-safe: no dart:io.
library;

import 'room_tone_gap.dart';
import 'room_tone_sample_window.dart';
import 'room_tone_units.dart';

/// The sample, loop/crossfade decision, and estimated fill level for
/// one gap. [filled] is false when the planner left the hole as-is.
final class RoomToneGapPlan {
  RoomToneGapPlan({
    required this.gap,
    required this.filled,
    required this.looped,
    required int loopCount,
    required int cycleSamples,
    required double cycleDurationSec,
    required double edgeCrossfadeSec,
    required double loopCrossfadeSec,
    required double estimatedFillRmsDb,
    this.sample,
  }) : loopCount = clampLoopCount(loopCount),
       cycleSamples = cycleSamples < 0 ? 0 : cycleSamples,
       cycleDurationSec = canonicalizeRoomToneDouble(cycleDurationSec),
       edgeCrossfadeSec = canonicalizeRoomToneDouble(edgeCrossfadeSec),
       loopCrossfadeSec = canonicalizeRoomToneDouble(loopCrossfadeSec),
       estimatedFillRmsDb = canonicalizeRoomToneDouble(estimatedFillRmsDb) {
    if (filled && sample == null) {
      throw ArgumentError.value(
        sample,
        'sample',
        'must be provided when the gap is filled',
      );
    }
    if (!filled && (looped || this.loopCount != 0 || this.cycleSamples != 0)) {
      throw ArgumentError(
        'an unfilled gap cannot carry loop / cycle parameters',
      );
    }
    requireFinite(this.cycleDurationSec, 'cycleDurationSec');
    requireInRange(
      this.edgeCrossfadeSec,
      'edgeCrossfadeSec',
      0.0,
      roomToneCrossfadeAbsMax,
    );
    requireInRange(
      this.loopCrossfadeSec,
      'loopCrossfadeSec',
      0.0,
      roomToneCrossfadeAbsMax,
    );
    requireInRange(
      this.estimatedFillRmsDb,
      'estimatedFillRmsDb',
      roomToneDbMin,
      roomToneDbMax,
    );
  }

  static const jsonKeys = <String>[
    'gap',
    'filled',
    'looped',
    'loopCount',
    'cycleSamples',
    'cycleDurationSec',
    'edgeCrossfadeSec',
    'loopCrossfadeSec',
    'estimatedFillRmsDb',
    'sample',
  ];

  final RoomToneGap gap;
  final bool filled;
  final bool looped;

  /// Extra `aloop` repeats (`loop=0` plays the cycle once).
  final int loopCount;

  /// `aloop` `size` in samples (0 when not looped).
  final int cycleSamples;

  /// Duration of one seamless loop cycle, in seconds (0 when not looped).
  final double cycleDurationSec;

  /// Programme-boundary fade, in seconds.
  final double edgeCrossfadeSec;

  /// Loop-splice fade baked into the cycle, in seconds.
  final double loopCrossfadeSec;

  /// Expected filled-region RMS (the chosen sample's RMS), in dBFS.
  final double estimatedFillRmsDb;

  /// Chosen sample window; null when [filled] is false.
  final RoomToneSampleWindow? sample;

  Map<String, Object?> toJson() => {
    'gap': gap.toJson(),
    'filled': filled,
    'looped': looped,
    'loopCount': loopCount,
    'cycleSamples': cycleSamples,
    'cycleDurationSec': cycleDurationSec,
    'edgeCrossfadeSec': edgeCrossfadeSec,
    'loopCrossfadeSec': loopCrossfadeSec,
    'estimatedFillRmsDb': estimatedFillRmsDb,
    'sample': sample?.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomToneGapPlan fromJson(Map<String, Object?> json) {
    final rawSample = json['sample'];
    RoomToneSampleWindow? sample;
    if (rawSample is Map<String, Object?>) {
      sample = RoomToneSampleWindow.fromJson(rawSample);
    } else if (rawSample is Map) {
      sample = RoomToneSampleWindow.fromJson({
        for (final entry in rawSample.entries)
          entry.key.toString(): entry.value,
      });
    } else if (rawSample != null) {
      throw ArgumentError.value(
        rawSample,
        'sample',
        'must be an object or null',
      );
    }
    return RoomToneGapPlan(
      gap: RoomToneGap.fromJson(requireJsonMapArg(json, 'gap')),
      filled: requireJsonBoolArg(json, 'filled'),
      looped: requireJsonBoolArg(json, 'looped'),
      loopCount: requireJsonIntArg(json, 'loopCount'),
      cycleSamples: requireJsonIntArg(json, 'cycleSamples'),
      cycleDurationSec: requireJsonFiniteArg(json, 'cycleDurationSec'),
      edgeCrossfadeSec: requireJsonFiniteArg(json, 'edgeCrossfadeSec'),
      loopCrossfadeSec: requireJsonFiniteArg(json, 'loopCrossfadeSec'),
      estimatedFillRmsDb: requireJsonFiniteArg(json, 'estimatedFillRmsDb'),
      sample: sample,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RoomToneGapPlan &&
        other.gap == gap &&
        other.filled == filled &&
        other.looped == looped &&
        other.loopCount == loopCount &&
        other.cycleSamples == cycleSamples &&
        other.cycleDurationSec == cycleDurationSec &&
        other.edgeCrossfadeSec == edgeCrossfadeSec &&
        other.loopCrossfadeSec == loopCrossfadeSec &&
        other.estimatedFillRmsDb == estimatedFillRmsDb &&
        other.sample == sample;
  }

  @override
  int get hashCode => Object.hash(
    gap,
    filled,
    looped,
    loopCount,
    cycleSamples,
    cycleDurationSec,
    edgeCrossfadeSec,
    loopCrossfadeSec,
    estimatedFillRmsDb,
    sample,
  );
}
