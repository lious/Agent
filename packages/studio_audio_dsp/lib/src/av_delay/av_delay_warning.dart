/// Structured generic A/V delay warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'av_delay_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class AvDelayWarning {
  AvDelayWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const reportOnlyNoDelayCode = 'report_only_no_delay';
  static const allZeroNoDelayCode = 'all_zero_no_delay';
  static const delayClampedCode = 'delay_clamped';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static AvDelayWarning reportOnlyNoDelay() => AvDelayWarning(
    code: reportOnlyNoDelayCode,
    messageZh: '仅报告预设不施加 adelay 音画延迟滤镜，也不改变 PCM。',
    messageEn:
        'The report-only preset does not emit an adelay A/V delay '
        'filter and does not change PCM.',
  );

  static AvDelayWarning allZeroNoDelay() => AvDelayWarning(
    code: allZeroNoDelayCode,
    messageZh:
        '请求的通道延迟全为零；规划器走显式空滤镜图，不会静默发出无操作的 '
        'adelay=0 冒充已对齐成功路径。',
    messageEn:
        'All requested channel delays are zero; the planner takes the '
        'explicit empty-graph path and will not silently emit a no-op '
        'adelay=0 that pretends to be a successful already-aligned apply '
        'path.',
  );

  static AvDelayWarning delayClamped({
    required List<double> requestedDelaysMs,
    required List<double> appliedDelaysMs,
  }) {
    final requested = requestedDelaysMs.map(formatCanonicalDouble).join('|');
    final applied = appliedDelaysMs.map(formatCanonicalDouble).join('|');
    final maxText = formatCanonicalDouble(avDelayMsMax);
    return AvDelayWarning(
      code: delayClampedCode,
      messageZh:
          '请求的通道延迟 ${requested}ms 超出施加上限 ${maxText}ms，'
          '已夹紧为 ${applied}ms。夹紧策略：有限正延迟按通道夹到 '
          '0..$maxText ms（含）；负延迟不夹紧，改走 structured error。',
      messageEn:
          'Requested channel delays ${requested}ms exceed the applied '
          'ceiling of ${maxText}ms and were clamped to ${applied}ms. '
          'Clamp policy: finite positive delays are clamped per channel '
          'into 0..$maxText ms inclusive; negative delays are not '
          'clamped and take the structured-error path instead.',
    );
  }

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    reportOnlyNoDelayCode,
    allZeroNoDelayCode,
    delayClampedCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AvDelayWarning fromJson(Map<String, Object?> json) {
    return AvDelayWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AvDelayWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
