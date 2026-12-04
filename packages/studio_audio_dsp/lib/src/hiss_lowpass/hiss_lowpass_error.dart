/// Structured standalone hiss lowpass errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'hiss_lowpass_units.dart';

/// A single planner error attached to a [HissLowpassPlan]. [code]
/// values are stable snake_case identifiers; messages are fixed
/// Chinese / English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class HissLowpassError {
  HissLowpassError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const invalidCutoffCode = 'invalid_cutoff';
  static const invalidPolesCode = 'invalid_poles';
  static const invalidMixCode = 'invalid_mix';
  static const invalidSampleRateCode = 'invalid_sample_rate';
  static const invalidChannelCountCode = 'invalid_channel_count';
  static const invalidDurationCode = 'invalid_duration';
  static const invalidInputIndexCode = 'invalid_input_index';
  static const nyquistBelowHissRangeCode = 'nyquist_below_hiss_range';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static HissLowpassError invalidCutoff({
    required double? requestedCutoffHz,
  }) {
    final text = requestedCutoffHz == null
        ? 'null'
        : formatDisplayNumber(requestedCutoffHz);
    return HissLowpassError(
      code: invalidCutoffCode,
      messageZh:
          '请求的截止频率 $text Hz 无效（必须为有限且大于 0 的赫兹值）。'
          '规划器不会把 0 或非有限值静默夹紧到 '
          '${formatCanonicalDouble(hissLowpassCutoffHzMin)} Hz，'
          '也不会发出 lowpass=f=0 作为成功路径；返回空滤镜图，PCM 不变。'
          '本规划器不是通用 EQ，也不会回退到 FFmpeg lowpass 默认的 '
          '${formatCanonicalDouble(hissLowpassFfmpegDefaultCutoffHz)} Hz，'
          '或电话带宽低通。',
      messageEn:
          'Requested cutoff $text Hz is invalid (must be a finite Hertz '
          'value greater than 0). The planner will not silently clamp 0 '
          'or a non-finite value up to '
          '${formatCanonicalDouble(hissLowpassCutoffHzMin)} Hz, and '
          'will not emit lowpass=f=0 as a success path; it returns an '
          'empty filter graph and does not change PCM. This planner is '
          'not a general EQ and will not fall back to the FFmpeg '
          'lowpass default of '
          '${formatCanonicalDouble(hissLowpassFfmpegDefaultCutoffHz)} Hz '
          'or a telephone-bandwidth lowpass.',
    );
  }

  static HissLowpassError invalidPoles({required int requestedPoles}) {
    return HissLowpassError(
      code: invalidPolesCode,
      messageZh:
          '请求的 poles=$requestedPoles 无效；本机 FFmpeg 7.1.5 lowpass '
          '只接受 1 或 2（默认 2）。规划器不编造替代阶数，返回空滤镜图，'
          'PCM 不变。',
      messageEn:
          'Requested poles=$requestedPoles is invalid; this machine\'s '
          'FFmpeg 7.1.5 lowpass accepts only 1 or 2 (default 2). The '
          'planner does not invent a substitute pole count; it returns '
          'an empty filter graph and does not change PCM.',
    );
  }

  static HissLowpassError invalidMix({required double requestedMix}) {
    final text = formatDisplayNumber(requestedMix);
    return HissLowpassError(
      code: invalidMixCode,
      messageZh:
          '请求的 mix=$text 无效（必须为有限数值）。有限但越界的 mix 会夹紧到 '
          '0..1 并给出警告；非有限 mix 不夹紧，规划器返回空滤镜图，PCM 不变。',
      messageEn:
          'Requested mix=$text is invalid (must be a finite number). '
          'A finite but out-of-range mix is clamped into 0..1 with a '
          'warning; a non-finite mix is not clamped. The planner '
          'returns an empty filter graph and does not change PCM.',
    );
  }

  static HissLowpassError invalidSampleRate({required int sampleRateHz}) {
    return HissLowpassError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须落在 '
          '$hissLowpassSampleRateMin..$hissLowpassSampleRateMax Hz。'
          '规划器返回空滤镜图，不发出 lowpass。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be '
          'in $hissLowpassSampleRateMin..$hissLowpassSampleRateMax Hz. '
          'The planner returns an empty filter graph and does not emit '
          'lowpass.',
    );
  }

  static HissLowpassError invalidChannelCount({required int channelCount}) {
    return HissLowpassError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$hissLowpassChannelCountMin..$hissLowpassChannelCountMax。'
          '规划器返回空滤镜图，不发出 lowpass。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $hissLowpassChannelCountMin..$hissLowpassChannelCountMax. '
          'The planner returns an empty filter graph and does not emit '
          'lowpass.',
    );
  }

  static HissLowpassError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(hissLowpassTimeEpsilon);
    final maxText = formatCanonicalDouble(hissLowpassTimeMax);
    return HissLowpassError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图，不发出 lowpass。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph and does not emit lowpass.',
    );
  }

  static HissLowpassError invalidInputIndex({required int inputIndex}) {
    return HissLowpassError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$hissLowpassInputIndexMax。规划器返回空滤镜图，'
          '不发出 lowpass。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$hissLowpassInputIndexMax. The planner returns an empty '
          'filter graph and does not emit lowpass.',
    );
  }

  static HissLowpassError nyquistBelowHissRange({
    required int sampleRateHz,
  }) {
    final cap = nyquistSafeCapHz(sampleRateHz);
    final capText = formatCanonicalDouble(cap);
    final minText = formatCanonicalDouble(hissLowpassCutoffHzMin);
    return HissLowpassError(
      code: nyquistBelowHissRangeCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 的 Nyquist 安全上限 '
          '0.9*(sr/2)=$capText Hz 低于嘶声施加下限 $minText Hz。'
          '规划器返回空滤镜图，不发出 lowpass，也不会静默落入电话带宽'
          '或 FFmpeg lowpass 默认的 '
          '${formatCanonicalDouble(hissLowpassFfmpegDefaultCutoffHz)} Hz。',
      messageEn:
          'Session sample rate $sampleRateHz Hz has a Nyquist-safe cap '
          'of 0.9*(sr/2)=$capText Hz, which is below the inclusive hiss '
          'floor of $minText Hz. The planner returns an empty filter '
          'graph and does not emit lowpass; it will not silently drop '
          'into telephone-bandwidth or the FFmpeg lowpass default of '
          '${formatCanonicalDouble(hissLowpassFfmpegDefaultCutoffHz)} Hz.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static HissLowpassError fromJson(Map<String, Object?> json) {
    return HissLowpassError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HissLowpassError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
