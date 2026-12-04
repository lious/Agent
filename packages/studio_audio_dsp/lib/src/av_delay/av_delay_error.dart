/// Structured generic A/V delay errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'av_delay_units.dart';

/// A single planner error attached to an [AvDelayPlan]. [code]
/// values are stable snake_case identifiers; messages are fixed
/// Chinese / English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class AvDelayError {
  AvDelayError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const negativeDelayUnsupportedCode = 'negative_delay_unsupported';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static AvDelayError negativeDelayUnsupported({
    required List<double> requestedDelaysMs,
  }) {
    final text = requestedDelaysMs
        .map(formatCanonicalDouble)
        .join('|');
    return AvDelayError(
      code: negativeDelayUnsupportedCode,
      messageZh:
          '请求的通道延迟 ${text}ms 含负值；本机 FFmpeg 7.1.5 adelay 拒绝负延迟'
          '（Delay must be non negative number）。Phase 28 不编造 atrim+pad '
          '或其他替代滤镜图，规划器返回空图，PCM 不变。负延迟（音频超前于画面）'
          '不在本阶段范围。',
      messageEn:
          'Requested channel delays ${text}ms include a negative value; '
          'this machine\'s FFmpeg 7.1.5 adelay rejects negative delays '
          '("Delay must be non negative number"). Phase 28 does not invent '
          'an atrim+pad or other substitute graph; the planner returns an '
          'empty filter graph and does not change PCM. Negative delay '
          '(audio ahead of picture) is out of scope for this phase.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AvDelayError fromJson(Map<String, Object?> json) {
    return AvDelayError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AvDelayError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
