/// Built-in audio finisher-bake chain preset identifiers.
/// Web-safe: no dart:io.
library;

/// Catalogued bake-chain identifiers for [AudioFinisherBakePlanner].
/// Wire ids are stable snake_case strings matching Increment 36.04.
/// Occupied child planner ids (`dynaudnorm_*` / `apad_*` / …) are
/// intentionally absent; bake chains use the `audio_bake_*` prefix.
enum AudioFinisherBakePresetId {
  audioBakeDynaudnormMildThenApad1s(
    'audio_bake_dynaudnorm_mild_then_apad_1s',
    '轻度动态响度后垫静音 1 秒',
    'Dynaudnorm Mild Then Apad 1s Bake',
  ),
  reportOnly('report_only', '仅报告', 'Report Only');

  const AudioFinisherBakePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<AudioFinisherBakePresetId> catalog =
      <AudioFinisherBakePresetId>[
    AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s,
    AudioFinisherBakePresetId.reportOnly,
  ];

  /// True when this preset must not emit a bake filter.
  bool get reportsOnly => this == AudioFinisherBakePresetId.reportOnly;

  static AudioFinisherBakePresetId fromId(String id) {
    return AudioFinisherBakePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown audio finisher-bake preset',
      ),
    );
  }
}
