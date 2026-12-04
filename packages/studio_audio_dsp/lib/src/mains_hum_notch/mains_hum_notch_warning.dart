/// Structured standalone mains-hum notch warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'mains_hum_notch_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class MainsHumNotchWarning {
  MainsHumNotchWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const reportOnlyNoFilterCode = 'report_only_no_filter';
  static const frequencyClampedCode = 'frequency_clamped';
  static const harmonicAboveNyquistCode = 'harmonic_above_nyquist';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static MainsHumNotchWarning reportOnlyNoFilter() => MainsHumNotchWarning(
    code: reportOnlyNoFilterCode,
    messageZh: '仅报告预设不施加 bandreject 市电哼声陷波，也不改变 PCM。',
    messageEn:
        'The report-only preset does not emit a bandreject mains-hum '
        'notch and does not change PCM.',
  );

  static MainsHumNotchWarning frequencyClamped({
    required double requestedFundamentalHz,
    required double appliedFundamentalHz,
  }) {
    final requested = formatCanonicalDouble(requestedFundamentalHz);
    final applied = formatCanonicalDouble(appliedFundamentalHz);
    return MainsHumNotchWarning(
      code: frequencyClampedCode,
      messageZh:
          '请求的市电基频 $requested Hz 落在文档化窗口内但不是精确的 50.0 或 '
          '60.0，已夹紧为 $applied Hz。夹紧策略：闭区间 '
          '[${formatCanonicalDouble(mainsHumNotchWindow50MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow50MaxHz)}] 解析为 50.0，'
          '闭区间 [${formatCanonicalDouble(mainsHumNotchWindow60MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow60MaxHz)}] 解析为 60.0；'
          '精确 50.0 / 60.0 不发出本警告。窗口外的有限值（含 0、55、'
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)}）'
          '不夹紧，改走 structured error。',
      messageEn:
          'Requested mains fundamental $requested Hz sits inside a '
          'documented window but is not exact 50.0 or 60.0, and was '
          'clamped to $applied Hz. Clamp policy: the inclusive window '
          '[${formatCanonicalDouble(mainsHumNotchWindow50MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow50MaxHz)}] resolves '
          'to 50.0 and [${formatCanonicalDouble(mainsHumNotchWindow60MinHz)}, '
          '${formatCanonicalDouble(mainsHumNotchWindow60MaxHz)}] resolves '
          'to 60.0; exact 50.0 / 60.0 does not raise this warning. '
          'Finite values outside both windows (including 0, 55, and '
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)}) '
          'are not clamped and take the structured-error path instead.',
    );
  }

  static MainsHumNotchWarning harmonicAboveNyquist({
    required double fundamentalHz,
    required List<double> omittedHz,
    required List<double> emittedHz,
    required int sampleRateHz,
  }) {
    final fundamental = formatCanonicalDouble(fundamentalHz);
    final omitted = omittedHz.map(formatCanonicalDouble).join(', ');
    final emitted = emittedHz.map(formatCanonicalDouble).join(', ');
    final nyquistText = formatCanonicalDouble(nyquistHz(sampleRateHz));
    return MainsHumNotchWarning(
      code: harmonicAboveNyquistCode,
      messageZh:
          '请求叠加奇次谐波时，基频 $fundamental Hz 的部分谐波 '
          '($omitted Hz) 不低于会话采样率 $sampleRateHz Hz 的奈奎斯特频率 '
          'sr/2=$nyquistText Hz，这些谐波级已被省略。仍发出低于奈奎斯特的级 '
          '($emitted Hz)，不会回退到中频陷波或 FFmpeg bandreject 默认的 '
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)} Hz。',
      messageEn:
          'Odd harmonics were requested, but some harmonics of '
          'fundamental $fundamental Hz ($omitted Hz) are not strictly '
          'below Nyquist (sr/2=$nyquistText Hz) for session sample rate '
          '$sampleRateHz Hz and those stages were omitted. Remaining '
          'in-band stages ($emitted Hz) are still emitted. The planner '
          'does not fall back to a mid-frequency notch or the FFmpeg '
          'bandreject default of '
          '${formatCanonicalDouble(mainsHumNotchFfmpegDefaultFrequencyHz)} '
          'Hz.',
    );
  }

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    reportOnlyNoFilterCode,
    frequencyClampedCode,
    harmonicAboveNyquistCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static MainsHumNotchWarning fromJson(Map<String, Object?> json) {
    return MainsHumNotchWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MainsHumNotchWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
