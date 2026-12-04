/// Structured standalone dynaudnorm errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'dynaudnorm_units.dart';

/// A single planner error attached to a [DynaudnormPlan]. [code]
/// values are stable identifiers; messages are fixed Chinese /
/// English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class DynaudnormError {
  DynaudnormError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const invalidDynaudnormSpecCode = 'invalidDynaudnormSpec';
  static const insufficientDynaudnormSpecCode = 'insufficientDynaudnormSpec';
  static const unsupportedChannelLayoutCode = 'unsupportedChannelLayout';
  static const invalidSampleRateCode = 'invalid_sample_rate';
  static const invalidChannelCountCode = 'invalid_channel_count';
  static const invalidDurationCode = 'invalid_duration';
  static const invalidInputIndexCode = 'invalid_input_index';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static DynaudnormError invalidDynaudnormSpec({
    required int? requestedFramelen,
    required int? requestedGausssize,
    required double? requestedPeak,
    required double? requestedMaxgain,
    double? requestedTargetrms,
    double? requestedCompress,
    double? requestedThreshold,
  }) {
    final framelenText = formatDisplayOptionalInt(requestedFramelen);
    final gausssizeText = formatDisplayOptionalInt(requestedGausssize);
    final peakText = formatDisplayOptionalNumber(requestedPeak);
    final maxgainText = formatDisplayOptionalNumber(requestedMaxgain);
    return DynaudnormError(
      code: invalidDynaudnormSpecCode,
      messageZh:
          '请求的动态响度规格无效：framelen=$framelenText、'
          'gausssize=$gausssizeText、peak=$peakText、maxgain=$maxgainText。'
          'framelen 必须落在 $dynaudnormFramelenMin..$dynaudnormFramelenMax ms，'
          'gausssize 必须是 $dynaudnormGausssizeMin..$dynaudnormGausssizeMax '
          '的奇数，peak 必须落在 0..1，maxgain 必须落在 1..100；越界、偶数窗或'
          '非有限值都不会被夹紧，也不会回退到裸 dynaudnorm（本机默认就是 '
          'framelen=500:gausssize=31，在官方 3 s 板上是位级 identity）。'
          '规划器返回空滤镜图，不发出 dynaudnorm，PCM 不变。',
      messageEn:
          'Requested dynaudnorm specification is invalid: '
          'framelen=$framelenText, gausssize=$gausssizeText, '
          'peak=$peakText, maxgain=$maxgainText. framelen must be in '
          '$dynaudnormFramelenMin..$dynaudnormFramelenMax ms, gausssize '
          'must be an odd integer in $dynaudnormGausssizeMin..'
          '$dynaudnormGausssizeMax, peak must be in 0..1, and maxgain '
          'must be in 1..100. Out-of-range values, an even window, or '
          'non-finite numbers are never clamped and never fall back to '
          'a bare dynaudnorm (on this 7.1.5 binary the defaults are '
          'framelen=500 and gausssize=31, which are bit-identical '
          'identity on the official 3 s board). The planner returns an '
          'empty filter graph, does not emit dynaudnorm, and does not '
          'change PCM.',
    );
  }

  static DynaudnormError insufficientDynaudnormSpec({
    required int? requestedFramelen,
    required int? requestedGausssize,
    required double? requestedPeak,
    required double? requestedMaxgain,
  }) {
    final framelenText = formatDisplayOptionalInt(requestedFramelen);
    final gausssizeText = formatDisplayOptionalInt(requestedGausssize);
    final peakText = formatDisplayOptionalNumber(requestedPeak);
    final maxgainText = formatDisplayOptionalNumber(requestedMaxgain);
    return DynaudnormError(
      code: insufficientDynaudnormSpecCode,
      messageZh:
          '动态响度规格不足：framelen=$framelenText、'
          'gausssize=$gausssizeText、peak=$peakText、maxgain=$maxgainText。'
          '缺少窗口（framelen / gausssize）或峰值规格且未选择预设，都不得当作'
          '「已归一」。规划器返回空滤镜图，不发出 dynaudnorm，也不回退到裸滤镜'
          '或默认 framelen=500:gausssize=31（本机在官方 3 s 板上是位级 '
          'identity）。PCM 不变。',
      messageEn:
          'Dynaudnorm specification is insufficient: '
          'framelen=$framelenText, gausssize=$gausssizeText, '
          'peak=$peakText, maxgain=$maxgainText. A missing window '
          '(framelen / gausssize) or peak specification with no preset '
          'is never treated as already normalized. The planner returns '
          'an empty filter graph, does not emit dynaudnorm, and never '
          'falls back to a bare filter or the default '
          'framelen=500:gausssize=31 (bit-identical identity on this '
          '7.1.5 binary on the official 3 s board). PCM is unchanged.',
    );
  }

  static DynaudnormError unsupportedChannelLayout({
    required int channelCount,
  }) {
    return DynaudnormError(
      code: unsupportedChannelLayoutCode,
      messageZh:
          '会话声道布局 $channelCount ch 不受支持。本规划器接受单声道与立体声 '
          '（1 ch 或 2 ch），不得改变采样率或声道数。5.1 或其它布局都会被拒绝。'
          '规划器返回空滤镜图，不发出 dynaudnorm，PCM 与布局不变。',
      messageEn:
          'Session channel layout $channelCount ch is unsupported. This '
          'planner accepts mono and stereo (1 ch or 2 ch) and does not '
          'change sample rate or channel count. 5.1 or any other layout '
          'is rejected. The planner returns an empty filter graph, does '
          'not emit dynaudnorm, and does not change PCM or layout.',
    );
  }

  static DynaudnormError invalidSampleRate({required int sampleRateHz}) {
    return DynaudnormError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须为落在 '
          '$dynaudnormSampleRateMin..$dynaudnormSampleRateMax Hz '
          '的正整数。非正或非有限会话采样率不会被当作有效会话。'
          '规划器返回空滤镜图，不发出 dynaudnorm。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be a '
          'positive integer in $dynaudnormSampleRateMin..'
          '$dynaudnormSampleRateMax Hz. A non-positive sample rate is '
          'not a valid session. The planner returns an empty filter '
          'graph and does not emit dynaudnorm.',
    );
  }

  static DynaudnormError invalidChannelCount({required int channelCount}) {
    return DynaudnormError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$dynaudnormChannelCountMin..$dynaudnormChannelCountMax。'
          '规划器返回空滤镜图，不发出 dynaudnorm。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $dynaudnormChannelCountMin..$dynaudnormChannelCountMax. '
          'The planner returns an empty filter graph and does not emit '
          'dynaudnorm.',
    );
  }

  static DynaudnormError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(dynaudnormTimeEpsilon);
    final maxText = formatCanonicalDouble(dynaudnormTimeMax);
    return DynaudnormError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图，不发出 dynaudnorm。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph and does not emit dynaudnorm.',
    );
  }

  static DynaudnormError invalidInputIndex({required int inputIndex}) {
    return DynaudnormError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$dynaudnormInputIndexMax。规划器返回空滤镜图，'
          '不发出 dynaudnorm。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$dynaudnormInputIndexMax. The planner returns an empty '
          'filter graph and does not emit dynaudnorm.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DynaudnormError fromJson(Map<String, Object?> json) {
    return DynaudnormError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DynaudnormError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
