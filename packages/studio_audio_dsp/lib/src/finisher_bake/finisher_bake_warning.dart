/// Structured audio finisher-bake warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'finisher_bake_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class AudioFinisherBakeWarning {
  AudioFinisherBakeWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const reportOnlyNoFilterCode = 'report_only_no_filter';
  static const segmentSkippedCode = 'segment_skipped';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static AudioFinisherBakeWarning reportOnlyNoFilter({
    required double sourceDurationSec,
    required int channelCount,
  }) {
    final sourceText = formatDisplayNumber(sourceDurationSec);
    return AudioFinisherBakeWarning(
      code: reportOnlyNoFilterCode,
      messageZh:
          '仅报告烘焙预设不输出滤镜，也不改变 PCM。源时长=${sourceText}s、'
          '布局 $channelCount ch。未伪造 ASR/检测时间戳，也未拉起 FFmpeg。',
      messageEn:
          'The report-only bake preset emits no filter and leaves PCM '
          'unchanged; source duration=${sourceText}s, layout '
          '$channelCount ch. No ASR / detection timestamps are forged '
          'and FFmpeg is not launched.',
    );
  }

  static AudioFinisherBakeWarning segmentSkipped({
    required String segmentId,
    required String reasonZh,
    required String reasonEn,
  }) {
    return AudioFinisherBakeWarning(
      code: segmentSkippedCode,
      messageZh: '已跳过混音烘焙段 “$segmentId”（$reasonZh）。',
      messageEn: 'Skipped audio bake segment "$segmentId" ($reasonEn).',
    );
  }

  static const List<String> canonicalCodeOrder = <String>[
    reportOnlyNoFilterCode,
    segmentSkippedCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFinisherBakeWarning fromJson(Map<String, Object?> json) {
    return AudioFinisherBakeWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AudioFinisherBakeWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
