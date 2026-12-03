/// A single detected or user-authored beat marker.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'beat_markers_units.dart';

/// One beat on a [BeatMarkerTrack].
///
/// [timeMs] is a non-negative finite millisecond timestamp and is
/// stored on a 1 µs grid so canonical JSON round-trips are
/// byte-identical. [energy] and [confidence] are normalized to
/// `0.0..1.0`. [beatIndex] is the 0-based position inside a bar
/// (`0` is the downbeat) and [barIndex] is the 0-based bar number
/// relative to the first downbeat; both may be `null` for a
/// hand-built marker that has not been annotated.
final class BeatMarkerItem {
  BeatMarkerItem({
    required double timeMs,
    required double energy,
    required double confidence,
    required this.isDownbeat,
    this.beatIndex,
    this.barIndex,
  }) : timeMs = quantizeMs(timeMs, 'timeMs'),
       energy = quantizeUnitInterval(energy, 'energy'),
       confidence = quantizeUnitInterval(confidence, 'confidence') {
    if (this.timeMs < 0.0) {
      throw ArgumentError.value(timeMs, 'timeMs', 'must be non-negative');
    }
  }

  static const jsonKeys = <String>[
    'timeMs',
    'energy',
    'confidence',
    'isDownbeat',
    'beatIndex',
    'barIndex',
  ];

  final double timeMs;
  final double energy;
  final double confidence;
  final bool isDownbeat;
  final int? beatIndex;
  final int? barIndex;

  Map<String, Object?> toJson() => {
    'timeMs': timeMs,
    'energy': energy,
    'confidence': confidence,
    'isDownbeat': isDownbeat,
    'beatIndex': beatIndex,
    'barIndex': barIndex,
  };

  String toCanonicalJsonString() => encodeCanonicalBeatJson(toJson());

  static BeatMarkerItem fromJson(Map<String, Object?> json) {
    return BeatMarkerItem(
      timeMs: requireJsonFiniteArg(json, 'timeMs'),
      energy: requireJsonFiniteArg(json, 'energy'),
      confidence: requireJsonFiniteArg(json, 'confidence'),
      isDownbeat: requireJsonBoolArg(json, 'isDownbeat'),
      beatIndex: requireJsonNullableIntArg(json, 'beatIndex'),
      barIndex: requireJsonNullableIntArg(json, 'barIndex'),
    );
  }

  static BeatMarkerItem fromCanonicalJsonString(String encoded) {
    return BeatMarkerItem.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'marker'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BeatMarkerItem &&
        other.timeMs == timeMs &&
        other.energy == energy &&
        other.confidence == confidence &&
        other.isDownbeat == isDownbeat &&
        other.beatIndex == beatIndex &&
        other.barIndex == barIndex;
  }

  @override
  int get hashCode => Object.hash(
    timeMs,
    energy,
    confidence,
    isDownbeat,
    beatIndex,
    barIndex,
  );
}
