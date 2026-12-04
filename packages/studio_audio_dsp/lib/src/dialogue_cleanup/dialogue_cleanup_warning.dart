/// Deterministic dialogue-cleanup warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'dialogue_cleanup_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class DialogueCleanupWarning {
  DialogueCleanupWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const severeClippingCode = 'severe_clipping';
  static const veryLowSnrCode = 'very_low_snr';
  static const strongRoomReverbCode = 'strong_room_reverb';
  static const strongPlosivesCode = 'strong_plosives';
  static const strongSibilanceCode = 'strong_sibilance';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static DialogueCleanupWarning severeClipping() => DialogueCleanupWarning(
    code: severeClippingCode,
    messageZh: '输入真峰值已接近或超过 0 dBTP，存在严重削波风险，建议先降低增益再进入修复链。',
    messageEn: 'Input true peak is at or above 0 dBTP (severe clipping risk). Reduce gain before the cleanup chain.',
  );

  static DialogueCleanupWarning veryLowSnr() => DialogueCleanupWarning(
    code: veryLowSnrCode,
    messageZh: '信噪比过低，门限无法在保护人声的同时彻底切除底噪，建议先做降噪或更换录音环境。',
    messageEn: 'Signal-to-noise ratio is very low. The gate cannot fully remove the noise floor without eating dialogue; denoise or re-record if possible.',
  );

  static DialogueCleanupWarning strongRoomReverb() => DialogueCleanupWarning(
    code: strongRoomReverbCode,
    messageZh: '室内混响较长，门限与轻度降噪只能抑制尾音，无法恢复成干声，建议结合空间处理。',
    messageEn: 'Estimated room reverb is long. The gate and light denoise can only tame the tail; a dedicated dereverb stage may still be needed.',
  );

  static DialogueCleanupWarning strongPlosives() => DialogueCleanupWarning(
    code: strongPlosivesCode,
    messageZh: '低频喷麦或隆隆声很强，已自动上调高通截止并串联二阶高通，请确认近讲距离与防喷罩。',
    messageEn: 'Low-frequency rumble or plosives are strong. The planner raised the high-pass cutoff and cascaded a second-order high-pass; check mic distance and the pop filter.',
  );

  static DialogueCleanupWarning strongSibilance() => DialogueCleanupWarning(
    code: strongSibilanceCode,
    messageZh: '齿音频段能量明显高于人声核心，已增强齿音衰减，请复核齿音是否被过度压制。',
    messageEn: 'Sibilance is well above the voice core. The planner increased de-ess reduction; preview that consonants are not over-suppressed.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    severeClippingCode,
    veryLowSnrCode,
    strongRoomReverbCode,
    strongPlosivesCode,
    strongSibilanceCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueCleanupWarning fromJson(Map<String, Object?> json) {
    return DialogueCleanupWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueCleanupWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
