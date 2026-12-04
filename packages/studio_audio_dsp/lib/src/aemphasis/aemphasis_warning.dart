/// Structured standalone de-emphasis warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'aemphasis_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class AemphasisWarning {
  AemphasisWarning({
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

  static AemphasisWarning reportOnlyNoFilter({
    required String echoedType,
    required String echoedMode,
  }) {
    final typeText = formatDisplayToken(echoedType);
    final modeText = formatDisplayToken(echoedMode);
    return AemphasisWarning(
      code: reportOnlyNoFilterCode,
      messageZh:
          '仅报告预设不施加 aemphasis 去加重，也不改变 PCM。回显的曲线为 '
          'type=$typeText、mode=$modeText。文档化缺省是 type='
          '$aemphasisDefaultType、mode=$aemphasisDefaultMode。'
          '裸 aemphasis 不是空操作（本机默认就是 CD reproduction，'
          '会改 PCM），本路径绝不会发出 aemphasis。',
      messageEn:
          'The report-only preset does not emit an aemphasis '
          'de-emphasis filter and does not change PCM. Echoed curve: '
          'type=$typeText, mode=$modeText. Documented defaults are '
          'type=$aemphasisDefaultType and mode=$aemphasisDefaultMode. '
          'A bare aemphasis is not a no-op (on this 7.1.5 binary the '
          'defaults are CD reproduction and would change PCM); this '
          'path never emits aemphasis of any form.',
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

  static AemphasisWarning fromJson(Map<String, Object?> json) {
    return AemphasisWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AemphasisWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
