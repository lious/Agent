/// Deterministic impulse-declick warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'declick_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class DeclickWarning {
  DeclickWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const impulsePointsUnspecifiedCode = 'impulse_points_unspecified';
  static const reportOnlyNoRepairCode = 'report_only_no_repair';
  static const impulsePeakUnmeasuredCode = 'impulse_peak_unmeasured';
  static const impulseScopeClampedToMediaEdgeCode =
      'impulse_scope_clamped_to_media_edge';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static DeclickWarning impulsePointsUnspecified() => DeclickWarning(
    code: impulsePointsUnspecifiedCode,
    messageZh: '未提供已定位的脉冲点，规划器按预设窗口做全段去咔嗒，不会伪造脉冲检测时间戳。',
    messageEn: 'No already-located impulse points were provided; the planner runs a full-segment declick according to the preset window and will not forge impulse-detection timestamps.',
  );

  static DeclickWarning reportOnlyNoRepair() => DeclickWarning(
    code: reportOnlyNoRepairCode,
    messageZh: '仅报告预设不施加 adeclick 修复滤镜，也不改变 PCM；只报告调用方已提供的脉冲点与已测峰值。',
    messageEn: 'The report-only preset does not emit an adeclick repair filter and does not change PCM; it only reports caller-supplied impulse points and already-measured peaks.',
  );

  static DeclickWarning impulsePeakUnmeasured() => DeclickWarning(
    code: impulsePeakUnmeasuredCode,
    messageZh: '缺少已测脉冲峰值，规划器不会打开媒体或臆造峰值，也不会伪造脉冲检测时间戳。',
    messageEn: 'An already-measured impulse peak is missing; the planner will not open media, invent a peak, or forge impulse-detection timestamps.',
  );

  static DeclickWarning impulseScopeClampedToMediaEdge() => DeclickWarning(
    code: impulseScopeClampedToMediaEdgeCode,
    messageZh: '脉冲修复或报告窗口已在素材边界处缩短，不会超出 [0, 时长]，也不会产生负时长。',
    messageEn: 'An impulse repair or report window was shortened at a media edge; it is never extended outside [0, duration] and never made negative.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    impulsePointsUnspecifiedCode,
    reportOnlyNoRepairCode,
    impulsePeakUnmeasuredCode,
    impulseScopeClampedToMediaEdgeCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickWarning fromJson(Map<String, Object?> json) {
    return DeclickWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DeclickWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
