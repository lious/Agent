/// Built-in room-tone / ambience heal presets.
/// Web-safe: no dart:io.
library;

import 'room_tone_preset_id.dart';
import 'room_tone_units.dart';

/// A validated fill starting point: gap cap, minimum sample length,
/// default / clampable crossfades, energy and classification
/// thresholds, selection weights, and the level-tolerance window the
/// E2E pass/fail check uses.
///
/// Documented defaults:
///   * `dialogue_edit` — short jump-cut holes (max 1.5 s) and short
///     20 ms edge / loop crossfades.
///   * `interview_room` — slightly longer, smoother room fills
///     (max 4.0 s, 80 ms edges, 60 ms loop splices).
///   * `podcast_booth` — tighter, drier booth tone (max 2.5 s,
///     30 ms edges, quieter RMS ceiling).
///   * `outdoor_ambience` — outdoor bed only (max 8.0 s, longer
///     fades). Windows whose low-band rumble looks like wind are
///     rejected (`rejectWindLike` is true).
final class RoomTonePreset {
  RoomTonePreset({
    required this.id,
    required this.rejectWindLike,
    required double maxGapSec,
    required double minSampleSec,
    required double defaultCrossfadeSec,
    required double loopCrossfadeSec,
    required double minCrossfadeSec,
    required double maxCrossfadeSec,
    required double minSelectableRmsDb,
    required double maxSelectableRmsDb,
    required double maxSpeechLikelihood,
    required double maxMusicLikelihood,
    required double maxWindRumbleDb,
    required double maxWindDominanceDb,
    required double proximityWeight,
    required double energyWeight,
    required double durationWeight,
    required double fillLevelToleranceDb,
  }) : maxGapSec = canonicalizeRoomToneDouble(maxGapSec),
       minSampleSec = canonicalizeRoomToneDouble(minSampleSec),
       defaultCrossfadeSec = canonicalizeRoomToneDouble(defaultCrossfadeSec),
       loopCrossfadeSec = canonicalizeRoomToneDouble(loopCrossfadeSec),
       minCrossfadeSec = canonicalizeRoomToneDouble(minCrossfadeSec),
       maxCrossfadeSec = canonicalizeRoomToneDouble(maxCrossfadeSec),
       minSelectableRmsDb = canonicalizeRoomToneDouble(minSelectableRmsDb),
       maxSelectableRmsDb = canonicalizeRoomToneDouble(maxSelectableRmsDb),
       maxSpeechLikelihood = canonicalizeRoomToneDouble(maxSpeechLikelihood),
       maxMusicLikelihood = canonicalizeRoomToneDouble(maxMusicLikelihood),
       maxWindRumbleDb = canonicalizeRoomToneDouble(maxWindRumbleDb),
       maxWindDominanceDb = canonicalizeRoomToneDouble(maxWindDominanceDb),
       proximityWeight = canonicalizeRoomToneDouble(proximityWeight),
       energyWeight = canonicalizeRoomToneDouble(energyWeight),
       durationWeight = canonicalizeRoomToneDouble(durationWeight),
       fillLevelToleranceDb = canonicalizeRoomToneDouble(fillLevelToleranceDb) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'maxGapSec',
    'minSampleSec',
    'defaultCrossfadeSec',
    'loopCrossfadeSec',
    'minCrossfadeSec',
    'maxCrossfadeSec',
    'minSelectableRmsDb',
    'maxSelectableRmsDb',
    'maxSpeechLikelihood',
    'maxMusicLikelihood',
    'maxWindRumbleDb',
    'maxWindDominanceDb',
    'rejectWindLike',
    'proximityWeight',
    'energyWeight',
    'durationWeight',
    'fillLevelToleranceDb',
  ];

  final RoomTonePresetId id;

  /// Maximum gap duration this preset will fill, in seconds.
  final double maxGapSec;

  /// Minimum usable sample-window duration, in seconds.
  final double minSampleSec;

  /// Default edge (programme-splice) crossfade, in seconds.
  final double defaultCrossfadeSec;

  /// Default loop-splice crossfade, in seconds.
  final double loopCrossfadeSec;

  /// Inclusive caller-override / clamp floor, in seconds.
  final double minCrossfadeSec;

  /// Inclusive caller-override / clamp ceiling, in seconds.
  final double maxCrossfadeSec;

  /// Inclusive RMS floor for a usable room-tone window, in dBFS.
  final double minSelectableRmsDb;

  /// Inclusive RMS ceiling for a usable room-tone window, in dBFS.
  final double maxSelectableRmsDb;

  /// Inclusive speech-likelihood ceiling (0..1). Higher is rejected.
  final double maxSpeechLikelihood;

  /// Inclusive music-bed-likelihood ceiling (0..1). Higher is rejected.
  final double maxMusicLikelihood;

  /// Inclusive low-band wind-rumble ceiling, in dBFS. Applied only
  /// when [rejectWindLike] is true.
  final double maxWindRumbleDb;

  /// Maximum allowed closeness of wind-rumble energy to the window
  /// RMS, in dB (rumble must be at least this many dB quieter than
  /// the total). Applied only when [rejectWindLike] is true.
  final double maxWindDominanceDb;

  /// When true, wind-like windows are rejected rather than scored.
  final bool rejectWindLike;

  /// Weight applied to the distance (in seconds) from the gap.
  final double proximityWeight;

  /// Weight applied to how much louder the window is than
  /// [minSelectableRmsDb]. Lower-energy windows score better.
  final double energyWeight;

  /// Weight applied to sample duration (longer is better, less looping).
  final double durationWeight;

  /// Half-width E2E pass window around the source-bed RMS, in dB.
  final double fillLevelToleranceDb;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// 对白跳切短缺口：最长 1.5 s，交叉淡化 20 ms。
  static final dialogueEdit = RoomTonePreset(
    id: RoomTonePresetId.dialogueEdit,
    maxGapSec: 1.5,
    minSampleSec: 0.15,
    defaultCrossfadeSec: 0.02,
    loopCrossfadeSec: 0.02,
    minCrossfadeSec: 0.005,
    maxCrossfadeSec: 0.05,
    minSelectableRmsDb: -75.0,
    maxSelectableRmsDb: -35.0,
    maxSpeechLikelihood: 0.25,
    maxMusicLikelihood: 0.25,
    maxWindRumbleDb: -20.0,
    maxWindDominanceDb: 3.0,
    rejectWindLike: false,
    proximityWeight: 3.0,
    energyWeight: 0.05,
    durationWeight: 0.2,
    fillLevelToleranceDb: 3.0,
  );

  /// 访谈房间声：最长 4.0 s，边缘交叉淡化 80 ms，循环拼接 60 ms。
  static final interviewRoom = RoomTonePreset(
    id: RoomTonePresetId.interviewRoom,
    maxGapSec: 4.0,
    minSampleSec: 0.3,
    defaultCrossfadeSec: 0.08,
    loopCrossfadeSec: 0.06,
    minCrossfadeSec: 0.02,
    maxCrossfadeSec: 0.15,
    minSelectableRmsDb: -70.0,
    maxSelectableRmsDb: -32.0,
    maxSpeechLikelihood: 0.25,
    maxMusicLikelihood: 0.2,
    maxWindRumbleDb: -18.0,
    maxWindDominanceDb: 3.0,
    rejectWindLike: false,
    proximityWeight: 2.5,
    energyWeight: 0.04,
    durationWeight: 0.35,
    fillLevelToleranceDb: 3.0,
  );

  /// 播客隔音间：更干、更安静，最长 2.5 s，交叉淡化 30 / 25 ms。
  static final podcastBooth = RoomTonePreset(
    id: RoomTonePresetId.podcastBooth,
    maxGapSec: 2.5,
    minSampleSec: 0.2,
    defaultCrossfadeSec: 0.03,
    loopCrossfadeSec: 0.025,
    minCrossfadeSec: 0.008,
    maxCrossfadeSec: 0.08,
    minSelectableRmsDb: -80.0,
    maxSelectableRmsDb: -38.0,
    maxSpeechLikelihood: 0.2,
    maxMusicLikelihood: 0.15,
    maxWindRumbleDb: -25.0,
    maxWindDominanceDb: 3.0,
    rejectWindLike: false,
    proximityWeight: 3.0,
    energyWeight: 0.08,
    durationWeight: 0.25,
    fillLevelToleranceDb: 2.5,
  );

  /// 户外环境声：最长 8.0 s，更长交叉淡化；拒绝风噪/隆隆声窗。
  static final outdoorAmbience = RoomTonePreset(
    id: RoomTonePresetId.outdoorAmbience,
    maxGapSec: 8.0,
    minSampleSec: 0.4,
    defaultCrossfadeSec: 0.12,
    loopCrossfadeSec: 0.1,
    minCrossfadeSec: 0.04,
    maxCrossfadeSec: 0.25,
    minSelectableRmsDb: -65.0,
    maxSelectableRmsDb: -28.0,
    maxSpeechLikelihood: 0.25,
    maxMusicLikelihood: 0.25,
    maxWindRumbleDb: -36.0,
    maxWindDominanceDb: 8.0,
    rejectWindLike: true,
    proximityWeight: 1.5,
    energyWeight: 0.03,
    durationWeight: 0.45,
    fillLevelToleranceDb: 3.0,
  );

  static final List<RoomTonePreset> catalog = <RoomTonePreset>[
    dialogueEdit,
    interviewRoom,
    podcastBooth,
    outdoorAmbience,
  ];

  static RoomTonePreset byId(RoomTonePresetId id) {
    switch (id) {
      case RoomTonePresetId.dialogueEdit:
        return dialogueEdit;
      case RoomTonePresetId.interviewRoom:
        return interviewRoom;
      case RoomTonePresetId.podcastBooth:
        return podcastBooth;
      case RoomTonePresetId.outdoorAmbience:
        return outdoorAmbience;
    }
  }

  static RoomTonePreset fromId(String id) => byId(RoomTonePresetId.fromId(id));

  void _validate() {
    requireInRange(
      maxGapSec,
      'maxGapSec',
      roomToneSampleAbsMin,
      roomToneTimeMax,
    );
    requireInRange(
      minSampleSec,
      'minSampleSec',
      roomToneSampleAbsMin,
      roomToneTimeMax,
    );
    requireInRange(
      minCrossfadeSec,
      'minCrossfadeSec',
      roomToneCrossfadeAbsMin,
      roomToneCrossfadeAbsMax,
    );
    requireInRange(
      maxCrossfadeSec,
      'maxCrossfadeSec',
      roomToneCrossfadeAbsMin,
      roomToneCrossfadeAbsMax,
    );
    requireInRange(
      defaultCrossfadeSec,
      'defaultCrossfadeSec',
      minCrossfadeSec,
      maxCrossfadeSec,
    );
    requireInRange(
      loopCrossfadeSec,
      'loopCrossfadeSec',
      minCrossfadeSec,
      maxCrossfadeSec,
    );
    if (minCrossfadeSec - maxCrossfadeSec > roomToneEpsilon) {
      throw ArgumentError.value(
        minCrossfadeSec,
        'minCrossfadeSec',
        'must be <= maxCrossfadeSec',
      );
    }
    if (minSampleSec - maxGapSec > roomToneEpsilon) {
      throw ArgumentError.value(
        minSampleSec,
        'minSampleSec',
        'must be <= maxGapSec',
      );
    }
    requireInRange(
      minSelectableRmsDb,
      'minSelectableRmsDb',
      roomToneDbMin,
      roomToneDbMax,
    );
    requireInRange(
      maxSelectableRmsDb,
      'maxSelectableRmsDb',
      roomToneDbMin,
      roomToneDbMax,
    );
    if (minSelectableRmsDb - maxSelectableRmsDb > roomToneEpsilon) {
      throw ArgumentError.value(
        minSelectableRmsDb,
        'minSelectableRmsDb',
        'must be <= maxSelectableRmsDb',
      );
    }
    requireInRange(
      maxSpeechLikelihood,
      'maxSpeechLikelihood',
      roomToneLikelihoodMin,
      roomToneLikelihoodMax,
    );
    requireInRange(
      maxMusicLikelihood,
      'maxMusicLikelihood',
      roomToneLikelihoodMin,
      roomToneLikelihoodMax,
    );
    requireInRange(
      maxWindRumbleDb,
      'maxWindRumbleDb',
      roomToneDbMin,
      roomToneDbMax,
    );
    requireInRange(maxWindDominanceDb, 'maxWindDominanceDb', 0.0, 48.0);
    requireInRange(
      proximityWeight,
      'proximityWeight',
      roomToneWeightMin,
      roomToneWeightMax,
    );
    requireInRange(
      energyWeight,
      'energyWeight',
      roomToneWeightMin,
      roomToneWeightMax,
    );
    requireInRange(
      durationWeight,
      'durationWeight',
      roomToneWeightMin,
      roomToneWeightMax,
    );
    requireInRange(fillLevelToleranceDb, 'fillLevelToleranceDb', 0.5, 12.0);
  }

  /// Whether [windRumbleDb] of a window with [rmsDb] looks like wind
  /// under this preset's outdoor-ambience rule.
  bool isWindLike({required double rmsDb, required double windRumbleDb}) {
    requireFinite(rmsDb, 'rmsDb');
    requireFinite(windRumbleDb, 'windRumbleDb');
    if (!rejectWindLike) return false;
    if (windRumbleDb >= maxWindRumbleDb - roomToneEpsilon) return true;
    final dominance = windRumbleDb - rmsDb;
    return dominance >= -maxWindDominanceDb - roomToneEpsilon;
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'maxGapSec': maxGapSec,
    'minSampleSec': minSampleSec,
    'defaultCrossfadeSec': defaultCrossfadeSec,
    'loopCrossfadeSec': loopCrossfadeSec,
    'minCrossfadeSec': minCrossfadeSec,
    'maxCrossfadeSec': maxCrossfadeSec,
    'minSelectableRmsDb': minSelectableRmsDb,
    'maxSelectableRmsDb': maxSelectableRmsDb,
    'maxSpeechLikelihood': maxSpeechLikelihood,
    'maxMusicLikelihood': maxMusicLikelihood,
    'maxWindRumbleDb': maxWindRumbleDb,
    'maxWindDominanceDb': maxWindDominanceDb,
    'rejectWindLike': rejectWindLike,
    'proximityWeight': proximityWeight,
    'energyWeight': energyWeight,
    'durationWeight': durationWeight,
    'fillLevelToleranceDb': fillLevelToleranceDb,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomTonePreset fromJson(Map<String, Object?> json) {
    final id = RoomTonePresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    return RoomTonePreset(
      id: id,
      maxGapSec: requireJsonFiniteArg(json, 'maxGapSec'),
      minSampleSec: requireJsonFiniteArg(json, 'minSampleSec'),
      defaultCrossfadeSec: requireJsonFiniteArg(json, 'defaultCrossfadeSec'),
      loopCrossfadeSec: requireJsonFiniteArg(json, 'loopCrossfadeSec'),
      minCrossfadeSec: requireJsonFiniteArg(json, 'minCrossfadeSec'),
      maxCrossfadeSec: requireJsonFiniteArg(json, 'maxCrossfadeSec'),
      minSelectableRmsDb: requireJsonFiniteArg(json, 'minSelectableRmsDb'),
      maxSelectableRmsDb: requireJsonFiniteArg(json, 'maxSelectableRmsDb'),
      maxSpeechLikelihood: requireJsonFiniteArg(json, 'maxSpeechLikelihood'),
      maxMusicLikelihood: requireJsonFiniteArg(json, 'maxMusicLikelihood'),
      maxWindRumbleDb: requireJsonFiniteArg(json, 'maxWindRumbleDb'),
      maxWindDominanceDb: requireJsonFiniteArg(json, 'maxWindDominanceDb'),
      rejectWindLike: requireJsonBoolArg(json, 'rejectWindLike'),
      proximityWeight: requireJsonFiniteArg(json, 'proximityWeight'),
      energyWeight: requireJsonFiniteArg(json, 'energyWeight'),
      durationWeight: requireJsonFiniteArg(json, 'durationWeight'),
      fillLevelToleranceDb: requireJsonFiniteArg(json, 'fillLevelToleranceDb'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RoomTonePreset &&
        other.id == id &&
        other.maxGapSec == maxGapSec &&
        other.minSampleSec == minSampleSec &&
        other.defaultCrossfadeSec == defaultCrossfadeSec &&
        other.loopCrossfadeSec == loopCrossfadeSec &&
        other.minCrossfadeSec == minCrossfadeSec &&
        other.maxCrossfadeSec == maxCrossfadeSec &&
        other.minSelectableRmsDb == minSelectableRmsDb &&
        other.maxSelectableRmsDb == maxSelectableRmsDb &&
        other.maxSpeechLikelihood == maxSpeechLikelihood &&
        other.maxMusicLikelihood == maxMusicLikelihood &&
        other.maxWindRumbleDb == maxWindRumbleDb &&
        other.maxWindDominanceDb == maxWindDominanceDb &&
        other.rejectWindLike == rejectWindLike &&
        other.proximityWeight == proximityWeight &&
        other.energyWeight == energyWeight &&
        other.durationWeight == durationWeight &&
        other.fillLevelToleranceDb == fillLevelToleranceDb;
  }

  @override
  int get hashCode => Object.hash(
    id,
    maxGapSec,
    minSampleSec,
    defaultCrossfadeSec,
    loopCrossfadeSec,
    minCrossfadeSec,
    maxCrossfadeSec,
    minSelectableRmsDb,
    maxSelectableRmsDb,
    maxSpeechLikelihood,
    maxMusicLikelihood,
    maxWindRumbleDb,
    maxWindDominanceDb,
    rejectWindLike,
    proximityWeight,
    energyWeight,
    durationWeight,
    fillLevelToleranceDb,
  );
}
