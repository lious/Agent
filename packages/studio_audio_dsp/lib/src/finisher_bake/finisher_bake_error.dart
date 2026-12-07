/// Structured audio finisher-bake errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'finisher_bake_units.dart';

/// A single planner error attached to an [AudioFinisherBakePlan].
/// [code] values are stable identifiers; messages are fixed Chinese /
/// English strings so JSON round-trips stay byte-identical.
final class AudioFinisherBakeError {
  AudioFinisherBakeError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  /// Unknown / forbidden segment id, illegal domain order
  /// (apad before dynaudnorm), or other illegal bake combination.
  static const invalidBakeSpecCode = 'invalidBakeSpec';

  /// Every candidate segment was skipped, or the caller supplied
  /// no segments / known bake preset.
  static const insufficientBakeSpecCode = 'insufficientBakeSpec';

  static const unsupportedChannelLayoutCode = 'unsupportedChannelLayout';
  static const invalidSampleRateCode = 'invalid_sample_rate';
  static const invalidChannelCountCode = 'invalid_channel_count';
  static const invalidDurationCode = 'invalid_duration';
  static const invalidInputIndexCode = 'invalid_input_index';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static AudioFinisherBakeError invalidBakeSpec({
    required String detailZh,
    required String detailEn,
  }) {
    return AudioFinisherBakeError(
      code: invalidBakeSpecCode,
      messageZh:
          '非法混音精修烘焙组合（$detailZh）。已返回空烘焙图；域内顺序为 '
          'dynaudnorm → apad，不会静默交换，也不会夹紧或用裸 apad / loudnorm 冒充。',
      messageEn:
          'Illegal audio finisher-bake combination ($detailEn). An '
          'empty bake graph was returned; in-domain order is '
          'dynaudnorm → apad and is never silently swapped, clamped, '
          'or impersonated with a bare apad / loudnorm.',
    );
  }

  static AudioFinisherBakeError insufficientBakeSpec({
    required List<String> requested,
    required List<String> skipped,
  }) {
    final requestedText = requested.isEmpty ? '(none)' : requested.join(',');
    final skippedText = skipped.isEmpty ? '(none)' : skipped.join(',');
    return AudioFinisherBakeError(
      code: insufficientBakeSpecCode,
      messageZh:
          '混音精修烘焙规格不足：请求段=$requestedText，跳过段=$skippedText。'
          '全部候选均为 report_only / 空图 / 不足规格，或缺少可施加段时，'
          '不得假装已烘焙。规划器返回空滤镜图，不发出 apad / dynaudnorm，PCM 不变。',
      messageEn:
          'Audio finisher-bake specification is insufficient: '
          'requested=$requestedText, skipped=$skippedText. When every '
          'candidate is report_only / empty / insufficient, or no '
          'applicable segment is declared, nothing is pretended to '
          'have been baked. The planner returns an empty filter graph, '
          'does not emit apad / dynaudnorm, and does not change PCM.',
    );
  }

  static AudioFinisherBakeError unsupportedChannelLayout({
    required int channelCount,
  }) {
    return AudioFinisherBakeError(
      code: unsupportedChannelLayoutCode,
      messageZh:
          '会话声道布局 $channelCount ch 不受支持。本规划器接受单声道与立体声 '
          '（1 ch 或 2 ch），不得改变采样率或声道数。规划器返回空滤镜图，PCM 与布局不变。',
      messageEn:
          'Session channel layout $channelCount ch is unsupported. This '
          'planner accepts mono and stereo (1 ch or 2 ch) and does not '
          'change sample rate or channel count. The planner returns an '
          'empty filter graph and does not change PCM or layout.',
    );
  }

  static AudioFinisherBakeError invalidSampleRate({required int sampleRateHz}) {
    return AudioFinisherBakeError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须为落在 '
          '$audioFinisherBakeSampleRateMin..$audioFinisherBakeSampleRateMax Hz '
          '的正整数。规划器返回空滤镜图。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be a '
          'positive integer in $audioFinisherBakeSampleRateMin..'
          '$audioFinisherBakeSampleRateMax Hz. The planner returns an '
          'empty filter graph.',
    );
  }

  static AudioFinisherBakeError invalidChannelCount({required int channelCount}) {
    return AudioFinisherBakeError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$audioFinisherBakeChannelCountMin..$audioFinisherBakeChannelCountMax。'
          '规划器返回空滤镜图。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $audioFinisherBakeChannelCountMin..'
          '$audioFinisherBakeChannelCountMax. The planner returns an '
          'empty filter graph.',
    );
  }

  static AudioFinisherBakeError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(audioFinisherBakeTimeEpsilon);
    final maxText = formatCanonicalDouble(audioFinisherBakeTimeMax);
    return AudioFinisherBakeError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph.',
    );
  }

  static AudioFinisherBakeError invalidInputIndex({required int inputIndex}) {
    return AudioFinisherBakeError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$audioFinisherBakeInputIndexMax。规划器返回空滤镜图。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$audioFinisherBakeInputIndexMax. The planner returns an '
          'empty filter graph.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFinisherBakeError fromJson(Map<String, Object?> json) {
    return AudioFinisherBakeError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AudioFinisherBakeError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
