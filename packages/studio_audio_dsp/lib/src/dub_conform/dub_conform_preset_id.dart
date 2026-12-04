/// Built-in dub / VO timing-conform preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued rate windows for [DubConformPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 23.01 brief.
enum DubConformPresetId {
  interviewVo('interview_vo', '访谈配音', 'Interview VO'),
  documentaryNarration(
    'documentary_narration',
    '纪录片旁白',
    'Documentary Narration',
  ),
  dramaLipSyncSafe('drama_lip_sync_safe', '剧情对口型保险', 'Drama Lip-Sync Safe'),
  podcastInsert('podcast_insert', '播客插入段', 'Podcast Insert');

  const DubConformPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DubConformPresetId> catalog = <DubConformPresetId>[
    DubConformPresetId.interviewVo,
    DubConformPresetId.documentaryNarration,
    DubConformPresetId.dramaLipSyncSafe,
    DubConformPresetId.podcastInsert,
  ];

  static DubConformPresetId fromId(String id) {
    return DubConformPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown dub / VO timing-conform preset',
      ),
    );
  }
}
