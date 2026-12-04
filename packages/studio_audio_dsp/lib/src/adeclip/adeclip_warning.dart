/// Deterministic limiter-repair (adeclip) warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'adeclip_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class AdeclipWarning {
  AdeclipWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const clipPeakUnmeasuredCode = 'clip_peak_unmeasured';
  static const reportOnlyNoRepairCode = 'report_only_no_repair';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static AdeclipWarning clipPeakUnmeasured() => AdeclipWarning(
    code: clipPeakUnmeasuredCode,
    messageZh: '缺少已测真实峰值，规划器仍按预设做全段 adeclip 限幅修复，不会打开媒体、臆造峰值，也不会伪造削波检测时间戳。',
    messageEn: 'An already-measured true peak is missing; the planner still runs a full-segment adeclip repair according to the preset and will not open media, invent a peak, or forge clip-detection timestamps.',
  );

  static AdeclipWarning reportOnlyNoRepair() => AdeclipWarning(
    code: reportOnlyNoRepairCode,
    messageZh: '仅报告预设不施加 adeclip 修复滤镜，也不改变 PCM；只报告调用方已提供的已测峰值与削波标志。',
    messageEn: 'The report-only preset does not emit an adeclip repair filter and does not change PCM; it only reports caller-supplied already-measured peaks and clipping flags.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    clipPeakUnmeasuredCode,
    reportOnlyNoRepairCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AdeclipWarning fromJson(Map<String, Object?> json) {
    return AdeclipWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AdeclipWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
