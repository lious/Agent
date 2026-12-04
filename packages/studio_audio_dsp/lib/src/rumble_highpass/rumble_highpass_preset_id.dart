/// Built-in standalone rumble highpass preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued standalone rumble highpass styles for
/// [RumbleHighpassPlanner]. Identifiers are stable snake_case strings
/// matching the Increment 29.04 brief. The occupied dialogue-cleanup
/// identifier `outdoor_wind_rumble` is intentionally absent.
enum RumbleHighpassPresetId {
  rumbleCut40('rumble_cut_40', '隆隆切除 40 赫兹', 'Rumble cut 40 Hz'),
  rumbleCut80('rumble_cut_80', '隆隆切除 80 赫兹', 'Rumble cut 80 Hz'),
  rumbleCut120('rumble_cut_120', '隆隆切除 120 赫兹', 'Rumble cut 120 Hz'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const RumbleHighpassPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<RumbleHighpassPresetId> catalog = <RumbleHighpassPresetId>[
    RumbleHighpassPresetId.rumbleCut40,
    RumbleHighpassPresetId.rumbleCut80,
    RumbleHighpassPresetId.rumbleCut120,
    RumbleHighpassPresetId.reportOnly,
  ];

  /// True when this preset must not emit a `highpass` filter.
  bool get reportsOnly => this == RumbleHighpassPresetId.reportOnly;

  static RumbleHighpassPresetId fromId(String id) {
    return RumbleHighpassPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown standalone rumble highpass preset',
      ),
    );
  }
}
