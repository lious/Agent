/// Structured standalone dynaudnorm warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'dynaudnorm_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class DynaudnormWarning {
  DynaudnormWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const reportOnlyNoFilterCode = 'report_only_no_filter';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static DynaudnormWarning reportOnlyNoFilter({
    required int echoedFramelen,
    required int echoedGausssize,
    required double echoedPeak,
    required double echoedMaxgain,
    required int channelCount,
  }) {
    final peakText = formatDisplayNumber(echoedPeak);
    final maxgainText = formatDisplayNumber(echoedMaxgain);
    return DynaudnormWarning(
      code: reportOnlyNoFilterCode,
      messageZh:
          '仅报告预设不施加 dynaudnorm 动态响度归一，也不改变 PCM。回显的规格为 '
          'framelen=$echoedFramelen、gausssize=$echoedGausssize、'
          'peak=$peakText、maxgain=$maxgainText、布局 $channelCount ch。'
          '裸 dynaudnorm 或默认 framelen=500:gausssize=31 不是空操作的合法写法'
          '（本机在官方 3 s 板上是位级 identity，因为默认高斯窗约 15.5 s），'
          '本路径绝不会发出 dynaudnorm。',
      messageEn:
          'The report-only preset does not emit a dynaudnorm '
          'dynamic-loudness-normalization filter and does not change '
          'PCM. Echoed spec: framelen=$echoedFramelen, '
          'gausssize=$echoedGausssize, peak=$peakText, '
          'maxgain=$maxgainText, layout $channelCount ch. A bare '
          'dynaudnorm or the default framelen=500:gausssize=31 is not a '
          'valid no-op spelling (on this 7.1.5 binary that window is '
          'bit-identical identity on the official 3 s board because the '
          'default Gaussian window is about 15.5 s); this path never '
          'emits dynaudnorm of any form.',
    );
  }

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    reportOnlyNoFilterCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DynaudnormWarning fromJson(Map<String, Object?> json) {
    return DynaudnormWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DynaudnormWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
