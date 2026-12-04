/// Built-in editorial edit-join crossfade presets.
/// Web-safe: no dart:io.
library;

import 'edit_join_smooth_fade_curve.dart';
import 'edit_join_smooth_preset_id.dart';
import 'edit_join_smooth_units.dart';

/// A validated join style: the default overlap, the fade curve, the
/// duration-error tolerance the E2E pass/fail check uses, and the
/// window used to inspect an unsmoothed seam.
///
/// Documented defaults (crossfade duration is in seconds; curves
/// compile to FFmpeg 7.1.5 `acrossfade` `c1` / `c2` names):
///   * `jump_cut_soft` — 10 ms, equal-power (`hsin`), 5 ms
///     tolerance. Mid-range of the briefed 8–12 ms window; short
///     enough that both sides of a jump cut stay recognizable.
///   * `interview_gap` — 30 ms, equal-power (`hsin`), 8 ms
///     tolerance. Mid-range of the briefed 20–40 ms window; a
///     slightly longer talk-edit soften.
///   * `music_edit` — 60 ms, equal-power (`hsin`), 10 ms tolerance.
///     Mid-range of the briefed 50–80 ms window; long enough to
///     hide a music edit, short enough that the downbeat stays
///     recognizable.
///   * `hard_cut_report` — 0 ms, no fade. The planner emits a
///     `concat` graph, never `afade` / `acrossfade`, and reports an
///     already-measured seam peak / click when the caller supplies
///     one. The unused curve field is stored as linear (`tri`).
final class EditJoinSmoothPreset {
  EditJoinSmoothPreset({
    required this.id,
    required this.fadeCurve,
    required double defaultCrossfadeSec,
    required double durationToleranceSec,
    required double seamWindowSec,
  }) : defaultCrossfadeSec = canonicalizeEditJoinSmoothDouble(
         defaultCrossfadeSec,
       ),
       durationToleranceSec = canonicalizeEditJoinSmoothDouble(
         durationToleranceSec,
       ),
       seamWindowSec = canonicalizeEditJoinSmoothDouble(seamWindowSec) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'defaultCrossfadeSec',
    'fadeCurve',
    'durationToleranceSec',
    'seamWindowSec',
  ];

  final EditJoinSmoothPresetId id;

  /// Default overlap requested at each cut, in seconds.
  final double defaultCrossfadeSec;

  /// Curve compiled into `acrossfade` `c1` / `c2` when a fade is
  /// applied. Ignored by [EditJoinSmoothPresetId.hardCutReport].
  final EditJoinSmoothFadeCurve fadeCurve;

  /// Inclusive duration-error window used by the planner and E2E,
  /// in seconds.
  final double durationToleranceSec;

  /// Half-window used to inspect an unsmoothed seam, in seconds.
  final double seamWindowSec;

  String get nameZh => id.nameZh;

  String get nameEn => id.nameEn;

  /// True when this preset must not emit any fade.
  bool get reportsHardCutOnly => id.reportsHardCutOnly;

  /// Jump-cut soften: 10 ms, equal-power, 5 ms tolerance.
  static final jumpCutSoft = EditJoinSmoothPreset(
    id: EditJoinSmoothPresetId.jumpCutSoft,
    fadeCurve: EditJoinSmoothFadeCurve.equalPower,
    defaultCrossfadeSec: 0.010,
    durationToleranceSec: 0.005,
    seamWindowSec: editJoinSmoothDefaultSeamWindowSec,
  );

  /// Interview talk-edit soften: 30 ms, equal-power, 8 ms tolerance.
  static final interviewGap = EditJoinSmoothPreset(
    id: EditJoinSmoothPresetId.interviewGap,
    fadeCurve: EditJoinSmoothFadeCurve.equalPower,
    defaultCrossfadeSec: 0.030,
    durationToleranceSec: 0.008,
    seamWindowSec: editJoinSmoothDefaultSeamWindowSec,
  );

  /// Music-edit soften: 60 ms, equal-power, 10 ms tolerance.
  static final musicEdit = EditJoinSmoothPreset(
    id: EditJoinSmoothPresetId.musicEdit,
    fadeCurve: EditJoinSmoothFadeCurve.equalPower,
    defaultCrossfadeSec: 0.060,
    durationToleranceSec: 0.010,
    seamWindowSec: editJoinSmoothDefaultSeamWindowSec,
  );

  /// Hard-cut report: 0 ms, no fade, 5 ms tolerance.
  static final hardCutReport = EditJoinSmoothPreset(
    id: EditJoinSmoothPresetId.hardCutReport,
    fadeCurve: EditJoinSmoothFadeCurve.linear,
    defaultCrossfadeSec: 0.0,
    durationToleranceSec: 0.005,
    seamWindowSec: editJoinSmoothDefaultSeamWindowSec,
  );

  static final List<EditJoinSmoothPreset> catalog = <EditJoinSmoothPreset>[
    jumpCutSoft,
    interviewGap,
    musicEdit,
    hardCutReport,
  ];

  static EditJoinSmoothPreset byId(EditJoinSmoothPresetId id) {
    switch (id) {
      case EditJoinSmoothPresetId.jumpCutSoft:
        return jumpCutSoft;
      case EditJoinSmoothPresetId.interviewGap:
        return interviewGap;
      case EditJoinSmoothPresetId.musicEdit:
        return musicEdit;
      case EditJoinSmoothPresetId.hardCutReport:
        return hardCutReport;
    }
  }

  static EditJoinSmoothPreset fromId(String id) =>
      byId(EditJoinSmoothPresetId.fromId(id));

  void _validate() {
    requireInRange(
      defaultCrossfadeSec,
      'defaultCrossfadeSec',
      editJoinSmoothCrossfadeAbsMin,
      editJoinSmoothCrossfadeAbsMax,
    );
    requireInRange(
      durationToleranceSec,
      'durationToleranceSec',
      editJoinSmoothToleranceAbsMin,
      editJoinSmoothToleranceAbsMax,
    );
    requireInRange(
      seamWindowSec,
      'seamWindowSec',
      editJoinSmoothSeamWindowAbsMin,
      editJoinSmoothSeamWindowAbsMax,
    );
    if (id.reportsHardCutOnly && defaultCrossfadeSec > editJoinSmoothEpsilon) {
      throw ArgumentError.value(
        defaultCrossfadeSec,
        'defaultCrossfadeSec',
        'must be 0 for hard_cut_report',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'defaultCrossfadeSec': defaultCrossfadeSec,
    'fadeCurve': fadeCurve.id,
    'durationToleranceSec': durationToleranceSec,
    'seamWindowSec': seamWindowSec,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothPreset fromJson(Map<String, Object?> json) {
    final id = EditJoinSmoothPresetId.fromId(requireJsonStringArg(json, 'id'));
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    return EditJoinSmoothPreset(
      id: id,
      fadeCurve: EditJoinSmoothFadeCurve.fromId(
        requireJsonStringArg(json, 'fadeCurve'),
      ),
      defaultCrossfadeSec: requireJsonFiniteArg(json, 'defaultCrossfadeSec'),
      durationToleranceSec: requireJsonFiniteArg(json, 'durationToleranceSec'),
      seamWindowSec: requireJsonFiniteArg(json, 'seamWindowSec'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EditJoinSmoothPreset &&
        other.id == id &&
        other.fadeCurve == fadeCurve &&
        other.defaultCrossfadeSec == defaultCrossfadeSec &&
        other.durationToleranceSec == durationToleranceSec &&
        other.seamWindowSec == seamWindowSec;
  }

  @override
  int get hashCode => Object.hash(
    id,
    fadeCurve,
    defaultCrossfadeSec,
    durationToleranceSec,
    seamWindowSec,
  );
}
