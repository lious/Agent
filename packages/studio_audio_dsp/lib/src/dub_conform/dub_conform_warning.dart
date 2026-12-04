/// Deterministic dub / VO timing-conform warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'dub_conform_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class DubConformWarning {
  DubConformWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const missingMeasuredDurationCode = 'missing_measured_duration';
  static const missingTargetDurationCode = 'missing_target_duration';
  static const cueIncompleteCode = 'cue_incomplete';
  static const rateExceedsLimitsCode = 'rate_exceeds_limits';
  static const landingMissedCode = 'landing_missed';
  static const alreadyInWindowCode = 'already_in_window';
  static const atempoChainTooLongCode = 'atempo_chain_too_long';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static DubConformWarning missingMeasuredDuration() => DubConformWarning(
    code: missingMeasuredDurationCode,
    messageZh: '缺少已测配音/旁白时长，规划器拒绝臆造 ASR 或词级时间戳，不会生成对齐滤镜。',
    messageEn: 'The already-measured dub/VO duration is missing; the planner refuses to invent ASR or word-level timings and will not emit a conform filter.',
  );

  static DubConformWarning missingTargetDuration() => DubConformWarning(
    code: missingTargetDurationCode,
    messageZh: '缺少画面或字幕窗的目标时长，规划器无法对齐，也不会伪造时间戳。',
    messageEn: 'The picture or subtitle-window target duration is missing; the planner cannot align and will not forge timings.',
  );

  static DubConformWarning cueIncomplete() => DubConformWarning(
    code: cueIncompleteCode,
    messageZh: '至少一个 cue 窗缺少已测配音时长或目标时长，规划器拒绝臆造 ASR，不会静默补齐。',
    messageEn: 'At least one cue window is missing a measured dub duration or a target duration; the planner refuses to invent ASR and will not silently fill the gap.',
  );

  static DubConformWarning rateExceedsLimits() => DubConformWarning(
    code: rateExceedsLimitsCode,
    messageZh: '所需速率超出该预设（或调用方覆盖）的最小/最大范围，已按边界钳制，不会静默裁切对白；未对齐的剩余时长已写入计划。',
    messageEn: 'The required rate exceeds this preset (or caller override) min/max; the rate was clamped to the legal window and dialogue was not silently cropped. The unapplied remainder is recorded on the plan.',
  );

  static DubConformWarning landingMissed() => DubConformWarning(
    code: landingMissedCode,
    messageZh: '在速率钳制之后，至少一个句末/cue 落点无法落到目标终点容差内；规划器不会裁切对白来强行贴合。',
    messageEn: 'After rate clamping, at least one end-of-sentence / cue landing cannot reach its target end within tolerance; the planner will not crop dialogue to force a fit.',
  );

  static DubConformWarning alreadyInWindow() => DubConformWarning(
    code: alreadyInWindowCode,
    messageZh: '已测时长已在目标容差窗口内，规划器仍给出对准目标的精确速率（或恒等 anull）。',
    messageEn: 'The measured duration is already inside the target tolerance window; the planner still emits the exact rate that hits the target (or identity anull).',
  );

  static DubConformWarning atempoChainTooLong() => DubConformWarning(
    code: atempoChainTooLongCode,
    messageZh: '拆分后的 atempo 级数超过该预设的最大链长，规划器拒绝生成滤镜以免图不可移植。',
    messageEn: 'The split atempo chain exceeds this preset\'s maximum chain length; the planner refuses to emit a filter so the graph stays portable.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    missingMeasuredDurationCode,
    missingTargetDurationCode,
    cueIncompleteCode,
    rateExceedsLimitsCode,
    landingMissedCode,
    alreadyInWindowCode,
    atempoChainTooLongCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DubConformWarning fromJson(Map<String, Object?> json) {
    return DubConformWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DubConformWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
