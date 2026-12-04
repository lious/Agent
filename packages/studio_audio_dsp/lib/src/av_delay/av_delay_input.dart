/// Planner input: sample rate, channels, program duration, and
/// optional uniform / per-channel delay overrides. Web-safe: no dart:io.
library;

import 'av_delay_units.dart';

/// Everything [AvDelayPlanner] needs to compile an `adelay` graph.
/// The planner never reads the clock, never uses a RNG, never opens
/// media, and never invents A/V offset detection timestamps. Optional
/// [delayMs] or [channelDelaysMs] override the preset defaults when
/// non-null. When both are set, [channelDelaysMs] wins.
///
/// Delay values here must be finite; range policy (clamp of large
/// positive delays, refusal of negative delays) is applied by the
/// planner, not by silently rewriting this input.
final class AvDelayInput {
  AvDelayInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    double? delayMs,
    List<double>? channelDelaysMs,
  }) : durationSec = canonicalizeAvDelayDouble(durationSec),
       sampleRateHz = requireSampleRate(
         sampleRateHz ?? avDelayDefaultSampleRateHz,
       ),
       channelCount = requireChannelCount(
         channelCount ?? avDelayDefaultChannelCount,
       ),
       inputIndex = requireInputIndex(inputIndex ?? 0),
       delayMs = delayMs == null ? null : canonicalizeAvDelayDouble(delayMs),
       channelDelaysMs = channelDelaysMs == null
           ? null
           : List<double>.unmodifiable(
               canonicalizeDelayList(channelDelaysMs, 'channelDelaysMs'),
             ) {
    _validate();
  }

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'delayMs',
    'channelDelaysMs',
  ];

  /// Program duration of the audio bed, in seconds. Must be > 0.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional uniform delay override, in milliseconds. When null the
  /// preset is used (unless [channelDelaysMs] is set).
  final double? delayMs;

  /// Optional per-channel delay override, in milliseconds. A list
  /// shorter than [channelCount] is legal; the planner then sets
  /// `all=1` so remaining channels receive the last value. Longer
  /// lists are rejected here.
  final List<double>? channelDelaysMs;

  void _validate() {
    requireInRange(
      durationSec,
      'durationSec',
      avDelayTimeEpsilon,
      avDelayTimeMax,
    );
    final uniform = delayMs;
    if (uniform != null) {
      requireFinite(uniform, 'delayMs');
    }
    final channels = channelDelaysMs;
    if (channels != null) {
      if (channels.length > channelCount) {
        throw ArgumentError.value(
          channels,
          'channelDelaysMs',
          'must not be longer than channelCount $channelCount',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'delayMs': delayMs,
    'channelDelaysMs': channelDelaysMs,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AvDelayInput fromJson(Map<String, Object?> json) {
    return AvDelayInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      delayMs: optionalJsonFiniteArg(json, 'delayMs'),
      channelDelaysMs: optionalJsonFiniteListArg(json, 'channelDelaysMs'),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! AvDelayInput) return false;
    if (other.sampleRateHz != sampleRateHz ||
        other.channelCount != channelCount ||
        other.durationSec != durationSec ||
        other.inputIndex != inputIndex ||
        other.delayMs != delayMs) {
      return false;
    }
    final a = channelDelaysMs;
    final b = other.channelDelaysMs;
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    delayMs,
    channelDelaysMs == null ? null : Object.hashAll(channelDelaysMs!),
  );
}
