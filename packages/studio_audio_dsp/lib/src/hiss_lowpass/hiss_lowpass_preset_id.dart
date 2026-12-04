/// Built-in standalone hiss lowpass preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued standalone hiss lowpass styles for
/// [HissLowpassPlanner]. Identifiers are stable snake_case strings
/// matching the Increment 30.04 brief. The occupied dialogue-cleanup
/// identifier `outdoor_wind_rumble` and the rumble highpass
/// identifiers `rumble_cut_40` / `rumble_cut_80` / `rumble_cut_120`
/// are intentionally absent.
enum HissLowpassPresetId {
  hissCut8k('hiss_cut_8k', '嘶声切除 8 千赫', 'Hiss cut 8 kHz'),
  hissCut10k('hiss_cut_10k', '嘶声切除 10 千赫', 'Hiss cut 10 kHz'),
  hissCut12k('hiss_cut_12k', '嘶声切除 12 千赫', 'Hiss cut 12 kHz'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const HissLowpassPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<HissLowpassPresetId> catalog = <HissLowpassPresetId>[
    HissLowpassPresetId.hissCut8k,
    HissLowpassPresetId.hissCut10k,
    HissLowpassPresetId.hissCut12k,
    HissLowpassPresetId.reportOnly,
  ];

  /// True when this preset must not emit a `lowpass` filter.
  bool get reportsOnly => this == HissLowpassPresetId.reportOnly;

  static HissLowpassPresetId fromId(String id) {
    return HissLowpassPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown standalone hiss lowpass preset',
      ),
    );
  }
}
