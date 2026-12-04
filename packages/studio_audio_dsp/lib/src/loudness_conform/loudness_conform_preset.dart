/// Built-in programme loudness conformity delivery presets.
/// Web-safe: no dart:io.
library;

import 'loudness_conform_preset_id.dart';
import 'loudness_conform_units.dart';

/// A validated delivery target: integrated loudness, LRA cap, true-peak
/// ceiling, and the tolerance windows used by the planner and E2E
/// pass/fail checks.
///
/// LRA caps are deterministic per-target defaults, not a claim that
/// every standard body publishes the same hard limit:
///   * `ebu_r128_broadcast` uses an 18 LU cap (tighter than the EBU
///     Tech 3343 general-programme recommendation of 20 LU) and an
///     11 LU `loudnorm` LRA target (EBU Tech 3343 general programme).
///   * `youtube_streaming` uses a looser 20 LU cap and the same 11 LU
///     `loudnorm` target.
///   * `podcast_spotify` uses a 16 LU cap (speech-focused, matching
///     the existing Apple Podcasts catalog cap) and an 11 LU
///     `loudnorm` target.
///   * `netflix_delivery` uses a 20 LU cap, an 11 LU `loudnorm`
///     target, and a ±2.0 LU integrated window (Netflix dialogue-
///     gated delivery tolerance). The other three presets use ±1.0 LU
///     so the official EBU ±0.5 LU window plus typical two-pass
///     `loudnorm` error still passes. True-peak tolerance is 0.1 dB
///     for every preset.
final class LoudnessConformPreset {
  LoudnessConformPreset({
    required this.id,
    required double targetIntegratedLufs,
    required double maxLoudnessRangeLu,
    required double loudnormTargetLra,
    required double truePeakCeilingDbTp,
    required double integratedToleranceLu,
    required double truePeakToleranceDb,
  }) : targetIntegratedLufs = canonicalizeConformDouble(targetIntegratedLufs),
       maxLoudnessRangeLu = canonicalizeConformDouble(maxLoudnessRangeLu),
       loudnormTargetLra = canonicalizeConformDouble(loudnormTargetLra),
       truePeakCeilingDbTp = canonicalizeConformDouble(truePeakCeilingDbTp),
       integratedToleranceLu = canonicalizeConformDouble(integratedToleranceLu),
       truePeakToleranceDb = canonicalizeConformDouble(truePeakToleranceDb) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'targetIntegratedLufs',
    'maxLoudnessRangeLu',
    'loudnormTargetLra',
    'truePeakCeilingDbTp',
    'integratedToleranceLu',
    'truePeakToleranceDb',
  ];

  final LoudnessConformPresetId id;

  /// Target integrated loudness, in LUFS.
  final double targetIntegratedLufs;

  /// Recommended LRA ceiling for this delivery target, in LU.
  final double maxLoudnessRangeLu;

  /// Value written into two-pass FFmpeg `loudnorm` `LRA`, in LU.
  final double loudnormTargetLra;

  /// True-peak ceiling, in dBTP.
  final double truePeakCeilingDbTp;

  /// Half-width acceptance window around [targetIntegratedLufs], in LU.
  final double integratedToleranceLu;

  /// Allowed overshoot above [truePeakCeilingDbTp], in dB.
  final double truePeakToleranceDb;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// 广播电视 EBU R128：-23 LUFS / -1.0 dBTP，LRA 上限 18 LU。
  static final ebuR128Broadcast = LoudnessConformPreset(
    id: LoudnessConformPresetId.ebuR128Broadcast,
    targetIntegratedLufs: -23.0,
    maxLoudnessRangeLu: 18.0,
    loudnormTargetLra: 11.0,
    truePeakCeilingDbTp: -1.0,
    integratedToleranceLu: 1.0,
    truePeakToleranceDb: 0.1,
  );

  /// YouTube 流媒体：-14 LUFS / -1.0 dBTP，LRA 上限 20 LU。
  static final youtubeStreaming = LoudnessConformPreset(
    id: LoudnessConformPresetId.youtubeStreaming,
    targetIntegratedLufs: -14.0,
    maxLoudnessRangeLu: 20.0,
    loudnormTargetLra: 11.0,
    truePeakCeilingDbTp: -1.0,
    integratedToleranceLu: 1.0,
    truePeakToleranceDb: 0.1,
  );

  /// Spotify 播客：-16 LUFS / -1.0 dBTP，LRA 上限 16 LU。
  static final podcastSpotify = LoudnessConformPreset(
    id: LoudnessConformPresetId.podcastSpotify,
    targetIntegratedLufs: -16.0,
    maxLoudnessRangeLu: 16.0,
    loudnormTargetLra: 11.0,
    truePeakCeilingDbTp: -1.0,
    integratedToleranceLu: 1.0,
    truePeakToleranceDb: 0.1,
  );

  /// Netflix 交付：-27 LUFS / -2.0 dBTP，LRA 上限 20 LU，综合响度容差 ±2 LU。
  static final netflixDelivery = LoudnessConformPreset(
    id: LoudnessConformPresetId.netflixDelivery,
    targetIntegratedLufs: -27.0,
    maxLoudnessRangeLu: 20.0,
    loudnormTargetLra: 11.0,
    truePeakCeilingDbTp: -2.0,
    integratedToleranceLu: 2.0,
    truePeakToleranceDb: 0.1,
  );

  static final List<LoudnessConformPreset> catalog = <LoudnessConformPreset>[
    ebuR128Broadcast,
    youtubeStreaming,
    podcastSpotify,
    netflixDelivery,
  ];

  static LoudnessConformPreset byId(LoudnessConformPresetId id) {
    switch (id) {
      case LoudnessConformPresetId.ebuR128Broadcast:
        return ebuR128Broadcast;
      case LoudnessConformPresetId.youtubeStreaming:
        return youtubeStreaming;
      case LoudnessConformPresetId.podcastSpotify:
        return podcastSpotify;
      case LoudnessConformPresetId.netflixDelivery:
        return netflixDelivery;
    }
  }

  static LoudnessConformPreset fromId(String id) =>
      byId(LoudnessConformPresetId.fromId(id));

  void _validate() {
    requireInRange(
      targetIntegratedLufs,
      'targetIntegratedLufs',
      loudnessConformTargetIMin,
      loudnessConformTargetIMax,
    );
    requireInRange(
      maxLoudnessRangeLu,
      'maxLoudnessRangeLu',
      loudnessConformLraMin,
      loudnessConformLraMax,
    );
    requireInRange(
      loudnormTargetLra,
      'loudnormTargetLra',
      loudnessConformTargetLraMin,
      loudnessConformTargetLraMax,
    );
    requireInRange(
      truePeakCeilingDbTp,
      'truePeakCeilingDbTp',
      loudnessConformTargetTpMin,
      loudnessConformTargetTpMax,
    );
    requireInRange(
      integratedToleranceLu,
      'integratedToleranceLu',
      loudnessConformToleranceMin,
      loudnessConformToleranceMax,
    );
    requireInRange(
      truePeakToleranceDb,
      'truePeakToleranceDb',
      loudnessConformToleranceMin,
      loudnessConformToleranceMax,
    );
    if (loudnormTargetLra - maxLoudnessRangeLu > loudnessConformEpsilonDb) {
      throw ArgumentError.value(
        loudnormTargetLra,
        'loudnormTargetLra',
        'must be <= maxLoudnessRangeLu',
      );
    }
  }

  bool integratedInTolerance(double integratedLufs) {
    requireFinite(integratedLufs, 'integratedLufs');
    return (integratedLufs - targetIntegratedLufs).abs() <=
        integratedToleranceLu + loudnessConformEpsilonDb;
  }

  bool truePeakInTolerance(double truePeakDbTp) {
    requireFinite(truePeakDbTp, 'truePeakDbTp');
    return truePeakDbTp <=
        truePeakCeilingDbTp + truePeakToleranceDb + loudnessConformEpsilonDb;
  }

  bool loudnessRangeWithinCap(double loudnessRangeLu) {
    requireFinite(loudnessRangeLu, 'loudnessRangeLu');
    return loudnessRangeLu <= maxLoudnessRangeLu + loudnessConformEpsilonDb;
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'targetIntegratedLufs': targetIntegratedLufs,
    'maxLoudnessRangeLu': maxLoudnessRangeLu,
    'loudnormTargetLra': loudnormTargetLra,
    'truePeakCeilingDbTp': truePeakCeilingDbTp,
    'integratedToleranceLu': integratedToleranceLu,
    'truePeakToleranceDb': truePeakToleranceDb,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static LoudnessConformPreset fromJson(Map<String, Object?> json) {
    final id = LoudnessConformPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    return LoudnessConformPreset(
      id: id,
      targetIntegratedLufs: requireJsonFiniteArg(json, 'targetIntegratedLufs'),
      maxLoudnessRangeLu: requireJsonFiniteArg(json, 'maxLoudnessRangeLu'),
      loudnormTargetLra: requireJsonFiniteArg(json, 'loudnormTargetLra'),
      truePeakCeilingDbTp: requireJsonFiniteArg(json, 'truePeakCeilingDbTp'),
      integratedToleranceLu: requireJsonFiniteArg(
        json,
        'integratedToleranceLu',
      ),
      truePeakToleranceDb: requireJsonFiniteArg(json, 'truePeakToleranceDb'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LoudnessConformPreset &&
        other.id == id &&
        other.targetIntegratedLufs == targetIntegratedLufs &&
        other.maxLoudnessRangeLu == maxLoudnessRangeLu &&
        other.loudnormTargetLra == loudnormTargetLra &&
        other.truePeakCeilingDbTp == truePeakCeilingDbTp &&
        other.integratedToleranceLu == integratedToleranceLu &&
        other.truePeakToleranceDb == truePeakToleranceDb;
  }

  @override
  int get hashCode => Object.hash(
    id,
    targetIntegratedLufs,
    maxLoudnessRangeLu,
    loudnormTargetLra,
    truePeakCeilingDbTp,
    integratedToleranceLu,
    truePeakToleranceDb,
  );
}
