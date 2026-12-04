/// Deterministic loudness-conformity warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'loudness_conform_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class LoudnessConformWarning {
  LoudnessConformWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const alreadyInWindowCode = 'already_in_window';
  static const largeAttenuationCode = 'large_attenuation';
  static const largeBoostCode = 'large_boost';
  static const lraExceedsCapCode = 'lra_exceeds_cap';
  static const truePeakOvershootCode = 'true_peak_overshoot';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static LoudnessConformWarning alreadyInWindow() => LoudnessConformWarning(
    code: alreadyInWindowCode,
    messageZh: '输入综合响度与真峰值已在目标容差窗口内，规划器仍给出对准目标的线性微调。',
    messageEn: 'Input integrated loudness and true peak are already inside the target tolerance window; the planner still emits a linear trim to the exact target.',
  );

  static LoudnessConformWarning largeAttenuation() => LoudnessConformWarning(
    code: largeAttenuationCode,
    messageZh: '所需衰减较大，可能压低节目动态并让轻声段落过小，请预听后再交付。',
    messageEn: 'The required attenuation is large and may crush programme dynamics or make quiet passages too low; preview before delivery.',
  );

  static LoudnessConformWarning largeBoost() => LoudnessConformWarning(
    code: largeBoostCode,
    messageZh: '所需增益较大，将明显抬高底噪，请确认节目不是过安静或测量无效。',
    messageEn: 'The required gain is large and will raise the noise floor substantially; confirm the programme is not simply too quiet or mis-measured.',
  );

  static LoudnessConformWarning lraExceedsCap() => LoudnessConformWarning(
    code: lraExceedsCapCode,
    messageZh: '输入响度范围已超过该交付档位的 LRA 上限，loudnorm 可能无法在保持线性增益的同时把范围压进目标。',
    messageEn: 'Input loudness range already exceeds this delivery target\'s LRA cap; loudnorm may not fully compress the range while remaining a linear gain.',
  );

  static LoudnessConformWarning truePeakOvershoot() => LoudnessConformWarning(
    code: truePeakOvershootCode,
    messageZh: '按综合响度增益后预估真峰值将超过上限，已把限幅器阈值设为真峰值天花板。',
    messageEn: 'After the integrated-loudness gain, the predicted true peak would exceed the ceiling; the limiter threshold is set to the true-peak ceiling.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    alreadyInWindowCode,
    largeAttenuationCode,
    largeBoostCode,
    lraExceedsCapCode,
    truePeakOvershootCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static LoudnessConformWarning fromJson(Map<String, Object?> json) {
    return LoudnessConformWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LoudnessConformWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
