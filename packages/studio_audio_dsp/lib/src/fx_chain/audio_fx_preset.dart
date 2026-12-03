/// Built-in voice / narration FX-chain presets. Web-safe: no dart:io.
library;

/// Four catalogued voice and narration starting points for
/// [AudioFxChainPlanner]. Identifiers are stable kebab-case strings;
/// [nameEn] matches the product names in the Increment 13.01 brief.
enum AudioFxPreset {
  podcastVoice(
    'podcast-voice',
    '播客口播',
    'Podcast Voice',
  ),
  cinematicDialogue(
    'cinematic-dialogue',
    '电影对白',
    'Cinematic Dialogue',
  ),
  cleanNarration(
    'clean-narration',
    '纯净旁白',
    'Clean Narration',
  ),
  brightVocal(
    'bright-vocal',
    '明亮人声',
    'Bright Vocal',
  );

  const AudioFxPreset(this.id, this.nameZh, this.nameEn);

  final String id;
  final String nameZh;
  final String nameEn;

  static const List<AudioFxPreset> catalog = <AudioFxPreset>[
    AudioFxPreset.podcastVoice,
    AudioFxPreset.cinematicDialogue,
    AudioFxPreset.cleanNarration,
    AudioFxPreset.brightVocal,
  ];

  static AudioFxPreset fromId(String id) {
    return AudioFxPreset.values.firstWhere(
      (value) => value.id == id,
      orElse: () =>
          throw ArgumentError.value(id, 'presetId', 'unknown audio FX preset'),
    );
  }
}
