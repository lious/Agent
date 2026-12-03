/// Industry loudness standard presets (EBU / ATSC / platform / short
/// form). Web-safe: no dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import '../codes.dart';
import 'canonical_json.dart';

/// Five catalogued Integrated LUFS / True-Peak targets used by
/// [LoudnessComplianceAuditor] and [MultiChannelBusMixer] limiter plans.
///
/// Identifiers are stable kebab-case strings. [lufsToleranceLu] is the
/// half-width acceptance window around [targetLufs] (so EBU R128 uses
/// ±1.0 LU, which covers both the official ±0.5 LU window and typical
/// two-pass FFmpeg `loudnorm` error). [maxLoudnessRangeLu] is a
/// recommended LRA ceiling, not a hard delivery requirement of every
/// standard.
final class LoudnessStandardPreset {
  const LoudnessStandardPreset({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.targetLufs,
    required this.truePeakCeilingDbtp,
    required this.lufsToleranceLu,
    required this.maxLoudnessRangeLu,
  });

  final String id;
  final String nameZh;
  final String nameEn;
  final double targetLufs;
  final double truePeakCeilingDbtp;
  final double lufsToleranceLu;
  final double maxLoudnessRangeLu;

  /// LRA value written into two-pass FFmpeg `loudnorm` (EBU Tech 3343
  /// general-programme target of 11 LU, unless the preset cap is tighter).
  double get loudnormTargetLra {
    const generalProgrammeLra = 11.0;
    return maxLoudnessRangeLu < generalProgrammeLra
        ? maxLoudnessRangeLu
        : generalProgrammeLra;
  }

  static const ebuR128 = LoudnessStandardPreset(
    id: 'ebu-r128',
    nameZh: 'EBU R128',
    nameEn: 'EBU R128',
    targetLufs: -23.0,
    truePeakCeilingDbtp: -1.0,
    lufsToleranceLu: 1.0,
    maxLoudnessRangeLu: 20.0,
  );

  static const atscA85 = LoudnessStandardPreset(
    id: 'atsc-a85',
    nameZh: 'ATSC A/85',
    nameEn: 'ATSC A/85',
    targetLufs: -24.0,
    truePeakCeilingDbtp: -2.0,
    lufsToleranceLu: 2.0,
    maxLoudnessRangeLu: 20.0,
  );

  static const youtube = LoudnessStandardPreset(
    id: 'youtube',
    nameZh: 'YouTube',
    nameEn: 'YouTube',
    targetLufs: -14.0,
    truePeakCeilingDbtp: -1.0,
    lufsToleranceLu: 1.0,
    maxLoudnessRangeLu: 20.0,
  );

  static const applePodcasts = LoudnessStandardPreset(
    id: 'apple-podcasts',
    nameZh: 'Apple 播客',
    nameEn: 'Apple Podcasts',
    targetLufs: -16.0,
    truePeakCeilingDbtp: -1.0,
    lufsToleranceLu: 1.0,
    maxLoudnessRangeLu: 16.0,
  );

  static const shortVideoVertical = LoudnessStandardPreset(
    id: 'short-video-vertical',
    nameZh: '短视频竖屏',
    nameEn: 'Short-form vertical video',
    targetLufs: -14.0,
    truePeakCeilingDbtp: -1.0,
    lufsToleranceLu: 1.0,
    maxLoudnessRangeLu: 11.0,
  );

  static const List<LoudnessStandardPreset> catalog = [
    ebuR128,
    atscA85,
    youtube,
    applePodcasts,
    shortVideoVertical,
  ];

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'targetLufs',
    'truePeakCeilingDbtp',
    'lufsToleranceLu',
    'maxLoudnessRangeLu',
  ];

  static LoudnessStandardPreset byId(String id) {
    return catalog.firstWhere(
      (preset) => preset.id == id,
      orElse: () =>
          throw ArgumentError('unknown loudness standard preset: $id'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'targetLufs': targetLufs,
    'truePeakCeilingDbtp': truePeakCeilingDbtp,
    'lufsToleranceLu': lufsToleranceLu,
    'maxLoudnessRangeLu': maxLoudnessRangeLu,
  };

  /// Deterministic canonical encoding with [jsonKeys] order.
  String toCanonicalJson() => encodeCanonicalJson(toJson());

  static LoudnessStandardPreset fromJson(Map<String, Object?> json) {
    final id = requireJsonString(json, 'id');
    if (id.isEmpty) {
      throw const StudioException(dspUnsupportedLayout, 'preset.id');
    }
    final preset = LoudnessStandardPreset(
      id: id,
      nameZh: requireJsonString(json, 'nameZh'),
      nameEn: requireJsonString(json, 'nameEn'),
      targetLufs: requireJsonFinite(json, 'targetLufs'),
      truePeakCeilingDbtp: requireJsonFinite(json, 'truePeakCeilingDbtp'),
      lufsToleranceLu: requireJsonFinite(json, 'lufsToleranceLu'),
      maxLoudnessRangeLu: requireJsonFinite(json, 'maxLoudnessRangeLu'),
    );
    if (preset.lufsToleranceLu < 0 || preset.maxLoudnessRangeLu < 0) {
      throw const StudioException(dspUnsupportedLayout, 'preset.range');
    }
    return preset;
  }

  @override
  bool operator ==(Object other) {
    return other is LoudnessStandardPreset &&
        other.id == id &&
        other.nameZh == nameZh &&
        other.nameEn == nameEn &&
        other.targetLufs == targetLufs &&
        other.truePeakCeilingDbtp == truePeakCeilingDbtp &&
        other.lufsToleranceLu == lufsToleranceLu &&
        other.maxLoudnessRangeLu == maxLoudnessRangeLu;
  }

  @override
  int get hashCode => Object.hash(
    id,
    nameZh,
    nameEn,
    targetLufs,
    truePeakCeilingDbtp,
    lufsToleranceLu,
    maxLoudnessRangeLu,
  );
}
