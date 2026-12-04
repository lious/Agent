/// Built-in impulse declick preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued declick styles for [DeclickPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 25.04 brief.
enum DeclickPresetId {
  dialoguePops('dialogue_pops', '对白口声脉冲', 'Dialogue Pops'),
  jumpEditTicks('jump_edit_ticks', '镜头内嘀声', 'Jump Edit Ticks'),
  vinylCrackle('vinyl_crackle', '密纹细碎脉冲', 'Vinyl Crackle'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const DeclickPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DeclickPresetId> catalog = <DeclickPresetId>[
    DeclickPresetId.dialoguePops,
    DeclickPresetId.jumpEditTicks,
    DeclickPresetId.vinylCrackle,
    DeclickPresetId.reportOnly,
  ];

  /// True when this preset must not emit a repair filter.
  bool get reportsOnly => this == DeclickPresetId.reportOnly;

  static DeclickPresetId fromId(String id) {
    return DeclickPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown impulse declick preset',
      ),
    );
  }
}
