/// Built-in generic A/V delay preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued generic A/V delay styles for [AvDelayPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 28.04 brief.
enum AvDelayPresetId {
  audioLag40ms('audio_lag_40ms', '口播延迟 40 毫秒', 'Talk-track 40 ms lag'),
  audioLag80ms('audio_lag_80ms', '口播延迟 80 毫秒', 'Talk-track 80 ms lag'),
  stereoUniform20ms(
    'stereo_uniform_20ms',
    '立体声统一 20 毫秒',
    'Stereo uniform 20 ms',
  ),
  reportOnly('report_only', '仅报告', 'Report Only');

  const AvDelayPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<AvDelayPresetId> catalog = <AvDelayPresetId>[
    AvDelayPresetId.audioLag40ms,
    AvDelayPresetId.audioLag80ms,
    AvDelayPresetId.stereoUniform20ms,
    AvDelayPresetId.reportOnly,
  ];

  /// True when this preset must not emit an `adelay` filter.
  bool get reportsOnly => this == AvDelayPresetId.reportOnly;

  static AvDelayPresetId fromId(String id) {
    return AvDelayPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown generic A/V delay preset',
      ),
    );
  }
}
