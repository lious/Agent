/// Structured standalone apad errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'apad_units.dart';

/// A single planner error attached to an [ApadPlan]. [code]
/// values are stable identifiers; messages are fixed Chinese /
/// English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class ApadError {
  ApadError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const invalidApadSpecCode = 'invalidApadSpec';
  static const insufficientApadSpecCode = 'insufficientApadSpec';
  static const unsupportedChannelLayoutCode = 'unsupportedChannelLayout';
  static const invalidSampleRateCode = 'invalid_sample_rate';
  static const invalidChannelCountCode = 'invalid_channel_count';
  static const invalidDurationCode = 'invalid_duration';
  static const invalidInputIndexCode = 'invalid_input_index';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static ApadError invalidApadSpec({
    required double? requestedPadDur,
    required double? requestedWholeDur,
    required double sourceDurationSec,
  }) {
    final padText = formatDisplayOptionalNumber(requestedPadDur);
    final wholeText = formatDisplayOptionalNumber(requestedWholeDur);
    final sourceText = formatDisplayNumber(sourceDurationSec);
    return ApadError(
      code: invalidApadSpecCode,
      messageZh:
          '请求的节目静音垫长规格无效：pad_dur=$padText、whole_dur=$wholeText、'
          '源时长=${sourceText}s。负值、非有限、同时声明 pad_dur 与 whole_dur、'
          '或 whole_dur ≤ 源时长都不会被夹紧，也不会回退到裸 apad（本机会一直垫，'
          '直到外层 -t）。规划器返回空滤镜图，不发出 apad，PCM 不变。',
      messageEn:
          'Requested program-silence-pad specification is invalid: '
          'pad_dur=$padText, whole_dur=$wholeText, source duration='
          '${sourceText}s. Negative values, non-finite numbers, '
          'declaring both pad_dur and whole_dur, or whole_dur ≤ source '
          'duration are never clamped and never fall back to a bare '
          'apad (on this 7.1.5 binary a bare apad pads forever until '
          'an outer -t). The planner returns an empty filter graph, '
          'does not emit apad, and does not change PCM.',
    );
  }

  static ApadError insufficientApadSpec({
    required double? requestedPadDur,
    required double? requestedWholeDur,
  }) {
    final padText = formatDisplayOptionalNumber(requestedPadDur);
    final wholeText = formatDisplayOptionalNumber(requestedWholeDur);
    return ApadError(
      code: insufficientApadSpecCode,
      messageZh:
          '节目静音垫长规格不足：pad_dur=$padText、whole_dur=$wholeText。'
          '缺垫长声明且未选择预设，或 pad_dur=0（本机上是位级 identity），'
          '都不得当作「已垫长」。规划器返回空滤镜图，不发出 apad，也不回退到'
          '裸滤镜（本机会一直垫，直到外层 -t）。PCM 不变。',
      messageEn:
          'Program-silence-pad specification is insufficient: '
          'pad_dur=$padText, whole_dur=$wholeText. A missing pad '
          'declaration with no preset, or pad_dur=0 (bit-identical '
          'identity on this box), is never treated as already padded. '
          'The planner returns an empty filter graph, does not emit '
          'apad, and never falls back to a bare filter (on this 7.1.5 '
          'binary a bare apad pads forever until an outer -t). PCM is '
          'unchanged.',
    );
  }

  static ApadError unsupportedChannelLayout({
    required int channelCount,
  }) {
    return ApadError(
      code: unsupportedChannelLayoutCode,
      messageZh:
          '会话声道布局 $channelCount ch 不受支持。本规划器接受单声道与立体声 '
          '（1 ch 或 2 ch），不得改变采样率或声道数。5.1 或其它布局都会被拒绝。'
          '规划器返回空滤镜图，不发出 apad，PCM 与布局不变。',
      messageEn:
          'Session channel layout $channelCount ch is unsupported. This '
          'planner accepts mono and stereo (1 ch or 2 ch) and does not '
          'change sample rate or channel count. 5.1 or any other layout '
          'is rejected. The planner returns an empty filter graph, does '
          'not emit apad, and does not change PCM or layout.',
    );
  }

  static ApadError invalidSampleRate({required int sampleRateHz}) {
    return ApadError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须为落在 '
          '$apadSampleRateMin..$apadSampleRateMax Hz '
          '的正整数。非正或非有限会话采样率不会被当作有效会话。'
          '规划器返回空滤镜图，不发出 apad。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be a '
          'positive integer in $apadSampleRateMin..'
          '$apadSampleRateMax Hz. A non-positive sample rate is '
          'not a valid session. The planner returns an empty filter '
          'graph and does not emit apad.',
    );
  }

  static ApadError invalidChannelCount({required int channelCount}) {
    return ApadError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$apadChannelCountMin..$apadChannelCountMax。'
          '规划器返回空滤镜图，不发出 apad。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $apadChannelCountMin..$apadChannelCountMax. '
          'The planner returns an empty filter graph and does not emit '
          'apad.',
    );
  }

  static ApadError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(apadTimeEpsilon);
    final maxText = formatCanonicalDouble(apadTimeMax);
    return ApadError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图，不发出 apad。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph and does not emit apad.',
    );
  }

  static ApadError invalidInputIndex({required int inputIndex}) {
    return ApadError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$apadInputIndexMax。规划器返回空滤镜图，'
          '不发出 apad。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$apadInputIndexMax. The planner returns an empty '
          'filter graph and does not emit apad.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ApadError fromJson(Map<String, Object?> json) {
    return ApadError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ApadError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
