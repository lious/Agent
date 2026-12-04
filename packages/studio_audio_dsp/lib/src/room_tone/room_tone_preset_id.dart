/// Built-in room-tone / ambience heal preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued fill starting points for [RoomTonePlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 22.01 brief.
enum RoomTonePresetId {
  dialogueEdit('dialogue_edit', '对白剪辑填补', 'Dialogue Edit'),
  interviewRoom('interview_room', '访谈房间声', 'Interview Room'),
  podcastBooth('podcast_booth', '播客隔音间', 'Podcast Booth'),
  outdoorAmbience('outdoor_ambience', '户外环境声', 'Outdoor Ambience');

  const RoomTonePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<RoomTonePresetId> catalog = <RoomTonePresetId>[
    RoomTonePresetId.dialogueEdit,
    RoomTonePresetId.interviewRoom,
    RoomTonePresetId.podcastBooth,
    RoomTonePresetId.outdoorAmbience,
  ];

  static RoomTonePresetId fromId(String id) {
    return RoomTonePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () =>
          throw ArgumentError.value(id, 'presetId', 'unknown room-tone preset'),
    );
  }
}
