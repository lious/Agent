/// Built-in standalone mains-hum notch preset identifiers.
/// Web-safe: no dart:io.
library;

/// Catalogued standalone mains-hum notch styles for
/// [MainsHumNotchPlanner]. Identifiers are stable snake_case
/// strings matching the Increment 31.04 brief. The occupied
/// dialogue-cleanup identifier `outdoor_wind_rumble`, the rumble
/// highpass identifiers `rumble_cut_40` / `rumble_cut_80` /
/// `rumble_cut_120`, and the hiss lowpass identifiers
/// `hiss_cut_8k` / `hiss_cut_10k` / `hiss_cut_12k` are
/// intentionally absent.
enum MainsHumNotchPresetId {
  humNotch50('hum_notch_50', '市电陷波 50 赫兹', 'Mains hum notch 50 Hz'),
  humNotch60('hum_notch_60', '市电陷波 60 赫兹', 'Mains hum notch 60 Hz'),
  humNotch50Harmonics(
    'hum_notch_50_harmonics',
    '市电陷波 50 赫兹加奇次谐波',
    'Mains hum notch 50 Hz plus odd harmonics',
  ),
  humNotch60Harmonics(
    'hum_notch_60_harmonics',
    '市电陷波 60 赫兹加奇次谐波',
    'Mains hum notch 60 Hz plus odd harmonics',
  ),
  reportOnly('report_only', '仅报告', 'Report Only');

  const MainsHumNotchPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<MainsHumNotchPresetId> catalog = <MainsHumNotchPresetId>[
    MainsHumNotchPresetId.humNotch50,
    MainsHumNotchPresetId.humNotch60,
    MainsHumNotchPresetId.humNotch50Harmonics,
    MainsHumNotchPresetId.humNotch60Harmonics,
    MainsHumNotchPresetId.reportOnly,
  ];

  /// True when this preset must not emit a `bandreject` filter.
  bool get reportsOnly => this == MainsHumNotchPresetId.reportOnly;

  /// True when the catalogued style stacks odd harmonics on the
  /// fundamental (3F and 5F) in addition to F itself.
  bool get includesOddHarmonics =>
      this == MainsHumNotchPresetId.humNotch50Harmonics ||
      this == MainsHumNotchPresetId.humNotch60Harmonics;

  static MainsHumNotchPresetId fromId(String id) {
    return MainsHumNotchPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown standalone mains-hum notch preset',
      ),
    );
  }
}
