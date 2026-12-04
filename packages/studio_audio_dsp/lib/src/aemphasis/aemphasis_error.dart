/// Structured standalone de-emphasis errors with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'aemphasis_units.dart';

/// A single planner error attached to an [AemphasisPlan]. [code]
/// values are stable identifiers; messages are fixed Chinese /
/// English strings so JSON round-trips stay byte-identical.
///
/// Unlike an uncaught exception, these codes are expected plan
/// outcomes (empty filter graph, PCM unchanged).
final class AemphasisError {
  AemphasisError({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const invalidEmphasisTypeCode = 'invalidEmphasisType';
  static const insufficientEmphasisSpecCode = 'insufficientEmphasisSpec';
  static const productionModeUnsupportedCode = 'production_mode_unsupported';
  static const invalidSampleRateCode = 'invalid_sample_rate';
  static const invalidChannelCountCode = 'invalid_channel_count';
  static const invalidDurationCode = 'invalid_duration';
  static const invalidInputIndexCode = 'invalid_input_index';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static AemphasisError invalidEmphasisType({required String requestedType}) {
    final text = formatDisplayToken(requestedType);
    return AemphasisError(
      code: invalidEmphasisTypeCode,
      messageZh:
          '请求的加重曲线类型 $text 无效。本阶段施加路径只接受 '
          'cd、riaa、75fm、50fm。未知类型（含 FFmpeg 的 col、emi、'
          'bsi、50kf、75kf，以及空字符串或拼写错误）不会被猜测成 '
          'CD / RIAA / FM，也不会回退到裸 aemphasis（本机默认就是 '
          'mode=reproduction 与 type=cd，会改 PCM）。规划器返回空滤镜图，'
          '不发出 aemphasis，PCM 不变。',
      messageEn:
          'Requested emphasis type $text is invalid. This phase\'s apply '
          'path accepts only cd, riaa, 75fm, and 50fm. Unknown types '
          '(including FFmpeg\'s col, emi, bsi, 50kf, 75kf, as well as '
          'an empty string or a typo) are never guessed as CD / RIAA / '
          'FM and never fall back to a bare aemphasis (on this 7.1.5 '
          'binary the defaults are mode=reproduction and type=cd, which '
          'change PCM). The planner returns an empty filter graph, does '
          'not emit aemphasis, and does not change PCM.',
    );
  }

  static AemphasisError insufficientEmphasisSpec({
    required String? requestedType,
    required String? requestedMode,
  }) {
    final typeText = formatDisplayToken(requestedType);
    final modeText = formatDisplayToken(requestedMode);
    return AemphasisError(
      code: insufficientEmphasisSpecCode,
      messageZh:
          '加重曲线规格不足：类型 $typeText、模式 $modeText。'
          '当调用方覆盖类型或模式时，两者都必须同时给出；模式必须是 '
          'reproduction（本阶段不把 production 预加重当作施加预设，'
          'production 走单独的 production_mode_unsupported）。'
          '缺省、空白或无法识别的模式不会被猜测，也不会发出裸 '
          'aemphasis。规划器返回空滤镜图，PCM 不变。',
      messageEn:
          'Emphasis specification is insufficient: type $typeText, mode '
          '$modeText. When the caller overrides type or mode, both must '
          'be supplied together; mode must be reproduction (this phase '
          'does not provide production pre-emphasis as an apply preset; '
          'an explicit production request uses the separate '
          'production_mode_unsupported error). Missing, blank, or '
          'unrecognized mode values are never guessed and never fall '
          'back to a bare aemphasis. The planner returns an empty '
          'filter graph and does not change PCM.',
    );
  }

  static AemphasisError productionModeUnsupported({
    required String requestedType,
    required String requestedMode,
  }) {
    final typeText = formatDisplayToken(requestedType);
    final modeText = formatDisplayToken(requestedMode);
    return AemphasisError(
      code: productionModeUnsupportedCode,
      messageZh:
          '请求的模式 $modeText（类型 $typeText）是 production 预加重。'
          '本阶段只施加 mode=reproduction 去加重，不提供 production '
          '作为默认施加预设。production 是 reproduction 的反向，但在本机 '
          's16 上 production 后再 reproduction 的往返不是位级可逆的，'
          '不能用往返 SHA 当通过条件。规划器返回空滤镜图，不发出 '
          'aemphasis，PCM 不变。',
      messageEn:
          'Requested mode $modeText (type $typeText) is production '
          'pre-emphasis. This phase only applies mode=reproduction '
          'de-emphasis and does not provide production as an apply '
          'preset. Production is the inverse of reproduction, but a '
          'production-then-reproduction s16 roundtrip is not '
          'bit-identical on this box and must not be used as a pass '
          'condition. The planner returns an empty filter graph, does '
          'not emit aemphasis, and does not change PCM.',
    );
  }

  static AemphasisError invalidSampleRate({required int sampleRateHz}) {
    return AemphasisError(
      code: invalidSampleRateCode,
      messageZh:
          '会话采样率 $sampleRateHz Hz 无效；必须为落在 '
          '$aemphasisSampleRateMin..$aemphasisSampleRateMax Hz '
          '的正整数。非正或非有限会话采样率不会被当作有效会话。'
          '规划器返回空滤镜图，不发出 aemphasis。',
      messageEn:
          'Session sample rate $sampleRateHz Hz is invalid; it must be a '
          'positive integer in $aemphasisSampleRateMin..'
          '$aemphasisSampleRateMax Hz. A non-positive sample rate is '
          'not a valid session. The planner returns an empty filter '
          'graph and does not emit aemphasis.',
    );
  }

  static AemphasisError invalidChannelCount({required int channelCount}) {
    return AemphasisError(
      code: invalidChannelCountCode,
      messageZh:
          '会话声道数 $channelCount 无效；必须落在 '
          '$aemphasisChannelCountMin..$aemphasisChannelCountMax。'
          '规划器返回空滤镜图，不发出 aemphasis。',
      messageEn:
          'Session channel count $channelCount is invalid; it must be '
          'in $aemphasisChannelCountMin..$aemphasisChannelCountMax. '
          'The planner returns an empty filter graph and does not emit '
          'aemphasis.',
    );
  }

  static AemphasisError invalidDuration({required double durationSec}) {
    final text = formatDisplayNumber(durationSec);
    final minText = formatCanonicalDouble(aemphasisTimeEpsilon);
    final maxText = formatCanonicalDouble(aemphasisTimeMax);
    return AemphasisError(
      code: invalidDurationCode,
      messageZh:
          '节目时长 ${text}s 无效；必须为有限且落在 $minText..$maxText 秒。'
          '规划器返回空滤镜图，不发出 aemphasis。',
      messageEn:
          'Program duration ${text}s is invalid; it must be finite and '
          'in $minText..$maxText seconds. The planner returns an empty '
          'filter graph and does not emit aemphasis.',
    );
  }

  static AemphasisError invalidInputIndex({required int inputIndex}) {
    return AemphasisError(
      code: invalidInputIndexCode,
      messageZh:
          'FFmpeg 输入索引 $inputIndex 无效；必须落在 '
          '0..$aemphasisInputIndexMax。规划器返回空滤镜图，'
          '不发出 aemphasis。',
      messageEn:
          'FFmpeg input index $inputIndex is invalid; it must be in '
          '0..$aemphasisInputIndexMax. The planner returns an empty '
          'filter graph and does not emit aemphasis.',
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AemphasisError fromJson(Map<String, Object?> json) {
    return AemphasisError(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AemphasisError &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
