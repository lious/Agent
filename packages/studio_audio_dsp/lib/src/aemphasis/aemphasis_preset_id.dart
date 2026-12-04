/// Built-in standalone de-emphasis preset identifiers.
/// Web-safe: no dart:io.
library;

/// Catalogued standalone de-emphasis styles for [AemphasisPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 32.04 brief. The occupied dialogue-cleanup
/// identifier `outdoor_wind_rumble`, the rumble highpass
/// identifiers `rumble_cut_40` / `rumble_cut_80` /
/// `rumble_cut_120`, the hiss lowpass identifiers
/// `hiss_cut_8k` / `hiss_cut_10k` / `hiss_cut_12k`, and the
/// mains-hum identifiers `hum_notch_50` / `hum_notch_60` /
/// `hum_notch_50_harmonics` / `hum_notch_60_harmonics` are
/// intentionally absent.
enum AemphasisPresetId {
  deemphCd('deemph_cd', '去加重 CD', 'De-emphasis CD'),
  deemphRiaa('deemph_riaa', '去加重 RIAA', 'De-emphasis RIAA'),
  deemph75fm('deemph_75fm', '去加重 75 微秒 FM', 'De-emphasis 75 µs FM'),
  deemph50fm('deemph_50fm', '去加重 50 微秒 FM', 'De-emphasis 50 µs FM'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const AemphasisPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<AemphasisPresetId> catalog = <AemphasisPresetId>[
    AemphasisPresetId.deemphCd,
    AemphasisPresetId.deemphRiaa,
    AemphasisPresetId.deemph75fm,
    AemphasisPresetId.deemph50fm,
    AemphasisPresetId.reportOnly,
  ];

  /// True when this preset must not emit an `aemphasis` filter.
  bool get reportsOnly => this == AemphasisPresetId.reportOnly;

  static AemphasisPresetId fromId(String id) {
    return AemphasisPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown standalone de-emphasis preset',
      ),
    );
  }
}
