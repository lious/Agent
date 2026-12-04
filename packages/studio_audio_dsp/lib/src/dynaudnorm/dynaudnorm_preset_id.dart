/// Built-in standalone dynamic-loudness-normalization preset
/// identifiers. Web-safe: no dart:io.
library;

/// Catalogued standalone dynaudnorm styles for
/// [DynaudnormPlanner]. Identifiers are stable snake_case
/// strings matching the Increment 34.04 brief. The occupied
/// stereo-widen identifiers `stereo_widen_mild` /
/// `stereo_widen_strong`, the de-emphasis identifiers
/// `deemph_cd` / `deemph_riaa` / `deemph_75fm` / `deemph_50fm`,
/// the dialogue-cleanup identifier `outdoor_wind_rumble`, the
/// rumble highpass identifiers `rumble_cut_40` /
/// `rumble_cut_80` / `rumble_cut_120`, the hiss lowpass
/// identifiers `hiss_cut_8k` / `hiss_cut_10k` / `hiss_cut_12k`,
/// and the mains-hum identifiers `hum_notch_50` /
/// `hum_notch_60` / `hum_notch_50_harmonics` /
/// `hum_notch_60_harmonics` are intentionally absent.
enum DynaudnormPresetId {
  dynaudnormMild('dynaudnorm_mild', '轻度动态响度归一', 'Dynamic Loudness Mild'),
  dynaudnormStrong(
    'dynaudnorm_strong',
    '强烈动态响度归一',
    'Dynamic Loudness Strong',
  ),
  reportOnly('report_only', '仅报告', 'Report Only');

  const DynaudnormPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DynaudnormPresetId> catalog = <DynaudnormPresetId>[
    DynaudnormPresetId.dynaudnormMild,
    DynaudnormPresetId.dynaudnormStrong,
    DynaudnormPresetId.reportOnly,
  ];

  /// True when this preset must not emit a `dynaudnorm` filter.
  bool get reportsOnly => this == DynaudnormPresetId.reportOnly;

  static DynaudnormPresetId fromId(String id) {
    return DynaudnormPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown standalone dynaudnorm preset',
      ),
    );
  }
}
