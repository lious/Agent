/// Built-in programme loudness conformity preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued delivery targets for [LoudnessConformPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 21.01 brief.
enum LoudnessConformPresetId {
  ebuR128Broadcast('ebu_r128_broadcast', '广播电视 EBU R128', 'EBU R128 Broadcast'),
  youtubeStreaming('youtube_streaming', 'YouTube 流媒体', 'YouTube Streaming'),
  podcastSpotify('podcast_spotify', 'Spotify 播客', 'Spotify Podcast'),
  netflixDelivery('netflix_delivery', 'Netflix 交付', 'Netflix Delivery');

  const LoudnessConformPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<LoudnessConformPresetId> catalog =
      <LoudnessConformPresetId>[
        LoudnessConformPresetId.ebuR128Broadcast,
        LoudnessConformPresetId.youtubeStreaming,
        LoudnessConformPresetId.podcastSpotify,
        LoudnessConformPresetId.netflixDelivery,
      ];

  static LoudnessConformPresetId fromId(String id) {
    return LoudnessConformPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown loudness conformity preset',
      ),
    );
  }
}
