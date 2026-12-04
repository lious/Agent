/// Structured program bookend afade errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'bookend_afade_units.dart';

/// A single planner error attached to a [BookendAfadePlan]. [code]
/// values are stable snake_case identifiers; messages are fixed
/// Chinese / English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class BookendAfadeError {
  BookendAfadeError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const fadeExceedsProgramDurationCode =
      'fade_exceeds_program_duration';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static BookendAfadeError fadeExceedsProgramDuration({
    required double fadeInSec,
    required double fadeOutSec,
    required double programDurationSec,
  }) {
    final inText = formatCanonicalDouble(fadeInSec);
    final outText = formatCanonicalDouble(fadeOutSec);
    final programText = formatCanonicalDouble(programDurationSec);
    return BookendAfadeError(
      code: fadeExceedsProgramDurationCode,
      messageZh:
          '片首淡入 ${inText}s 加片尾淡出 ${outText}s 超过节目时长 '
          '${programText}s；规划器返回空滤镜图，不会静默截断、缩短或重叠两端。',
      messageEn:
          'Fade-in ${inText}s plus fade-out ${outText}s exceeds program '
          'duration ${programText}s; the planner returns an empty '
          'filter graph and will not silently clamp, shorten, or '
          'overlap the bookends.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static BookendAfadeError fromJson(Map<String, Object?> json) {
    return BookendAfadeError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BookendAfadeError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
