/// Mix-bus role for one stem track. Web-safe: no dart:io.
library;

/// Four catalogued stem roles used by [StemMixTemplate] and
/// [StemMasteringPlanner]. [id] is the stable wire string.
enum AudioStemRole {
  dialogue('dialogue', '对白', 'Dialogue'),
  music('music', '音乐', 'Music'),
  sfx('sfx', '音效', 'SFX'),
  ambience('ambience', '环境声', 'Ambience');

  const AudioStemRole(this.id, this.nameZh, this.nameEn);

  final String id;
  final String nameZh;
  final String nameEn;

  /// Dialogue is stripped from a Music & Effects (M&E) international
  /// print. Every other role is retained.
  bool get includedInMusicAndEffects => this != AudioStemRole.dialogue;

  static const List<AudioStemRole> catalog = AudioStemRole.values;

  static AudioStemRole fromId(String id) {
    return AudioStemRole.values.firstWhere(
      (value) => value.id == id,
      orElse: () =>
          throw ArgumentError.value(id, 'role', 'unknown audio stem role'),
    );
  }
}
