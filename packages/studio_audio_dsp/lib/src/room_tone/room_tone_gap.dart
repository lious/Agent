/// A timeline hole, or an interval about to be ripple-deleted, that
/// should be filled with room tone. Web-safe: no dart:io.
library;

import 'room_tone_units.dart';

/// Half-open interval `[startSec, endSec)` on the programme timeline.
final class RoomToneGap {
  RoomToneGap({required double startSec, required double endSec, this.id})
    : startSec = canonicalizeRoomToneDouble(startSec),
      endSec = canonicalizeRoomToneDouble(endSec) {
    _validate();
  }

  static const jsonKeys = <String>['id', 'startSec', 'endSec'];

  /// Optional stable caller identifier.
  final String? id;

  /// Inclusive start of the hole, in seconds.
  final double startSec;

  /// Exclusive end of the hole, in seconds.
  final double endSec;

  /// Gap duration, in seconds.
  double get durationSec => canonicalizeRoomToneDouble(endSec - startSec);

  void _validate() {
    requireInRange(startSec, 'startSec', roomToneTimeMin, roomToneTimeMax);
    requireInRange(endSec, 'endSec', roomToneTimeMin, roomToneTimeMax);
    if (endSec - startSec <= roomToneEpsilon) {
      throw ArgumentError.value(
        endSec,
        'endSec',
        'must be greater than startSec',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'startSec': startSec,
    'endSec': endSec,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomToneGap fromJson(Map<String, Object?> json) {
    return RoomToneGap(
      id: optionalJsonStringArg(json, 'id'),
      startSec: requireJsonFiniteArg(json, 'startSec'),
      endSec: requireJsonFiniteArg(json, 'endSec'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RoomToneGap &&
        other.id == id &&
        other.startSec == startSec &&
        other.endSec == endSec;
  }

  @override
  int get hashCode => Object.hash(id, startSec, endSec);
}
