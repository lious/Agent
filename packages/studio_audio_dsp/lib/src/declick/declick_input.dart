/// Planner input: sample rate, channels, duration, and optional
/// already-located impulse points. Web-safe: no dart:io.
library;

import 'declick_impulse_point.dart';
import 'declick_units.dart';

/// Everything [DeclickPlanner] needs to compile an `adeclick` graph.
/// The planner never reads the clock, never uses a RNG, and never
/// opens media. Optional [impulsePoints] are already located by the
/// caller; an empty list means "run a full-segment declick" and the
/// planner will not invent detection timestamps.
final class DeclickInput {
  DeclickInput({
    required double durationSec,
    int? sampleRateHz,
    int? channelCount,
    int? inputIndex,
    List<DeclickImpulsePoint>? impulsePoints,
  }) : durationSec = canonicalizeDeclickDouble(durationSec),
       sampleRateHz = requireSampleRate(
         sampleRateHz ?? declickDefaultSampleRateHz,
       ),
       channelCount = requireChannelCount(
         channelCount ?? declickDefaultChannelCount,
       ),
       inputIndex = requireInputIndex(inputIndex ?? 0),
       impulsePoints = List<DeclickImpulsePoint>.unmodifiable(
         impulsePoints ?? const <DeclickImpulsePoint>[],
       ) {
    _validate();
  }

  static const jsonKeys = <String>[
    'sampleRateHz',
    'channelCount',
    'durationSec',
    'inputIndex',
    'impulsePoints',
  ];

  /// Duration of the audio bed, in seconds. Must be > 0.
  final double durationSec;

  final int sampleRateHz;

  final int channelCount;

  /// FFmpeg input index that holds this bed (`[inputIndex:a]`).
  final int inputIndex;

  /// Already-located impulse points, in caller order. Empty when
  /// the caller did not supply any; the planner never forges them.
  final List<DeclickImpulsePoint> impulsePoints;

  /// True when the caller supplied at least one impulse point.
  bool get hasImpulsePoints => impulsePoints.isNotEmpty;

  void _validate() {
    requireInRange(durationSec, 'durationSec', declickEpsilon, declickTimeMax);
    final ids = <String>{};
    final times = <double>{};
    for (var i = 0; i < impulsePoints.length; i++) {
      final point = impulsePoints[i];
      if (!ids.add(point.id)) {
        throw ArgumentError.value(
          point.id,
          'impulsePoints[$i].id',
          'must be unique',
        );
      }
      if (point.timeSec > durationSec + declickEpsilon) {
        throw ArgumentError.value(
          point.timeSec,
          'impulsePoints[$i].timeSec',
          'must be in 0..durationSec',
        );
      }
      if (!times.add(point.timeSec)) {
        throw ArgumentError.value(
          point.timeSec,
          'impulsePoints[$i].timeSec',
          'must be unique',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'impulsePoints': [for (final point in impulsePoints) point.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickInput fromJson(Map<String, Object?> json) {
    return DeclickInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      channelCount: optionalJsonIntArg(json, 'channelCount'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex'),
      impulsePoints: json.containsKey('impulsePoints')
          ? mapJsonObjectList(
              json,
              'impulsePoints',
              DeclickImpulsePoint.fromJson,
            )
          : const <DeclickImpulsePoint>[],
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! DeclickInput) return false;
    if (other.sampleRateHz != sampleRateHz ||
        other.channelCount != channelCount ||
        other.durationSec != durationSec ||
        other.inputIndex != inputIndex ||
        other.impulsePoints.length != impulsePoints.length) {
      return false;
    }
    for (var i = 0; i < impulsePoints.length; i++) {
      if (other.impulsePoints[i] != impulsePoints[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    channelCount,
    durationSec,
    inputIndex,
    Object.hashAll(impulsePoints),
  );
}
