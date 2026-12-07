/// Built-in motion finisher-bake chain presets and segment catalog.
/// Web-safe pure Dart: no dart IO imports.
library;

import '../dblur/dblur_preset.dart';
import '../smartblur/smartblur_preset.dart';
import 'finisher_bake_enums.dart';
import 'finisher_bake_exceptions.dart';
import 'finisher_bake_json.dart';

/// Built-in bake chain id: single mild smartblur (Phase 36 default).
const String motionBakeSmartblurMildId = 'motion_bake_smartblur_mild';

/// Built-in bake chain id: single strong smartblur.
const String motionBakeSmartblurStrongId = 'motion_bake_smartblur_strong';

/// Built-in bake chain id: single horizontal dblur.
const String motionBakeDblurHorizontalId = 'motion_bake_dblur_horizontal';

/// Built-in bake chain id: single vertical dblur.
const String motionBakeDblurVerticalId = 'motion_bake_dblur_vertical';

/// Built-in bake chain id: mild smartblur then horizontal dblur.
const String motionBakeMildThenHorizontalId =
    'motion_bake_mild_then_horizontal';

/// Built-in bake chain id: report-only (empty bake after skip).
///
/// Named distinctly from segment `report_only` so the bake preset catalog
/// can be imported alongside Smartblur/Dblur without colliding constants.
/// The wire id remains `report_only`.
const String motionFinisherBakeReportOnlyId = 'report_only';

/// Workbench / E2E default suggestion: single mild smartblur bake.
const String motionFinisherBakeDefaultPresetId = motionBakeSmartblurMildId;

/// Intermediate video pad prefix for multi-segment bake chains (`mf0`, …).
const String motionFinisherBakePadPrefix = 'mf';

/// Input pad written on applied bake graphs.
const String motionFinisherBakeInputPad = '0:v';

/// Output pad written on applied bake graphs.
const String motionFinisherBakeOutputPad = 'vout';

/// Locked single-segment export graph for [MotionFinisherBakePreset.smartblurMild].
const String motionBakeSmartblurMildExportGraph =
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';

/// Locked single-segment export graph for [MotionFinisherBakePreset.smartblurStrong].
const String motionBakeSmartblurStrongExportGraph =
    '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]';

/// Locked single-segment export graph for [MotionFinisherBakePreset.dblurHorizontal].
const String motionBakeDblurHorizontalExportGraph =
    '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]';

/// Locked single-segment export graph for [MotionFinisherBakePreset.dblurVertical].
const String motionBakeDblurVerticalExportGraph =
    '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]';

/// Locked multi-segment export graph for mild smartblur then horizontal dblur.
const String motionBakeMildThenHorizontalExportGraph =
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[mf0];'
    '[mf0]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]';

/// Segment ids resolved through [SmartblurPlanner].
const Set<String> motionFinisherBakeSmartblurSegmentIds = {
  smartblurMildId,
  smartblurStrongId,
};

/// Segment ids resolved through [DblurPlanner].
const Set<String> motionFinisherBakeDblurSegmentIds = {
  dblurHorizontalId,
  dblurDiagonalId,
  dblurVerticalId,
  dblurStrongId,
};

/// Segment id that is always skipped (empty contribution).
const String motionFinisherBakeSkipSegmentId = 'report_only';

/// Returns the in-package planner family for a known segment [id], or null
/// when the id is the shared `report_only` skip token.
///
/// Unknown ids throw [MotionFinisherBakeErrorCode.invalidBakeSpec] via
/// [resolveMotionFinisherBakeSegmentFamily] so the planner can emit an
/// empty graph instead of inventing a substitute filter.
MotionFinisherBakeSegmentFamily? tryResolveMotionFinisherBakeSegmentFamily(
  String id,
) {
  final trimmed = id.trim();
  if (trimmed.isEmpty) {
    throw const MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      'segment id must be a non-empty string',
    );
  }
  if (trimmed == motionFinisherBakeSkipSegmentId) {
    return null;
  }
  if (motionFinisherBakeSmartblurSegmentIds.contains(trimmed)) {
    return MotionFinisherBakeSegmentFamily.smartblur;
  }
  if (motionFinisherBakeDblurSegmentIds.contains(trimmed)) {
    return MotionFinisherBakeSegmentFamily.dblur;
  }
  throw MotionFinisherBakeException(
    MotionFinisherBakeErrorCode.invalidBakeSpec,
    'Unknown or forbidden motion finisher-bake segment id: $trimmed '
    '(social_fit and other frame-count-changing operators are not allowed)',
  );
}

/// Like [tryResolveMotionFinisherBakeSegmentFamily] but never returns null:
/// `report_only` is rejected as insufficient for an applied segment lookup.
MotionFinisherBakeSegmentFamily resolveMotionFinisherBakeSegmentFamily(
  String id,
) {
  final family = tryResolveMotionFinisherBakeSegmentFamily(id);
  if (family == null) {
    throw const MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.insufficientBakeSpec,
      'report_only is not an applied motion finisher-bake segment',
    );
  }
  return family;
}

/// Whether [id] is a documented skippable / applied motion bake segment.
bool isKnownMotionFinisherBakeSegmentId(String id) {
  final trimmed = id.trim();
  return trimmed == motionFinisherBakeSkipSegmentId ||
      motionFinisherBakeSmartblurSegmentIds.contains(trimmed) ||
      motionFinisherBakeDblurSegmentIds.contains(trimmed);
}

/// Immutable ordered bake-chain preset.
///
/// Built-in presets expose an ordered list of already-landed in-package
/// planner segment ids. The bake planner calls those planners and rewrites
/// pads; it never hand-writes a second `smartblur=` / `dblur=` semantic.
final class MotionFinisherBakePreset {
  /// Creates a preset after applying the documented guard-rails.
  factory MotionFinisherBakePreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required List<String> segmentPresetIds,
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final segments = <String>[
      for (final raw in segmentPresetIds) raw.trim(),
    ];
    for (final segment in segments) {
      if (segment.isEmpty) {
        throw const MotionFinisherBakeException(
          MotionFinisherBakeErrorCode.invalidField,
          'segmentPresetIds must not contain empty ids',
        );
      }
    }
    return MotionFinisherBakePreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      segmentPresetIds: List<String>.unmodifiable(segments),
      reportOnly: reportOnly,
    );
  }

  const MotionFinisherBakePreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.segmentPresetIds,
    required this.reportOnly,
  });

  /// Default single mild smartblur bake (bit-identical to Phase 35.01 mild).
  static const smartblurMild = MotionFinisherBakePreset._(
    id: motionBakeSmartblurMildId,
    nameEn: 'Motion Bake · Mild Soft Blur',
    nameZh: '动效烘焙 · 轻度保边柔化',
    segmentPresetIds: [smartblurMildId],
    reportOnly: false,
  );

  /// Single strong smartblur bake.
  static const smartblurStrong = MotionFinisherBakePreset._(
    id: motionBakeSmartblurStrongId,
    nameEn: 'Motion Bake · Strong Soft Blur',
    nameZh: '动效烘焙 · 强保边柔化',
    segmentPresetIds: [smartblurStrongId],
    reportOnly: false,
  );

  /// Single horizontal dblur bake.
  static const dblurHorizontal = MotionFinisherBakePreset._(
    id: motionBakeDblurHorizontalId,
    nameEn: 'Motion Bake · Horizontal Directional Blur',
    nameZh: '动效烘焙 · 水平方向模糊',
    segmentPresetIds: [dblurHorizontalId],
    reportOnly: false,
  );

  /// Single vertical dblur bake.
  static const dblurVertical = MotionFinisherBakePreset._(
    id: motionBakeDblurVerticalId,
    nameEn: 'Motion Bake · Vertical Directional Blur',
    nameZh: '动效烘焙 · 垂直方向模糊',
    segmentPresetIds: [dblurVerticalId],
    reportOnly: false,
  );

  /// Mild smartblur then horizontal dblur (pad-rewritten chain).
  static const mildThenHorizontal = MotionFinisherBakePreset._(
    id: motionBakeMildThenHorizontalId,
    nameEn: 'Motion Bake · Mild Soft Blur then Horizontal Dblur',
    nameZh: '动效烘焙 · 轻度柔化后水平方向模糊',
    segmentPresetIds: [smartblurMildId, dblurHorizontalId],
    reportOnly: false,
  );

  /// Report-only bake: every segment skipped → empty graph.
  static const reportOnlyPreset = MotionFinisherBakePreset._(
    id: motionFinisherBakeReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    segmentPresetIds: [motionFinisherBakeSkipSegmentId],
    reportOnly: true,
  );

  /// Built-in bake presets in documented order.
  static const builtInPresets = [
    smartblurMild,
    smartblurStrong,
    dblurHorizontal,
    dblurVertical,
    mildThenHorizontal,
    reportOnlyPreset,
  ];

  /// Looks up a built-in bake preset by [id].
  static MotionFinisherBakePreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.unknownPreset,
      'Unknown motion finisher-bake preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Ordered in-package planner segment ids to bake.
  final List<String> segmentPresetIds;

  /// When true the planner never emits a pixel-changing bake graph.
  final bool reportOnly;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'id': id,
        'nameEn': nameEn,
        'nameZh': nameZh,
        'reportOnly': reportOnly,
        'segmentPresetIds': segmentPresetIds,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON.
  factory MotionFinisherBakePreset.fromJson(
    Object? json, [
    String name = 'preset',
  ]) {
    final object = requireObject(json, name);
    final segments = requireList(
      requireField(object, 'segmentPresetIds'),
      '$name.segmentPresetIds',
    );
    return MotionFinisherBakePreset(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      segmentPresetIds: [
        for (var i = 0; i < segments.length; i++)
          requireNonEmptyString(segments[i], '$name.segmentPresetIds[$i]'),
      ],
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MotionFinisherBakePreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.reportOnly == reportOnly &&
      _listEquals(other.segmentPresetIds, segmentPresetIds);

  @override
  int get hashCode => Object.hash(
        id,
        nameEn,
        nameZh,
        reportOnly,
        Object.hashAll(segmentPresetIds),
      );
}

bool _listEquals(List<String> a, List<String> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
