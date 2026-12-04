/// Deterministic editorial edit-join warnings with bilingual advice.
/// Web-safe: no dart:io.
library;

import 'edit_join_smooth_units.dart';

/// A single planner warning. [code] values are stable snake_case
/// identifiers; messages are fixed Chinese / English strings so JSON
/// round-trips stay byte-identical.
final class EditJoinSmoothWarning {
  EditJoinSmoothWarning({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const requestedCrossfadeIgnoredCode = 'requested_crossfade_ignored';
  static const crossfadeShortenedForMediaEdgeCode =
      'crossfade_shortened_for_media_edge';
  static const hardCutNoFadeCode = 'hard_cut_no_fade';
  static const seamPeakUnmeasuredCode = 'seam_peak_unmeasured';

  static const jsonKeys = <String>['code', 'messageZh', 'messageEn'];

  final String code;
  final String messageZh;
  final String messageEn;

  static EditJoinSmoothWarning requestedCrossfadeIgnored() =>
      EditJoinSmoothWarning(
        code: requestedCrossfadeIgnoredCode,
        messageZh: '硬切报告预设忽略调用方给出的非零交叉时长，保持 0 ms 且不做淡化。',
        messageEn: 'The hard-cut report preset ignores a caller-supplied non-zero crossfade duration, keeps 0 ms, and applies no fade.',
      );

  static EditJoinSmoothWarning crossfadeShortenedForMediaEdge() =>
      EditJoinSmoothWarning(
        code: crossfadeShortenedForMediaEdgeCode,
        messageZh: '请求的交叉淡化长于切点距素材边界（或较短一侧）的可用时长，已缩短交叉，不会产生负时长，也不会用房间声填补。',
        messageEn: 'The requested crossfade is longer than the available handle to a media edge (or the shorter side of the cut); the crossfade was shortened, never made negative, and was not filled with room tone.',
      );

  static EditJoinSmoothWarning hardCutNoFade() => EditJoinSmoothWarning(
    code: hardCutNoFadeCode,
    messageZh: '硬切报告预设不施加任何淡化，仅报告接缝峰值；滤镜图使用 concat，不含 afade 或 acrossfade。',
    messageEn: 'The hard-cut report preset applies no fade and only reports the seam peak; the filter graph uses concat and does not contain afade or acrossfade.',
  );

  static EditJoinSmoothWarning seamPeakUnmeasured() => EditJoinSmoothWarning(
    code: seamPeakUnmeasuredCode,
    messageZh: '硬切报告缺少已测接缝峰值或样本，规划器不会打开媒体或臆造峰值。',
    messageEn: 'The hard-cut report is missing an already-measured seam peak or samples; the planner will not open media or invent a peak.',
  );

  /// Canonical emission order for known warning codes.
  static const List<String> canonicalCodeOrder = <String>[
    requestedCrossfadeIgnoredCode,
    crossfadeShortenedForMediaEdgeCode,
    hardCutNoFadeCode,
    seamPeakUnmeasuredCode,
  ];

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothWarning fromJson(Map<String, Object?> json) {
    return EditJoinSmoothWarning(
      code: requireJsonStringArg(json, 'code'),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EditJoinSmoothWarning &&
        other.code == code &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, messageZh, messageEn);
}
