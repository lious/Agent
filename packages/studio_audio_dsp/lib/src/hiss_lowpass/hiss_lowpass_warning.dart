/// Structured standalone hiss lowpass warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'hiss_lowpass_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class HissLowpassWarning {
  HissLowpassWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const reportOnlyNoFilterCode = 'report_only_no_filter';
  static const cutoffClampedCode = 'cutoff_clamped';
  static const mixClampedCode = 'mix_clamped';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static HissLowpassWarning reportOnlyNoFilter() => HissLowpassWarning(
    code: reportOnlyNoFilterCode,
    messageZh: '仅报告预设不施加 lowpass 嘶声低通滤镜，也不改变 PCM。',
    messageEn:
        'The report-only preset does not emit a lowpass hiss '
        'filter and does not change PCM.',
  );

  static HissLowpassWarning cutoffClamped({
    required double requestedCutoffHz,
    required double appliedCutoffHz,
    required int sampleRateHz,
  }) {
    final requested = formatCanonicalDouble(requestedCutoffHz);
    final applied = formatCanonicalDouble(appliedCutoffHz);
    final minText = formatCanonicalDouble(appliedCutoffMinHz(sampleRateHz));
    final maxText = formatCanonicalDouble(appliedCutoffMaxHz(sampleRateHz));
    final catalogMin = formatCanonicalDouble(hissLowpassCutoffHzMin);
    final catalogMax = formatCanonicalDouble(hissLowpassCutoffHzMax);
    final capText = formatCanonicalDouble(nyquistSafeCapHz(sampleRateHz));
    return HissLowpassWarning(
      code: cutoffClampedCode,
      messageZh:
          '请求的截止频率 $requested Hz 超出本会话嘶声施加范围 '
          '$minText..$maxText Hz（目录范围 $catalogMin..$catalogMax Hz，'
          '再与 Nyquist 安全上限 0.9*(sr/2)=$capText Hz 取较小值），'
          '已夹紧为 $applied Hz。夹紧策略：有限且大于 0 但不在该闭区间内的截止'
          '夹到 $minText..$maxText Hz（含）并仍发出 lowpass；0 或非有限截止'
          '不夹紧，改走 structured error。本规划器不是通用 EQ，不会把 '
          '${formatCanonicalDouble(hissLowpassFfmpegDefaultCutoffHz)} Hz '
          '当作嘶声预设或成功图。',
      messageEn:
          'Requested cutoff $requested Hz is outside this session\'s '
          'hiss apply range of $minText..$maxText Hz (catalog range '
          '$catalogMin..$catalogMax Hz, further capped at the '
          'Nyquist-safe ceiling 0.9*(sr/2)=$capText Hz) and was '
          'clamped to $applied Hz. Clamp policy: a finite cutoff '
          'greater than 0 that sits outside that closed interval is '
          'clamped into $minText..$maxText Hz inclusive and still '
          'emits lowpass; a zero or non-finite cutoff is not clamped '
          'and takes the structured-error path instead. This planner '
          'is not a general EQ and will not treat '
          '${formatCanonicalDouble(hissLowpassFfmpegDefaultCutoffHz)} Hz '
          'as a hiss preset or a success graph.',
    );
  }

  static HissLowpassWarning mixClamped({
    required double requestedMix,
    required double appliedMix,
  }) {
    final requested = formatCanonicalDouble(requestedMix);
    final applied = formatCanonicalDouble(appliedMix);
    return HissLowpassWarning(
      code: mixClampedCode,
      messageZh:
          '请求的 mix=$requested 超出 0..1，已夹紧为 $applied。'
          '夹紧策略：有限 mix 夹到 0..1（含）；非有限 mix 不夹紧，'
          '改走 structured error。',
      messageEn:
          'Requested mix=$requested is outside 0..1 and was clamped to '
          '$applied. Clamp policy: a finite mix is clamped into 0..1 '
          'inclusive; a non-finite mix is not clamped and takes the '
          'structured-error path instead.',
    );
  }

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    reportOnlyNoFilterCode,
    cutoffClampedCode,
    mixClampedCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static HissLowpassWarning fromJson(Map<String, Object?> json) {
    return HissLowpassWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HissLowpassWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
