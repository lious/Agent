/// Structured standalone mains-hum notch errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'mains_hum_notch_units.dart';

/// A single planner error attached to a [MainsHumNotchPlan]. [code]
/// values are stable snake_case identifiers; messages are fixed
/// Chinese / English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class MainsHumNotchError {
  MainsHumNotchError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const invalidMainsFrequencyCode = 'invalid_mains_frequency';
  static const invalidSampleRateCode = 'invalid_sample_rate';
  static const invalidChannelCountCode = 'invalid_channel_count';
  static const invalidDurationCode = 'invalid_duration';
  static const invalidInputIndexCode = 'invalid_input_index';
  static const frequencyAboveNyquistCode = 'frequency_above_nyquist';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static MainsHumNotchError invalidMainsFrequency({
    required double? requestedFundamentalHz,
  }) {
    final text = requestedFundamentalHz == null
        ? 'null'
        : formatDisplayNumber(requestedFundamentalHz);
    return MainsHumNotchError(
      code: invalidMainsFrequencyCode,
      messageZh:
          '请求的市电基频 $text Hz 无效。文档化的市电基频只有 50 Hz 与 60 Hz，'
          '闭区间 [${formatCanonicalDouble(mainsHumNotchWindow50MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow50MaxHz)}] 解析为 50.0，'
          '闭区间 [${formatCanonicalDouble(mainsHumNotchWindow60MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow60MaxHz)}] 解析为 60.0。'
          '落在窗口外的有限值（含 0、40、55、80、500、'
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)} '
          '或任何中频陷波）以及非有限值都不会被静默夹进市电范围；'
          '规划器返回空滤镜图，不发出 bandreject=f='
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)}，'
          '也不发出默认裸 bandreject，PCM 不变。',
      messageEn:
          'Requested mains fundamental $text Hz is invalid. Documented '
          'mains fundamentals are only 50 Hz and 60 Hz, with inclusive '
          'windows [${formatCanonicalDouble(mainsHumNotchWindow50MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow50MaxHz)}] resolving '
          'to 50.0 and [${formatCanonicalDouble(mainsHumNotchWindow60MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow60MaxHz)}] resolving '
          'to 60.0. Finite values outside both windows (including 0, 40, '
          '55, 80, 500, '
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)}, '
          'or any mid-frequency notch) and non-finite values are never '
          'silently clamped into the mains range. The planner returns an '
          'empty filter graph, does not emit bandreject=f='
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)}, '
          'does not emit a bare default bandreject, and does not change '
          'PCM.',
    );
  }

  static MainsHumNotchError invalidSampleRate({required int sampleRateHz}) {
    return MainsHumNotchError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须为落在 '
          '$mainsHumNotchSampleRateMin..$mainsHumNotchSampleRateMax Hz '
          '的正整数。非正采样率不会被当作有效会话。规划器返回空滤镜图，'
          '不发出 bandreject。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be a '
          'positive integer in $mainsHumNotchSampleRateMin..'
          '$mainsHumNotchSampleRateMax Hz. A non-positive sample rate is '
          'not a valid session. The planner returns an empty filter '
          'graph and does not emit bandreject.',
    );
  }

  static MainsHumNotchError invalidChannelCount({required int channelCount}) {
    return MainsHumNotchError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$mainsHumNotchChannelCountMin..$mainsHumNotchChannelCountMax。'
          '规划器返回空滤镜图，不发出 bandreject。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $mainsHumNotchChannelCountMin..$mainsHumNotchChannelCountMax. '
          'The planner returns an empty filter graph and does not emit '
          'bandreject.',
    );
  }

  static MainsHumNotchError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(mainsHumNotchTimeEpsilon);
    final maxText = formatCanonicalDouble(mainsHumNotchTimeMax);
    return MainsHumNotchError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图，不发出 bandreject。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph and does not emit bandreject.',
    );
  }

  static MainsHumNotchError invalidInputIndex({required int inputIndex}) {
    return MainsHumNotchError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$mainsHumNotchInputIndexMax。规划器返回空滤镜图，'
          '不发出 bandreject。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$mainsHumNotchInputIndexMax. The planner returns an empty '
          'filter graph and does not emit bandreject.',
    );
  }

  static MainsHumNotchError frequencyAboveNyquist({
    required double fundamentalHz,
    required int sampleRateHz,
  }) {
    final freqText = formatCanonicalDouble(fundamentalHz);
    final nyquistText = formatCanonicalDouble(nyquistHz(sampleRateHz));
    return MainsHumNotchError(
      code: frequencyAboveNyquistCode,
      messageZh:
          '解析后的市电基频 $freqText Hz 不低于会话采样率 $sampleRateHz Hz '
          '的奈奎斯特频率 sr/2=$nyquistText Hz。规划器返回空滤镜图，'
          '不发出 bandreject，也不会回退到中频陷波或 FFmpeg bandreject '
          '默认的 '
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)} Hz。',
      messageEn:
          'Resolved mains fundamental $freqText Hz is not strictly below '
          'Nyquist (sr/2=$nyquistText Hz) for session sample rate '
          '$sampleRateHz Hz. The planner returns an empty filter graph '
          'and does not emit bandreject; it will not fall back to a '
          'mid-frequency notch or the FFmpeg bandreject default of '
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)} '
          'Hz.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static MainsHumNotchError fromJson(Map<String, Object?> json) {
    return MainsHumNotchError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MainsHumNotchError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
