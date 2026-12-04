/// Built-in limiter-repair (adeclip) preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued adeclip styles for [AdeclipPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 26.04 brief.
enum AdeclipPresetId {
  dialogueSoft('dialogue_soft', '对白轻修', 'Dialogue Soft'),
  livePeak('live_peak', '现场峰值修复', 'Live Peak'),
  musicTransientSafe('music_transient_safe', '音乐瞬态保守', 'Music Transient Safe'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const AdeclipPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<AdeclipPresetId> catalog = <AdeclipPresetId>[
    AdeclipPresetId.dialogueSoft,
    AdeclipPresetId.livePeak,
    AdeclipPresetId.musicTransientSafe,
    AdeclipPresetId.reportOnly,
  ];

  /// True when this preset must not emit a repair filter.
  bool get reportsOnly => this == AdeclipPresetId.reportOnly;

  static AdeclipPresetId fromId(String id) {
    return AdeclipPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown adeclip repair preset',
      ),
    );
  }
}
