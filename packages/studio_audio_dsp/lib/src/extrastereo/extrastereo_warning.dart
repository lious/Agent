/// Structured standalone stereo-widen warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'extrastereo_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class ExtrastereoWarning {
  ExtrastereoWarning({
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

  static ExtrastereoWarning reportOnlyNoFilter({
    required double echoedM,
    required int echoedC,
    required int channelCount,
  }) {
    final mText = formatDisplayNumber(echoedM);
    return ExtrastereoWarning(
      code: reportOnlyNoFilterCode,
      messageZh:
          '仅报告预设不施加 extrastereo 立体声加宽，也不改变 PCM。回显的规格为 '
          'm=$mText、c=$echoedC、布局 $channelCount ch。文档化缺省是 '
          'm=${formatCanonicalDouble(extrastereoDefaultM)}、'
          'c=$extrastereoDefaultC。裸 extrastereo 不是空操作'
          '（本机默认就是 m=2.5:c=1，会改 PCM），本路径绝不会发出 '
          'extrastereo。',
      messageEn:
          'The report-only preset does not emit an extrastereo '
          'stereo-widen filter and does not change PCM. Echoed spec: '
          'm=$mText, c=$echoedC, layout $channelCount ch. Documented '
          'defaults are m=${formatCanonicalDouble(extrastereoDefaultM)} '
          'and c=$extrastereoDefaultC. A bare extrastereo is not a '
          'no-op (on this 7.1.5 binary the defaults are m=2.5 and c=1 '
          'and would change PCM); this path never emits extrastereo of '
          'any form.',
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

  static ExtrastereoWarning fromJson(Map<String, Object?> json) {
    return ExtrastereoWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ExtrastereoWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
