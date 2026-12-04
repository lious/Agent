/// A candidate room-tone / ambience sample window.
/// Web-safe: no dart:io.
library;

import 'room_tone_units.dart';

/// Already-measured diagnostics for one nearby sampling interval.
/// The planner never opens media and never estimates these figures
/// itself; the caller supplies them (for example from `astats` /
/// band-limited RMS / a speech-activity detector).
final class RoomToneSampleWindow {
  RoomToneSampleWindow({
    required double startSec,
    required double endSec,
    required double rmsDb,
    required double speechLikelihood,
    required double musicLikelihood,
    required double windRumbleDb,
    this.id,
  }) : startSec = canonicalizeRoomToneDouble(startSec),
       endSec = canonicalizeRoomToneDouble(endSec),
       rmsDb = canonicalizeRoomToneDouble(rmsDb),
       speechLikelihood = canonicalizeRoomToneDouble(speechLikelihood),
       musicLikelihood = canonicalizeRoomToneDouble(musicLikelihood),
       windRumbleDb = canonicalizeRoomToneDouble(windRumbleDb) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'startSec',
    'endSec',
    'rmsDb',
    'speechLikelihood',
    'musicLikelihood',
    'windRumbleDb',
  ];

  /// Optional stable caller identifier.
  final String? id;

  /// Inclusive window start, in seconds.
  final double startSec;

  /// Exclusive window end, in seconds.
  final double endSec;

  /// Overall RMS energy, in dBFS.
  final double rmsDb;

  /// Estimated dialogue / speech presence, 0..1.
  final double speechLikelihood;

  /// Estimated music-bed presence, 0..1.
  final double musicLikelihood;

  /// Low-frequency rumble / wind energy, in dBFS.
  final double windRumbleDb;

  /// Window duration, in seconds.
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
    requireInRange(rmsDb, 'rmsDb', roomToneDbMin, roomToneDbMax);
    requireInRange(
      speechLikelihood,
      'speechLikelihood',
      roomToneLikelihoodMin,
      roomToneLikelihoodMax,
    );
    requireInRange(
      musicLikelihood,
      'musicLikelihood',
      roomToneLikelihoodMin,
      roomToneLikelihoodMax,
    );
    requireInRange(windRumbleDb, 'windRumbleDb', roomToneDbMin, roomToneDbMax);
  }

  /// True when this window shares any open interval with [otherStart]
  /// / [otherEnd]. Touching at an endpoint is not an overlap.
  bool overlaps(double otherStart, double otherEnd) {
    return startSec < otherEnd - roomToneEpsilon &&
        endSec > otherStart + roomToneEpsilon;
  }

  /// Distance in seconds from this window to `[otherStart, otherEnd)`.
  /// Adjacent or overlapping intervals have distance 0.
  double distanceTo(double otherStart, double otherEnd) {
    if (endSec <= otherStart) {
      return canonicalizeRoomToneDouble(otherStart - endSec);
    }
    if (startSec >= otherEnd) {
      return canonicalizeRoomToneDouble(startSec - otherEnd);
    }
    return 0.0;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'startSec': startSec,
    'endSec': endSec,
    'rmsDb': rmsDb,
    'speechLikelihood': speechLikelihood,
    'musicLikelihood': musicLikelihood,
    'windRumbleDb': windRumbleDb,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomToneSampleWindow fromJson(Map<String, Object?> json) {
    return RoomToneSampleWindow(
      id: optionalJsonStringArg(json, 'id'),
      startSec: requireJsonFiniteArg(json, 'startSec'),
      endSec: requireJsonFiniteArg(json, 'endSec'),
      rmsDb: requireJsonFiniteArg(json, 'rmsDb'),
      speechLikelihood: requireJsonFiniteArg(json, 'speechLikelihood'),
      musicLikelihood: requireJsonFiniteArg(json, 'musicLikelihood'),
      windRumbleDb: requireJsonFiniteArg(json, 'windRumbleDb'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RoomToneSampleWindow &&
        other.id == id &&
        other.startSec == startSec &&
        other.endSec == endSec &&
        other.rmsDb == rmsDb &&
        other.speechLikelihood == speechLikelihood &&
        other.musicLikelihood == musicLikelihood &&
        other.windRumbleDb == windRumbleDb;
  }

  @override
  int get hashCode => Object.hash(
    id,
    startSec,
    endSec,
    rmsDb,
    speechLikelihood,
    musicLikelihood,
    windRumbleDb,
  );
}
