/// Built-in standalone stereo-widen preset identifiers.
/// Web-safe: no dart:io.
library;

/// Catalogued standalone stereo-widen styles for
/// [ExtrastereoPlanner]. Identifiers are stable snake_case
/// strings matching the Increment 33.04 brief. The occupied
/// de-emphasis identifiers `deemph_cd` / `deemph_riaa` /
/// `deemph_75fm` / `deemph_50fm`, the dialogue-cleanup
/// identifier `outdoor_wind_rumble`, the rumble highpass
/// identifiers `rumble_cut_40` / `rumble_cut_80` /
/// `rumble_cut_120`, the hiss lowpass identifiers
/// `hiss_cut_8k` / `hiss_cut_10k` / `hiss_cut_12k`, and the
/// mains-hum identifiers `hum_notch_50` / `hum_notch_60` /
/// `hum_notch_50_harmonics` / `hum_notch_60_harmonics` are
/// intentionally absent.
enum ExtrastereoPresetId {
  stereoWidenMild('stereo_widen_mild', '轻度立体声加宽', 'Stereo Widen Mild'),
  stereoWidenStrong(
    'stereo_widen_strong',
    '强烈立体声加宽',
    'Stereo Widen Strong',
  ),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ExtrastereoPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ExtrastereoPresetId> catalog = <ExtrastereoPresetId>[
    ExtrastereoPresetId.stereoWidenMild,
    ExtrastereoPresetId.stereoWidenStrong,
    ExtrastereoPresetId.reportOnly,
  ];

  /// True when this preset must not emit an `extrastereo` filter.
  bool get reportsOnly => this == ExtrastereoPresetId.reportOnly;

  static ExtrastereoPresetId fromId(String id) {
    return ExtrastereoPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown standalone stereo-widen preset',
      ),
    );
  }
}
