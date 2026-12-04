/// Structured standalone rumble highpass warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'rumble_highpass_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class RumbleHighpassWarning {
  RumbleHighpassWarning({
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

  static RumbleHighpassWarning reportOnlyNoFilter() => RumbleHighpassWarning(
    code: reportOnlyNoFilterCode,
    messageZh: '仅报告预设不施加 highpass 隆隆高通滤镜，也不改变 PCM。',
    messageEn:
        'The report-only preset does not emit a highpass rumble '
        'filter and does not change PCM.',
  );

  static RumbleHighpassWarning cutoffClamped({
    required double requestedCutoffHz,
    required double appliedCutoffHz,
  }) {
    final requested = formatCanonicalDouble(requestedCutoffHz);
    final applied = formatCanonicalDouble(appliedCutoffHz);
    final minText = formatCanonicalDouble(rumbleHighpassCutoffHzMin);
    final maxText = formatCanonicalDouble(rumbleHighpassCutoffHzMax);
    return RumbleHighpassWarning(
      code: cutoffClampedCode,
      messageZh:
          '请求的截止频率 $requested Hz 超出隆隆施加范围 $minText..$maxText Hz，'
          '已夹紧为 $applied Hz。夹紧策略：有限且大于 0 但不在该闭区间内的截止'
          '夹到 $minText..$maxText Hz（含）并仍发出 highpass；0 或非有限截止'
          '不夹紧，改走 structured error。本规划器不是通用 EQ，不会把 '
          '${formatCanonicalDouble(rumbleHighpassFfmpegDefaultCutoffHz)} Hz '
          '当作隆隆预设。',
      messageEn:
          'Requested cutoff $requested Hz is outside the rumble apply '
          'range of $minText..$maxText Hz and was clamped to $applied Hz. '
          'Clamp policy: a finite cutoff greater than 0 that sits outside '
          'that closed interval is clamped into $minText..$maxText Hz '
          'inclusive and still emits highpass; a zero or non-finite '
          'cutoff is not clamped and takes the structured-error path '
          'instead. This planner is not a general EQ and will not treat '
          '${formatCanonicalDouble(rumbleHighpassFfmpegDefaultCutoffHz)} Hz '
          'as a rumble preset.',
    );
  }

  static RumbleHighpassWarning mixClamped({
    required double requestedMix,
    required double appliedMix,
  }) {
    final requested = formatCanonicalDouble(requestedMix);
    final applied = formatCanonicalDouble(appliedMix);
    return RumbleHighpassWarning(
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

  static RumbleHighpassWarning fromJson(Map<String, Object?> json) {
    return RumbleHighpassWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RumbleHighpassWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
