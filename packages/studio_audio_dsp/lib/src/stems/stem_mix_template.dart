/// Built-in and custom multi-stem mix / mastering templates.
/// Web-safe: no dart:io.
library;

import 'audio_stem_role.dart';
import 'stem_channel_rule.dart';
import 'stems_units.dart';

/// A named set of per-role channel rules plus a master true-peak ceiling.
///
/// Four catalogued presets cover common delivery styles. Callers may
/// also construct a custom template; [id] must be a non-empty string.
final class StemMixTemplate {
  StemMixTemplate({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required List<StemChannelRule> channels,
    required this.masterTruePeakCeilingDbTp,
    this.masterGainDb = 0.0,
  }) : channels = _normalizeChannels(channels) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'channels',
    'masterTruePeakCeilingDbTp',
    'masterGainDb',
  ];

  /// YouTube creator mix: slightly lifted dialogue, music under, −1.0 dBTP.
  static final StemMixTemplate youtubeCreatorMix = StemMixTemplate(
    id: 'youtube_creator_mix',
    nameZh: 'YouTube 创作者混音',
    nameEn: 'YouTube Creator Mix',
    masterTruePeakCeilingDbTp: -1.0,
    masterGainDb: 0.0,
    channels: [
      StemChannelRule(
        role: AudioStemRole.dialogue,
        gainDb: 1.5,
        pan: 0.0,
        highPassHz: 80.0,
      ),
      StemChannelRule(
        role: AudioStemRole.music,
        gainDb: -6.0,
        pan: 0.0,
        highPassHz: 40.0,
        lowPassHz: 16000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.sfx,
        gainDb: -1.0,
        pan: 0.0,
        highPassHz: 80.0,
        lowPassHz: 16000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.ambience,
        gainDb: -10.0,
        pan: 0.0,
        highPassHz: 80.0,
        lowPassHz: 12000.0,
      ),
    ],
  );

  /// Podcast / dialogue-first: strong vocal lift, deep music bed, −1.5 dBTP.
  static final StemMixTemplate podcastDialogueFirst = StemMixTemplate(
    id: 'podcast_dialogue_first',
    nameZh: '播客人声优先',
    nameEn: 'Podcast Dialogue First',
    masterTruePeakCeilingDbTp: -1.5,
    masterGainDb: 0.0,
    channels: [
      StemChannelRule(
        role: AudioStemRole.dialogue,
        gainDb: 3.0,
        pan: 0.0,
        highPassHz: 80.0,
        lowPassHz: 12000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.music,
        gainDb: -12.0,
        pan: 0.0,
        highPassHz: 120.0,
        lowPassHz: 10000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.sfx,
        gainDb: -8.0,
        pan: 0.0,
        highPassHz: 80.0,
        lowPassHz: 14000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.ambience,
        gainDb: -18.0,
        pan: 0.0,
        highPassHz: 100.0,
        lowPassHz: 8000.0,
      ),
    ],
  );

  /// Cinematic trailer: fuller spectrum, wide non-dialogue pan, −1.0 dBTP.
  static final StemMixTemplate cinematicTrailerWide = StemMixTemplate(
    id: 'cinematic_trailer_wide',
    nameZh: '电影预告宽声场',
    nameEn: 'Cinematic Trailer Wide',
    masterTruePeakCeilingDbTp: -1.0,
    masterGainDb: 0.0,
    channels: [
      StemChannelRule(
        role: AudioStemRole.dialogue,
        gainDb: 0.0,
        pan: 0.0,
        highPassHz: 70.0,
      ),
      StemChannelRule(
        role: AudioStemRole.music,
        gainDb: -3.0,
        pan: 0.0,
        highPassHz: 30.0,
      ),
      StemChannelRule(
        role: AudioStemRole.sfx,
        gainDb: 0.0,
        pan: 0.25,
        highPassHz: 50.0,
      ),
      StemChannelRule(
        role: AudioStemRole.ambience,
        gainDb: -6.0,
        pan: -0.15,
        highPassHz: 40.0,
      ),
    ],
  );

  /// Short-form punchy: tighter filters, sfx lift, +1 dB master into −1.0 dBTP.
  static final StemMixTemplate shortFormPunchy = StemMixTemplate(
    id: 'short_form_punchy',
    nameZh: '短视频强冲击',
    nameEn: 'Short Form Punchy',
    masterTruePeakCeilingDbTp: -1.0,
    masterGainDb: 1.0,
    channels: [
      StemChannelRule(
        role: AudioStemRole.dialogue,
        gainDb: 2.0,
        pan: 0.0,
        highPassHz: 100.0,
        lowPassHz: 14000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.music,
        gainDb: -4.0,
        pan: 0.0,
        highPassHz: 60.0,
        lowPassHz: 14000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.sfx,
        gainDb: 1.0,
        pan: 0.0,
        highPassHz: 80.0,
        lowPassHz: 16000.0,
      ),
      StemChannelRule(
        role: AudioStemRole.ambience,
        gainDb: -14.0,
        pan: 0.0,
        highPassHz: 120.0,
        lowPassHz: 10000.0,
      ),
    ],
  );

  static final List<StemMixTemplate> catalog = List<StemMixTemplate>.unmodifiable(
    [
      youtubeCreatorMix,
      podcastDialogueFirst,
      cinematicTrailerWide,
      shortFormPunchy,
    ],
  );

  final String id;
  final String nameZh;
  final String nameEn;

  /// Exactly one rule per [AudioStemRole], stored in enum declaration order.
  final List<StemChannelRule> channels;

  /// Master true-peak ceiling compiled to `alimiter` `limit`, in dBTP.
  final double masterTruePeakCeilingDbTp;

  /// Makeup (or cut) applied after the mix bus and before the limiter.
  final double masterGainDb;

  /// Linear amplitude expected by FFmpeg `alimiter=limit=`.
  double get masterLimiterLimitLinear =>
      limiterLinearFromCeilingDbTp(masterTruePeakCeilingDbTp);

  StemChannelRule ruleFor(AudioStemRole role) {
    return channels.firstWhere(
      (rule) => rule.role == role,
      orElse: () => throw StateError('missing channel rule for ${role.id}'),
    );
  }

  static StemMixTemplate fromId(String id) {
    return catalog.firstWhere(
      (template) => template.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'templateId',
        'unknown stem mix template',
      ),
    );
  }

  void _validate() {
    requireNonEmpty(id, 'id');
    requireNonEmpty(nameZh, 'nameZh');
    requireNonEmpty(nameEn, 'nameEn');
    requireInRange(
      masterTruePeakCeilingDbTp,
      'masterTruePeakCeilingDbTp',
      stemMasterCeilingDbTpMin,
      stemMasterCeilingDbTpMax,
    );
    requireInRange(
      masterGainDb,
      'masterGainDb',
      stemGainDbMin,
      stemGainDbMax,
    );
  }

  static List<StemChannelRule> _normalizeChannels(
    List<StemChannelRule> channels,
  ) {
    if (channels.length != AudioStemRole.values.length) {
      throw ArgumentError.value(
        channels.length,
        'channels',
        'must provide exactly one rule per AudioStemRole',
      );
    }
    final seen = <AudioStemRole>{};
    final byRole = <AudioStemRole, StemChannelRule>{};
    for (final rule in channels) {
      if (!seen.add(rule.role)) {
        throw ArgumentError.value(
          rule.role.id,
          'channels',
          'duplicate channel rule for ${rule.role.id}',
        );
      }
      byRole[rule.role] = rule;
    }
    return List<StemChannelRule>.unmodifiable([
      for (final role in AudioStemRole.values) byRole[role]!,
    ]);
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'channels': [for (final rule in channels) rule.toJson()],
    'masterTruePeakCeilingDbTp': masterTruePeakCeilingDbTp,
    'masterGainDb': masterGainDb,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static StemMixTemplate fromJson(Map<String, Object?> json) {
    return StemMixTemplate(
      id: requireJsonStringArg(json, 'id'),
      nameZh: requireJsonStringArg(json, 'nameZh'),
      nameEn: requireJsonStringArg(json, 'nameEn'),
      channels: [
        for (final item in requireJsonListArg(json, 'channels'))
          StemChannelRule.fromJson(asObjectMap(item, 'channels[]')),
      ],
      masterTruePeakCeilingDbTp: requireJsonFiniteArg(
        json,
        'masterTruePeakCeilingDbTp',
      ),
      masterGainDb: requireJsonFiniteArg(json, 'masterGainDb'),
    );
  }

  StemMixTemplate copyWith({
    String? id,
    String? nameZh,
    String? nameEn,
    List<StemChannelRule>? channels,
    double? masterTruePeakCeilingDbTp,
    double? masterGainDb,
  }) {
    return StemMixTemplate(
      id: id ?? this.id,
      nameZh: nameZh ?? this.nameZh,
      nameEn: nameEn ?? this.nameEn,
      channels: channels ?? this.channels,
      masterTruePeakCeilingDbTp:
          masterTruePeakCeilingDbTp ?? this.masterTruePeakCeilingDbTp,
      masterGainDb: masterGainDb ?? this.masterGainDb,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StemMixTemplate &&
        other.id == id &&
        other.nameZh == nameZh &&
        other.nameEn == nameEn &&
        other.masterTruePeakCeilingDbTp == masterTruePeakCeilingDbTp &&
        other.masterGainDb == masterGainDb &&
        listEquals(other.channels, channels);
  }

  @override
  int get hashCode => Object.hash(
    id,
    nameZh,
    nameEn,
    masterTruePeakCeilingDbTp,
    masterGainDb,
    Object.hashAll(channels),
  );
}
