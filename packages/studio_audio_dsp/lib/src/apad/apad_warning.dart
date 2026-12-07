/// Structured standalone apad warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'apad_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class ApadWarning {
  ApadWarning({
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

  static ApadWarning reportOnlyNoFilter({
    required double? echoedPadDur,
    required double? echoedWholeDur,
    required double sourceDurationSec,
    required int channelCount,
  }) {
    final padText = formatDisplayOptionalNumber(echoedPadDur);
    final wholeText = formatDisplayOptionalNumber(echoedWholeDur);
    final sourceText = formatDisplayNumber(sourceDurationSec);
    return ApadWarning(
      code: reportOnlyNoFilterCode,
      messageZh:
          '仅报告预设不施加 apad 节目静音垫长，也不改变 PCM。回显的规格为 '
          'pad_dur=$padText、whole_dur=$wholeText、源时长=${sourceText}s、'
          '布局 $channelCount ch。裸 apad 不是空操作（本机会一直垫，直到外层 '
          '-t），本路径绝不会发出 apad。',
      messageEn:
          'The report-only preset does not emit an apad '
          'program-silence-pad filter and does not change PCM. Echoed '
          'spec: pad_dur=$padText, whole_dur=$wholeText, source '
          'duration=${sourceText}s, layout $channelCount ch. A bare '
          'apad is not a no-op (on this 7.1.5 binary it pads forever '
          'until an outer -t); this path never emits apad of any form.',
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

  static ApadWarning fromJson(Map<String, Object?> json) {
    return ApadWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ApadWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
