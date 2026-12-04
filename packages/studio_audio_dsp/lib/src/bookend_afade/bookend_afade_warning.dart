/// Deterministic program bookend afade warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'bookend_afade_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class BookendAfadeWarning {
  BookendAfadeWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const reportOnlyNoFadeCode = 'report_only_no_fade';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static BookendAfadeWarning reportOnlyNoFade() => BookendAfadeWarning(
    code: reportOnlyNoFadeCode,
    messageZh: '仅报告预设不施加节目级 afade 书签淡化滤镜，也不改变 PCM。',
    messageEn:
        'The report-only preset does not emit a program-level afade '
        'bookend filter and does not change PCM.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    reportOnlyNoFadeCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static BookendAfadeWarning fromJson(Map<String, Object?> json) {
    return BookendAfadeWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BookendAfadeWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
