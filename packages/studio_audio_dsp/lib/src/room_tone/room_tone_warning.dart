/// Deterministic room-tone planner warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'room_tone_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class RoomToneWarning {
  RoomToneWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const noSuitableWindowCode = 'no_suitable_window';
  static const sampleTooShortCode = 'sample_too_short';
  static const windLikeEnergyRejectedCode = 'wind_like_energy_rejected';
  static const gapExceedsCapCode = 'gap_exceeds_cap';
  static const crossfadeClampedCode = 'crossfade_clamped';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static RoomToneWarning noSuitableWindow() => RoomToneWarning(
    code: noSuitableWindowCode,
    messageZh: '没有可用的低能量、非对白、非音乐床取样窗，缺口将保持原样。',
    messageEn: 'No usable low-energy, non-dialogue, non-music-bed sample window is available; the gap will be left as-is.',
  );

  static RoomToneWarning sampleTooShort() => RoomToneWarning(
    code: sampleTooShortCode,
    messageZh: '至少一个候选取样窗短于该预设的最短取样长度，已从选择中排除。',
    messageEn: 'At least one candidate sample window is shorter than this preset\'s minimum sample length and was excluded from selection.',
  );

  static RoomToneWarning windLikeEnergyRejected() => RoomToneWarning(
    code: windLikeEnergyRejectedCode,
    messageZh: '户外环境声预设拒绝了低频风噪/隆隆声占主导的取样窗，不会把风噪当房间声。',
    messageEn: 'The outdoor ambience preset rejected one or more windows whose energy looks like wind rumble, and will not treat wind noise as room tone.',
  );

  static RoomToneWarning gapExceedsCap() => RoomToneWarning(
    code: gapExceedsCapCode,
    messageZh: '缺口长于该预设的最大填补时长，规划器拒绝填补以免循环痕迹过于明显。',
    messageEn: 'The gap is longer than this preset\'s maximum fill duration; the planner refuses the fill so loop artifacts do not become obvious.',
  );

  static RoomToneWarning crossfadeClamped() => RoomToneWarning(
    code: crossfadeClampedCode,
    messageZh: '交叉淡化时长已被钳制到预设范围，或缩短以免超过取样/缺口可用长度的一半。',
    messageEn: 'The crossfade duration was clamped to the preset range, or shortened so it does not exceed half of the usable sample or gap length.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    noSuitableWindowCode,
    sampleTooShortCode,
    windLikeEnergyRejectedCode,
    gapExceedsCapCode,
    crossfadeClampedCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomToneWarning fromJson(Map<String, Object?> json) {
    return RoomToneWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RoomToneWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
