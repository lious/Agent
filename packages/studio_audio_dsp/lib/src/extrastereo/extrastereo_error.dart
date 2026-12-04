/// Structured standalone stereo-widen errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'extrastereo_units.dart';

/// A single planner error attached to an [ExtrastereoPlan]. [code]
/// values are stable identifiers; messages are fixed Chinese /
/// English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class ExtrastereoError {
  ExtrastereoError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const invalidExtrastereoSpecCode = 'invalidExtrastereoSpec';
  static const insufficientExtrastereoSpecCode = 'insufficientExtrastereoSpec';
  static const unsupportedChannelLayoutCode = 'unsupportedChannelLayout';
  static const invalidSampleRateCode = 'invalid_sample_rate';
  static const invalidChannelCountCode = 'invalid_channel_count';
  static const invalidDurationCode = 'invalid_duration';
  static const invalidInputIndexCode = 'invalid_input_index';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static ExtrastereoError invalidExtrastereoSpec({required double? requestedM}) {
    final text = formatDisplayM(requestedM);
    final maxText = formatCanonicalDouble(extrastereoMMax);
    return ExtrastereoError(
      code: invalidExtrastereoSpecCode,
      messageZh:
          '请求的差系数 m=$text 无效。合法施加窗口是 1 < m ≤ $maxText。'
          '负值、0、非有限，以及落在该窗口之外且不是 m=1 的值都不会被夹紧，'
          '也不会回退到裸 extrastereo（本机默认就是 m=2.5:c=1，会改 PCM）。'
          '规划器返回空滤镜图，不发出 extrastereo，PCM 不变。',
      messageEn:
          'Requested difference coefficient m=$text is invalid. The legal '
          'apply window is 1 < m ≤ $maxText. Negative values, 0, '
          'non-finite numbers, and other out-of-window values (other '
          'than m=1) are never clamped and never fall back to a bare '
          'extrastereo (on this 7.1.5 binary the defaults are m=2.5 '
          'and c=1, which change PCM). The planner returns an empty '
          'filter graph, does not emit extrastereo, and does not '
          'change PCM.',
    );
  }

  static ExtrastereoError insufficientExtrastereoSpec({
    required double? requestedM,
  }) {
    final text = formatDisplayM(requestedM);
    return ExtrastereoError(
      code: insufficientExtrastereoSpecCode,
      messageZh:
          '立体声加宽规格不足：差系数 m=$text。缺 m 且未选择预设，或 '
          'm=1（本机上是位级 identity，mid RMS 保持不变），都不得当作'
          '「已加宽」。规划器返回空滤镜图，不发出 extrastereo，也不回退到'
          '裸滤镜（本机裸 extrastereo 默认就是 m=2.5:c=1，会改 PCM）。'
          'PCM 不变。',
      messageEn:
          'Stereo-widen specification is insufficient: difference '
          'coefficient m=$text. A missing m with no preset, or m=1 '
          '(bit-identical identity on this box; mid RMS is unchanged), '
          'is never treated as already widened. The planner returns an '
          'empty filter graph, does not emit extrastereo, and never '
          'falls back to a bare filter (on this 7.1.5 binary a bare '
          'extrastereo equals m=2.5:c=1 and would change PCM). PCM is '
          'unchanged.',
    );
  }

  static ExtrastereoError unsupportedChannelLayout({
    required int channelCount,
  }) {
    return ExtrastereoError(
      code: unsupportedChannelLayoutCode,
      messageZh:
          '会话声道布局 $channelCount ch 不受支持。本阶段只接受立体声 '
          '（2 ch）。单声道、2.1、5.1 或其它布局都会被拒绝。本机把单声道'
          '送进 extrastereo=m=1.5:c=1 会静默变成 2 ch，规划器必须在 '
          'FFmpeg 改布局之前拒绝。规划器返回空滤镜图，不发出 extrastereo，'
          'PCM 与布局不变。',
      messageEn:
          'Session channel layout $channelCount ch is unsupported. This '
          'phase only accepts stereo (2 ch). Mono, 2.1, 5.1, or any '
          'other layout is rejected. On this box, feeding mono into '
          'extrastereo=m=1.5:c=1 silently becomes 2 ch, so the planner '
          'must refuse before FFmpeg would change the layout. The '
          'planner returns an empty filter graph, does not emit '
          'extrastereo, and does not change PCM or layout.',
    );
  }

  static ExtrastereoError invalidSampleRate({required int sampleRateHz}) {
    return ExtrastereoError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须为落在 '
          '$extrastereoSampleRateMin..$extrastereoSampleRateMax Hz '
          '的正整数。非正或非有限会话采样率不会被当作有效会话。'
          '规划器返回空滤镜图，不发出 extrastereo。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be a '
          'positive integer in $extrastereoSampleRateMin..'
          '$extrastereoSampleRateMax Hz. A non-positive sample rate is '
          'not a valid session. The planner returns an empty filter '
          'graph and does not emit extrastereo.',
    );
  }

  static ExtrastereoError invalidChannelCount({required int channelCount}) {
    return ExtrastereoError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$extrastereoChannelCountMin..$extrastereoChannelCountMax。'
          '规划器返回空滤镜图，不发出 extrastereo。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $extrastereoChannelCountMin..$extrastereoChannelCountMax. '
          'The planner returns an empty filter graph and does not emit '
          'extrastereo.',
    );
  }

  static ExtrastereoError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(extrastereoTimeEpsilon);
    final maxText = formatCanonicalDouble(extrastereoTimeMax);
    return ExtrastereoError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图，不发出 extrastereo。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph and does not emit extrastereo.',
    );
  }

  static ExtrastereoError invalidInputIndex({required int inputIndex}) {
    return ExtrastereoError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$extrastereoInputIndexMax。规划器返回空滤镜图，'
          '不发出 extrastereo。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$extrastereoInputIndexMax. The planner returns an empty '
          'filter graph and does not emit extrastereo.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ExtrastereoError fromJson(Map<String, Object?> json) {
    return ExtrastereoError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ExtrastereoError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
