/// Built-in dialogue / voice-over auto-ducking presets. Web-safe: no dart:io.
library;

/// Four catalogued music-under-dialogue starting points for
/// [AutoDuckingSpec] and [SidechainDuckingPlanner]. Identifiers are
/// stable snake_case strings matching the Increment 15.01 brief.
enum AutoDuckingPreset {
  podcastDialogue('podcast_dialogue', '播客对白', 'Podcast Dialogue'),
  vlogVoiceover('vlog_voiceover', 'Vlog 口播', 'Vlog Voiceover'),
  cinematicSubtle('cinematic_subtle', '电影轻闪避', 'Cinematic Subtle'),
  aggressiveBroadcast('aggressive_broadcast', '广播强压', 'Aggressive Broadcast');

  const AutoDuckingPreset(this.id, this.nameZh, this.nameEn);

  final String id;
  final String nameZh;
  final String nameEn;

  static const List<AutoDuckingPreset> catalog = <AutoDuckingPreset>[
    AutoDuckingPreset.podcastDialogue,
    AutoDuckingPreset.vlogVoiceover,
    AutoDuckingPreset.cinematicSubtle,
    AutoDuckingPreset.aggressiveBroadcast,
  ];

  static AutoDuckingPreset fromId(String id) {
    return AutoDuckingPreset.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown auto-ducking preset',
      ),
    );
  }
}
