/// Built-in dialogue cleanup / mastering preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued voice-repair starting points for
/// [DialogueCleanupPlanner]. Identifiers are stable snake_case
/// strings matching the Increment 20.01 brief.
enum DialogueCleanupPresetId {
  podcastCloseMic('podcast_close_mic', '播客近讲麦', 'Podcast Close Mic'),
  interviewRoomReverb(
    'interview_room_reverb',
    '访谈室内混响',
    'Interview Room Reverb',
  ),
  outdoorWindRumble('outdoor_wind_rumble', '户外风噪隆隆声', 'Outdoor Wind Rumble'),
  broadcastVoiceover('broadcast_voiceover', '广播配音', 'Broadcast Voiceover');

  const DialogueCleanupPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DialogueCleanupPresetId> catalog =
      <DialogueCleanupPresetId>[
        DialogueCleanupPresetId.podcastCloseMic,
        DialogueCleanupPresetId.interviewRoomReverb,
        DialogueCleanupPresetId.outdoorWindRumble,
        DialogueCleanupPresetId.broadcastVoiceover,
      ];

  static DialogueCleanupPresetId fromId(String id) {
    return DialogueCleanupPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown dialogue cleanup preset',
      ),
    );
  }
}
