/// Built-in editorial edit-join crossfade preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued join styles for [EditJoinSmoothPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 24.04 brief.
enum EditJoinSmoothPresetId {
  jumpCutSoft('jump_cut_soft', '软跳切', 'Jump Cut Soft'),
  interviewGap('interview_gap', '访谈间隙', 'Interview Gap'),
  musicEdit('music_edit', '音乐剪辑', 'Music Edit'),
  hardCutReport('hard_cut_report', '硬切报告', 'Hard Cut Report');

  const EditJoinSmoothPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<EditJoinSmoothPresetId> catalog = <EditJoinSmoothPresetId>[
    EditJoinSmoothPresetId.jumpCutSoft,
    EditJoinSmoothPresetId.interviewGap,
    EditJoinSmoothPresetId.musicEdit,
    EditJoinSmoothPresetId.hardCutReport,
  ];

  /// True when this preset must not emit any fade.
  bool get reportsHardCutOnly => this == EditJoinSmoothPresetId.hardCutReport;

  static EditJoinSmoothPresetId fromId(String id) {
    return EditJoinSmoothPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown editorial edit-join crossfade preset',
      ),
    );
  }
}
