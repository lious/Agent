/// Built-in speaker-energy multicam auto-switch presets and validated
/// planner configuration. Web-safe: no dart:io.
///
/// This module is an automatic cut planner. It does not replace the
/// Increment 19.01 multicam sync planner or the ADR 0427 manual switch
/// session (`MulticamAngleSwitcher` / `MulticamSwitchSession`).
///
/// Numeric defaults are not specified in
/// `docs/studio/plan/phase-23-delivery-and-live-cut-suite-v1.md`; the
/// values below are chosen so the four grades are clearly
/// distinguishable (talk show / podcast two-shot / panel fast /
/// interview locked master) while staying inside conservative
/// editorial ranges.
library;

import 'auto_switch_json.dart';

/// Catalogued switching grades for [SpeakerEnergyAutoSwitchConfig].
///
/// Identifiers are stable snake_case wire keys matching the Increment
/// 23.02 brief and the Phase 23 plan.
enum SpeakerEnergyAutoSwitchPreset {
  /// Mid-paced 2–3 camera talk-show rotation.
  talkShow('talk_show', 'Talk Show', '脱口秀切换'),

  /// Stable two-host podcast: larger hysteresis, fewer chatter cuts.
  podcastTwoShot('podcast_two_shot', 'Podcast Two-Shot', '播客双机'),

  /// Fast panel / round-table: shorter minimum shot, smaller hysteresis.
  panelFast('panel_fast', 'Panel Fast', '快速圆桌'),

  /// Interview: picture may cut on energy, audio stays on the master
  /// angle.
  interviewLockedMaster(
    'interview_locked_master',
    'Interview Locked Master',
    '访谈锁定主机音频',
  );

  const SpeakerEnergyAutoSwitchPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `talk_show`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  static const List<SpeakerEnergyAutoSwitchPreset> catalog =
      <SpeakerEnergyAutoSwitchPreset>[
        SpeakerEnergyAutoSwitchPreset.talkShow,
        SpeakerEnergyAutoSwitchPreset.podcastTwoShot,
        SpeakerEnergyAutoSwitchPreset.panelFast,
        SpeakerEnergyAutoSwitchPreset.interviewLockedMaster,
      ];

  static SpeakerEnergyAutoSwitchPreset fromId(String id) {
    for (final value in SpeakerEnergyAutoSwitchPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown speaker-energy auto-switch preset',
    );
  }

  static SpeakerEnergyAutoSwitchPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }
}

/// Immutable, validated parameters that drive
/// [SpeakerEnergyAutoSwitchPlanner].
final class SpeakerEnergyAutoSwitchConfig {
  SpeakerEnergyAutoSwitchConfig({
    required String id,
    required this.preset,
    required String nameEn,
    required String nameZh,
    required int minShotDurationMs,
    required double hysteresisRatio,
    required double holdEnergyFloor,
    required this.lockMasterAudio,
    String? openingAngleId,
    double fps = defaultFps,
  }) : id = requireNonEmptyString(id, 'id'),
       nameEn = requireNonEmptyString(nameEn, 'nameEn'),
       nameZh = requireNonEmptyString(nameZh, 'nameZh'),
       minShotDurationMs = _positiveInt(minShotDurationMs, 'minShotDurationMs'),
       hysteresisRatio = _unitInterval(hysteresisRatio, 'hysteresisRatio'),
       holdEnergyFloor = _unitInterval(holdEnergyFloor, 'holdEnergyFloor'),
       openingAngleId = _optionalNonEmpty(openingAngleId, 'openingAngleId'),
       fps = canonicalizeFps(fps);

  /// Mid-paced talk-show rotation.
  factory SpeakerEnergyAutoSwitchConfig.talkShow() =>
      SpeakerEnergyAutoSwitchConfig.forPreset(
        SpeakerEnergyAutoSwitchPreset.talkShow,
      );

  /// Stable two-host podcast.
  factory SpeakerEnergyAutoSwitchConfig.podcastTwoShot() =>
      SpeakerEnergyAutoSwitchConfig.forPreset(
        SpeakerEnergyAutoSwitchPreset.podcastTwoShot,
      );

  /// Fast panel with a shorter minimum shot.
  factory SpeakerEnergyAutoSwitchConfig.panelFast() =>
      SpeakerEnergyAutoSwitchConfig.forPreset(
        SpeakerEnergyAutoSwitchPreset.panelFast,
      );

  /// Interview: picture may cut, audio stays on the master angle.
  factory SpeakerEnergyAutoSwitchConfig.interviewLockedMaster() =>
      SpeakerEnergyAutoSwitchConfig.forPreset(
        SpeakerEnergyAutoSwitchPreset.interviewLockedMaster,
      );

  /// Build the catalogued preset identified by [preset].
  factory SpeakerEnergyAutoSwitchConfig.forPreset(
    SpeakerEnergyAutoSwitchPreset preset,
  ) {
    switch (preset) {
      case SpeakerEnergyAutoSwitchPreset.talkShow:
        return SpeakerEnergyAutoSwitchConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          minShotDurationMs: 1500,
          hysteresisRatio: 0.12,
          holdEnergyFloor: 0.15,
          lockMasterAudio: false,
          fps: defaultFps,
        );
      case SpeakerEnergyAutoSwitchPreset.podcastTwoShot:
        return SpeakerEnergyAutoSwitchConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          minShotDurationMs: 2000,
          hysteresisRatio: 0.20,
          holdEnergyFloor: 0.12,
          lockMasterAudio: false,
          fps: defaultFps,
        );
      case SpeakerEnergyAutoSwitchPreset.panelFast:
        return SpeakerEnergyAutoSwitchConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          minShotDurationMs: 800,
          hysteresisRatio: 0.06,
          holdEnergyFloor: 0.10,
          lockMasterAudio: false,
          fps: defaultFps,
        );
      case SpeakerEnergyAutoSwitchPreset.interviewLockedMaster:
        return SpeakerEnergyAutoSwitchConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          minShotDurationMs: 1800,
          hysteresisRatio: 0.15,
          holdEnergyFloor: 0.15,
          lockMasterAudio: true,
          fps: defaultFps,
        );
    }
  }

  /// Build the catalogued preset identified by its stable wire [id].
  factory SpeakerEnergyAutoSwitchConfig.byId(String id) =>
      SpeakerEnergyAutoSwitchConfig.forPreset(
        SpeakerEnergyAutoSwitchPreset.fromId(id),
      );

  /// The four catalogued presets, in enum declaration order.
  static List<SpeakerEnergyAutoSwitchConfig> get builtInPresets => [
    SpeakerEnergyAutoSwitchConfig.talkShow(),
    SpeakerEnergyAutoSwitchConfig.podcastTwoShot(),
    SpeakerEnergyAutoSwitchConfig.panelFast(),
    SpeakerEnergyAutoSwitchConfig.interviewLockedMaster(),
  ];

  static const defaultFps = 30.0;

  /// Supported frame rates: 24/25/30/60 and NTSC 23.976/29.97/59.94.
  static const List<double> supportedFps = <double>[
    23.976,
    24.0,
    25.0,
    29.97,
    30.0,
    59.94,
    60.0,
  ];

  /// Absolute tolerance used to match NTSC fractional rates such as
  /// `24000 / 1001` with the catalog value `23.976`.
  static const fpsMatchTolerance = 0.001;

  static const jsonKeys = <String>[
    'fps',
    'holdEnergyFloor',
    'hysteresisRatio',
    'id',
    'lockMasterAudio',
    'minShotDurationMs',
    'nameEn',
    'nameZh',
    'openingAngleId',
    'preset',
  ];

  /// Stable identifier; equals [SpeakerEnergyAutoSwitchPreset.id] for
  /// catalog presets.
  final String id;

  /// Catalog preset this config was built from, or `null` for a custom
  /// parameter set produced via [copyWith].
  final SpeakerEnergyAutoSwitchPreset? preset;

  final String nameEn;
  final String nameZh;

  /// Minimum picture duration, in milliseconds, that must elapse
  /// before another energy-driven cut is allowed.
  final int minShotDurationMs;

  /// Normalised lead required of a new angle over the current angle
  /// before a cut is taken (`leading - current >= hysteresisRatio`).
  /// Values are in the same 0..1 space as envelope energy.
  final double hysteresisRatio;

  /// Energy at or below this floor is treated as silence / low
  /// confidence. The planner holds the current angle when the leading
  /// energy does not clear the floor.
  final double holdEnergyFloor;

  /// When true, the picture may still cut on energy but the audio
  /// plan is locked to the master angle. The `interview_locked_master`
  /// preset sets this; the other catalog presets leave it false.
  final bool lockMasterAudio;

  /// Optional opening angle. When omitted, the planner uses the master
  /// angle if one is flagged, otherwise the first `angleId` in
  /// lexicographic order.
  final String? openingAngleId;

  /// Frame rate used to snap decision times and cut timestamps onto
  /// frame boundaries.
  final double fps;

  int alignTimestampMs(int timestampMs) =>
      alignTimestampMsToFps(timestampMs, fps);

  SpeakerEnergyAutoSwitchConfig copyWith({
    String? id,
    SpeakerEnergyAutoSwitchPreset? preset,
    bool clearPreset = false,
    String? nameEn,
    String? nameZh,
    int? minShotDurationMs,
    double? hysteresisRatio,
    double? holdEnergyFloor,
    bool? lockMasterAudio,
    String? openingAngleId,
    bool clearOpeningAngleId = false,
    double? fps,
  }) {
    return SpeakerEnergyAutoSwitchConfig(
      id: id ?? this.id,
      preset: clearPreset ? null : (preset ?? this.preset),
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      minShotDurationMs: minShotDurationMs ?? this.minShotDurationMs,
      hysteresisRatio: hysteresisRatio ?? this.hysteresisRatio,
      holdEnergyFloor: holdEnergyFloor ?? this.holdEnergyFloor,
      lockMasterAudio: lockMasterAudio ?? this.lockMasterAudio,
      openingAngleId: clearOpeningAngleId
          ? null
          : (openingAngleId ?? this.openingAngleId),
      fps: fps ?? this.fps,
    );
  }

  Map<String, Object?> toJson() => {
    'fps': fps,
    'holdEnergyFloor': holdEnergyFloor,
    'hysteresisRatio': hysteresisRatio,
    'id': id,
    'lockMasterAudio': lockMasterAudio,
    'minShotDurationMs': minShotDurationMs,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'openingAngleId': openingAngleId,
    'preset': preset?.id,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeakerEnergyAutoSwitchConfig.fromJson(Map<String, Object?> json) {
    final rawPreset = json['preset'];
    return SpeakerEnergyAutoSwitchConfig(
      id: requireJsonString(json, 'id'),
      preset: rawPreset == null
          ? null
          : SpeakerEnergyAutoSwitchPreset.fromJson(rawPreset),
      nameEn: requireJsonString(json, 'nameEn'),
      nameZh: requireJsonString(json, 'nameZh'),
      minShotDurationMs: requireJsonInt(json, 'minShotDurationMs'),
      hysteresisRatio: requireJsonFinite(json, 'hysteresisRatio'),
      holdEnergyFloor: requireJsonFinite(json, 'holdEnergyFloor'),
      lockMasterAudio: requireJsonBool(json, 'lockMasterAudio'),
      openingAngleId: optionalJsonString(json, 'openingAngleId'),
      fps: requireJsonFinite(json, 'fps'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SpeakerEnergyAutoSwitchConfig &&
      other.id == id &&
      other.preset == preset &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.minShotDurationMs == minShotDurationMs &&
      other.hysteresisRatio == hysteresisRatio &&
      other.holdEnergyFloor == holdEnergyFloor &&
      other.lockMasterAudio == lockMasterAudio &&
      other.openingAngleId == openingAngleId &&
      other.fps == fps;

  @override
  int get hashCode => Object.hash(
    id,
    preset,
    nameEn,
    nameZh,
    minShotDurationMs,
    hysteresisRatio,
    holdEnergyFloor,
    lockMasterAudio,
    openingAngleId,
    fps,
  );

  @override
  String toString() =>
      'SpeakerEnergyAutoSwitchConfig($id minShot=$minShotDurationMs '
      'hysteresis=$hysteresisRatio floor=$holdEnergyFloor '
      'lockMasterAudio=$lockMasterAudio fps=$fps)';

  static int _positiveInt(int value, String name) {
    requirePositiveInt(value, name);
    requireSafeInt(value, name);
    return value;
  }

  static double _unitInterval(double value, String name) {
    requireInRange(value, name, 0.0, 1.0);
    return canonicalDouble(value, name);
  }

  static String? _optionalNonEmpty(String? value, String name) {
    if (value == null) return null;
    return requireNonEmptyString(value, name);
  }
}

/// Canonicalize [fps] onto the supported catalog, accepting NTSC
/// fractional equivalents such as `24000 / 1001`.
double canonicalizeFps(double fps) {
  requirePositive(fps, 'fps');
  for (final legal in SpeakerEnergyAutoSwitchConfig.supportedFps) {
    if ((fps - legal).abs() <= SpeakerEnergyAutoSwitchConfig.fpsMatchTolerance) {
      return canonicalDouble(legal, 'fps');
    }
  }
  throw ArgumentError.value(
    fps,
    'fps',
    'must be one of 23.976, 24, 25, 29.97, 30, 59.94, 60',
  );
}

/// Snap [timestampMs] to the nearest [fps] frame boundary:
/// `round(t * fps) / fps` with `t` in seconds, returned in integer
/// milliseconds. Results are clamped to be non-negative.
int alignTimestampMsToFps(int timestampMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  final rate = canonicalizeFps(fps);
  final tSec = timestampMs / 1000.0;
  final alignedSec = (tSec * rate).round() / rate;
  final alignedMs = (alignedSec * 1000.0).round();
  return alignedMs < 0 ? 0 : alignedMs;
}

/// Convert a millisecond timestamp to the nearest frame index.
int frameIndexAtMs(int timestampMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  final rate = canonicalizeFps(fps);
  final index = (timestampMs / 1000.0 * rate).round();
  return index < 0 ? 0 : index;
}

/// Convert a frame index to a millisecond timestamp on the [fps] grid.
int timestampMsAtFrame(int frameIndex, double fps) {
  requireNonNegativeInt(frameIndex, 'frameIndex');
  final rate = canonicalizeFps(fps);
  final tSec = frameIndex / rate;
  final timestampMs = (tSec * 1000.0).round();
  return timestampMs < 0 ? 0 : timestampMs;
}

/// First frame boundary at or after [timestampMs], and at or after
/// [minMs].
int alignTimestampMsAtOrAfter(int timestampMs, int minMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  requireNonNegativeInt(minMs, 'minMs');
  final floor = timestampMs < minMs ? minMs : timestampMs;
  var aligned = alignTimestampMsToFps(floor, fps);
  if (aligned < floor) {
    aligned = timestampMsAtFrame(frameIndexAtMs(aligned, fps) + 1, fps);
  }
  return aligned;
}

/// Last frame boundary at or before [timestampMs], and at or before
/// [maxMs].
int alignTimestampMsAtOrBefore(int timestampMs, int maxMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  requireNonNegativeInt(maxMs, 'maxMs');
  final cap = timestampMs > maxMs ? maxMs : timestampMs;
  var aligned = alignTimestampMsToFps(cap, fps);
  if (aligned > cap) {
    final index = frameIndexAtMs(aligned, fps);
    if (index <= 0) return 0;
    aligned = timestampMsAtFrame(index - 1, fps);
    if (aligned > cap) {
      aligned = cap;
    }
  }
  return aligned;
}
