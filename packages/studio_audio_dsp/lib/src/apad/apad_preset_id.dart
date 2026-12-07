/// Built-in standalone program-silence-pad preset identifiers.
/// Web-safe: no dart:io.
library;

/// Catalogued standalone apad styles for [ApadPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 35.04 brief. Occupied dynaudnorm, stereo-widen,
/// de-emphasis, dialogue-cleanup, rumble, hiss, and mains-hum
/// identifiers are intentionally absent.
enum ApadPresetId {
  apad1s('apad_1s', '节目静音垫长 1 秒', 'Program Silence Pad 1s'),
  apadWhole4s('apad_whole_4s', '节目静音垫到 4 秒', 'Program Silence Pad Whole 4s'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ApadPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ApadPresetId> catalog = <ApadPresetId>[
    ApadPresetId.apad1s,
    ApadPresetId.apadWhole4s,
    ApadPresetId.reportOnly,
  ];

  /// True when this preset must not emit an `apad` filter.
  bool get reportsOnly => this == ApadPresetId.reportOnly;

  /// True when the catalogued apply path uses `pad_dur`.
  bool get usesPadDur => this == ApadPresetId.apad1s;

  /// True when the catalogued apply path uses `whole_dur`.
  bool get usesWholeDur => this == ApadPresetId.apadWhole4s;

  static ApadPresetId fromId(String id) {
    return ApadPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown standalone apad preset',
      ),
    );
  }
}
