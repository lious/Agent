/// Structured standalone rumble highpass errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'rumble_highpass_units.dart';

/// A single planner error attached to a [RumbleHighpassPlan]. [code]
/// values are stable snake_case identifiers; messages are fixed
/// Chinese / English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class RumbleHighpassError {
  RumbleHighpassError({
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

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static RumbleHighpassError invalidCutoff({
    required double? requestedCutoffHz,
  }) {
    final text = requestedCutoffHz == null
        ? 'null'
        : formatDisplayNumber(requestedCutoffHz);
    return RumbleHighpassError(
      code: invalidCutoffCode,
      messageZh:
          '请求的截止频率 $text Hz 无效（必须为有限且大于 0 的赫兹值）。'
          '规划器不会把 0 或非有限值静默夹紧到 '
          '${formatCanonicalDouble(rumbleHighpassCutoffHzMin)} Hz，'
          '也不会发出 highpass=f=0 作为成功路径；返回空滤镜图，PCM 不变。'
          '本规划器不是通用 EQ，也不会回退到 FFmpeg highpass 默认的 '
          '${formatCanonicalDouble(rumbleHighpassFfmpegDefaultCutoffHz)} Hz。',
      messageEn:
          'Requested cutoff $text Hz is invalid (must be a finite Hertz '
          'value greater than 0). The planner will not silently clamp 0 '
          'or a non-finite value up to '
          '${formatCanonicalDouble(rumbleHighpassCutoffHzMin)} Hz, and '
          'will not emit highpass=f=0 as a success path; it returns an '
          'empty filter graph and does not change PCM. This planner is '
          'not a general EQ and will not fall back to the FFmpeg '
          'highpass default of '
          '${formatCanonicalDouble(rumbleHighpassFfmpegDefaultCutoffHz)} Hz.',
    );
  }

  static RumbleHighpassError invalidPoles({required int requestedPoles}) {
    return RumbleHighpassError(
      code: invalidPolesCode,
      messageZh:
          '请求的 poles=$requestedPoles 无效；本机 FFmpeg 7.1.5 highpass '
          '只接受 1 或 2（默认 2）。规划器不编造替代阶数，返回空滤镜图，'
          'PCM 不变。',
      messageEn:
          'Requested poles=$requestedPoles is invalid; this machine\'s '
          'FFmpeg 7.1.5 highpass accepts only 1 or 2 (default 2). The '
          'planner does not invent a substitute pole count; it returns '
          'an empty filter graph and does not change PCM.',
    );
  }

  static RumbleHighpassError invalidMix({required double requestedMix}) {
    final text = formatDisplayNumber(requestedMix);
    return RumbleHighpassError(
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

  static RumbleHighpassError invalidSampleRate({required int sampleRateHz}) {
    return RumbleHighpassError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须落在 '
          '$rumbleHighpassSampleRateMin..$rumbleHighpassSampleRateMax Hz。'
          '规划器返回空滤镜图，不发出 highpass。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be '
          'in $rumbleHighpassSampleRateMin..$rumbleHighpassSampleRateMax Hz. '
          'The planner returns an empty filter graph and does not emit '
          'highpass.',
    );
  }

  static RumbleHighpassError invalidChannelCount({required int channelCount}) {
    return RumbleHighpassError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$rumbleHighpassChannelCountMin..$rumbleHighpassChannelCountMax。'
          '规划器返回空滤镜图，不发出 highpass。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $rumbleHighpassChannelCountMin..$rumbleHighpassChannelCountMax. '
          'The planner returns an empty filter graph and does not emit '
          'highpass.',
    );
  }

  static RumbleHighpassError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(rumbleHighpassTimeEpsilon);
    final maxText = formatCanonicalDouble(rumbleHighpassTimeMax);
    return RumbleHighpassError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图，不发出 highpass。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph and does not emit highpass.',
    );
  }

  static RumbleHighpassError invalidInputIndex({required int inputIndex}) {
    return RumbleHighpassError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$rumbleHighpassInputIndexMax。规划器返回空滤镜图，'
          '不发出 highpass。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$rumbleHighpassInputIndexMax. The planner returns an empty '
          'filter graph and does not emit highpass.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RumbleHighpassError fromJson(Map<String, Object?> json) {
    return RumbleHighpassError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RumbleHighpassError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
