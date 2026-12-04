/// Built-in and custom keep-size directional blur presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dblur_exceptions.dart';
import 'dblur_json.dart';

/// Built-in preset id for a horizontal keep-size dblur (`angle=0`).
const String dblurHorizontalId = 'dblur_horizontal';

/// Built-in preset id for a diagonal keep-size dblur (`angle=45`).
const String dblurDiagonalId = 'dblur_diagonal';

/// Built-in preset id for a vertical keep-size dblur (`angle=90`).
const String dblurVerticalId = 'dblur_vertical';

/// Built-in preset id for a stronger diagonal keep-size dblur (`radius=12`).
const String dblurStrongId = 'dblur_strong';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from the other planners' `*ReportOnlyId`
/// constants so every planner can be imported from the package
/// barrel without a collision. The wire id remains `report_only`.
const String dblurReportOnlyId = 'report_only';

/// Workbench default suggestion: the horizontal apply preset.
const String dblurDefaultPresetId = dblurHorizontalId;

/// Locked `angle` for [DblurPreset.dblurHorizontal].
const double dblurHorizontalAngle = 0.0;

/// Locked `radius` for [DblurPreset.dblurHorizontal].
const double dblurHorizontalRadius = 5.0;

/// Locked `angle` for [DblurPreset.dblurDiagonal].
const double dblurDiagonalAngle = 45.0;

/// Locked `radius` for [DblurPreset.dblurDiagonal].
const double dblurDiagonalRadius = 5.0;

/// Locked `angle` for [DblurPreset.dblurVertical].
const double dblurVerticalAngle = 90.0;

/// Locked `radius` for [DblurPreset.dblurVertical].
const double dblurVerticalRadius = 5.0;

/// Locked `angle` for [DblurPreset.dblurStrong].
const double dblurStrongAngle = 45.0;

/// Locked `radius` for [DblurPreset.dblurStrong].
const double dblurStrongRadius = 12.0;

/// Inclusive lower bound for a declared `angle` in degrees.
const double dblurAngleMin = 0.0;

/// Inclusive upper bound for a declared `angle` in degrees.
const double dblurAngleMax = 360.0;

/// Inclusive lower bound for a declared `radius`.
const double dblurRadiusMin = 0.0;

/// Inclusive upper bound for a declared `radius`.
const double dblurRadiusMax = 8192.0;

/// Locked FFmpeg `planes` written on every applied graph.
const int dblurLockedPlanes = 15;

/// Input pad written on applied graphs.
const String dblurInputPad = '0:v';

/// Output pad written on applied graphs.
const String dblurOutputPad = 'vout';

/// Locked export graph for [DblurPreset.dblurHorizontal].
const String dblurHorizontalExportGraph =
    '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]';

/// Locked export graph for [DblurPreset.dblurDiagonal].
const String dblurDiagonalExportGraph =
    '[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout]';

/// Locked export graph for [DblurPreset.dblurVertical].
const String dblurVerticalExportGraph =
    '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]';

/// Locked export graph for [DblurPreset.dblurStrong].
const String dblurStrongExportGraph =
    '[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]';

/// Locked core expression for [DblurPreset.dblurHorizontal].
const String dblurHorizontalCore = 'dblur=angle=0:radius=5:planes=15';

/// Locked core expression for [DblurPreset.dblurDiagonal].
const String dblurDiagonalCore = 'dblur=angle=45:radius=5:planes=15';

/// Locked core expression for [DblurPreset.dblurVertical].
const String dblurVerticalCore = 'dblur=angle=90:radius=5:planes=15';

/// Locked core expression for [DblurPreset.dblurStrong].
const String dblurStrongCore = 'dblur=angle=45:radius=12:planes=15';

/// Formats an angle or radius for a locked filter-graph option.
///
/// Exact integers are written without a decimal (so `angle=0` and
/// `radius=5`). Values that are exact at two decimal places keep
/// both digits. Other finite values use up to six decimals with
/// trailing zeros stripped. `-0.0` is folded to `0`.
String formatDblurNumber(double value, [String name = 'dblur number']) {
  final finite = canonicalDouble(value, name);
  if (finite == finite.roundToDouble()) {
    return finite.toInt().toString();
  }
  final two = finite.toStringAsFixed(2);
  if (double.parse(two) == finite) {
    return two;
  }
  var text = finite.toStringAsFixed(6);
  while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Immutable keep-size directional blur settings: declared `angle` /
/// `radius` and whether this is a report-only preset.
///
/// Five built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [dblurHorizontal] / `dblur_horizontal`: locked horizontal graph
/// - [dblurDiagonal] / `dblur_diagonal`: locked diagonal graph
/// - [dblurVertical] / `dblur_vertical`: locked vertical graph
/// - [dblurStrong] / `dblur_strong`: locked stronger diagonal graph
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Out-of-range angle or radius are stored so the planner can return
/// `invalidDblurSpec` and an empty graph instead of clamping.
/// `NaN` / `Infinity` throw [ArgumentError] and `-0.0` is folded to
/// `0.0`. Web-safe: no `dart:io`.
final class DblurPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory DblurPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required double angle,
    required double radius,
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    return DblurPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      angle: canonicalDouble(angle, 'angle'),
      radius: canonicalDouble(radius, 'radius'),
      reportOnly: reportOnly,
    );
  }

  const DblurPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.angle,
    required this.radius,
    required this.reportOnly,
  });

  /// Horizontal keep-size dblur (`angle=0`, `radius=5`).
  static const dblurHorizontal = DblurPreset._(
    id: dblurHorizontalId,
    nameEn: 'Horizontal Directional Blur',
    nameZh: '水平方向模糊',
    angle: dblurHorizontalAngle,
    radius: dblurHorizontalRadius,
    reportOnly: false,
  );

  /// Diagonal keep-size dblur (`angle=45`, `radius=5`).
  static const dblurDiagonal = DblurPreset._(
    id: dblurDiagonalId,
    nameEn: 'Diagonal Directional Blur',
    nameZh: '对角方向模糊',
    angle: dblurDiagonalAngle,
    radius: dblurDiagonalRadius,
    reportOnly: false,
  );

  /// Vertical keep-size dblur (`angle=90`, `radius=5`).
  static const dblurVertical = DblurPreset._(
    id: dblurVerticalId,
    nameEn: 'Vertical Directional Blur',
    nameZh: '垂直方向模糊',
    angle: dblurVerticalAngle,
    radius: dblurVerticalRadius,
    reportOnly: false,
  );

  /// Stronger diagonal keep-size dblur (`angle=45`, `radius=12`).
  static const dblurStrong = DblurPreset._(
    id: dblurStrongId,
    nameEn: 'Strong Directional Blur',
    nameZh: '强方向模糊',
    angle: dblurStrongAngle,
    radius: dblurStrongRadius,
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = DblurPreset._(
    id: dblurReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    angle: 0.0,
    radius: 0.0,
    reportOnly: true,
  );

  /// The five built-in presets, in documented order.
  static const builtInPresets = [
    dblurHorizontal,
    dblurDiagonal,
    dblurVertical,
    dblurStrong,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static DblurPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw DblurException(
      DblurErrorCode.unknownPreset,
      'Unknown dblur preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Declared blur angle in degrees.
  final double angle;

  /// Declared blur radius.
  final double radius;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Whether [radius] is zero (after folding `-0.0`).
  bool get hasZeroRadius => radius == 0.0;

  /// Whether [angle] sits inside the closed interval [0, 360].
  bool get hasInRangeAngle => angle >= dblurAngleMin && angle <= dblurAngleMax;

  /// Whether [radius] sits inside the closed interval [0, 8192].
  bool get hasInRangeRadius =>
      radius >= dblurRadiusMin && radius <= dblurRadiusMax;

  /// Whether both [angle] and [radius] sit inside their closed intervals.
  bool get hasInRangeDeclaration => hasInRangeAngle && hasInRangeRadius;

  /// Canonical FFmpeg core expression for this preset (empty when
  /// [reportOnly] is true, the radius is missing or zero, or a
  /// value is out of range).
  String get filterExpression {
    if (reportOnly || hasZeroRadius || !hasInRangeDeclaration) {
      return '';
    }
    return compileDblurCore(angle: angle, radius: radius);
  }

  /// Canonical export graph for this preset, or empty.
  String get exportFilterGraph {
    if (id == dblurHorizontalId) {
      return dblurHorizontalExportGraph;
    }
    if (id == dblurDiagonalId) {
      return dblurDiagonalExportGraph;
    }
    if (id == dblurVerticalId) {
      return dblurVerticalExportGraph;
    }
    if (id == dblurStrongId) {
      return dblurStrongExportGraph;
    }
    if (reportOnly || hasZeroRadius || !hasInRangeDeclaration) {
      return '';
    }
    return compileDblurGraph(
      angle: angle,
      radius: radius,
      pixelFormat: 'yuv420p',
    );
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'angle': angle,
    'id': id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'radius': radius,
    'reportOnly': reportOnly,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets. Out-of-range
  /// `angle` / `radius` are preserved so the planner can emit
  /// `invalidDblurSpec` and an empty graph.
  factory DblurPreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return DblurPreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      angle: requireFinite(requireField(object, 'angle'), '$name.angle'),
      radius: requireFinite(requireField(object, 'radius'), '$name.radius'),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DblurPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.angle == angle &&
      other.radius == radius &&
      other.reportOnly == reportOnly;

  @override
  int get hashCode =>
      Object.hash(id, nameEn, nameZh, angle, radius, reportOnly);
}

/// Compiles the locked `dblur` core expression with all three keys.
///
/// Option order follows the filter help: `angle`, `radius`, `planes`.
/// `planes` is always written as [dblurLockedPlanes] (`15`).
String compileDblurCore({
  required double angle,
  required double radius,
  int planes = dblurLockedPlanes,
}) {
  return 'dblur=angle=${formatDblurNumber(angle, 'angle')}:'
      'radius=${formatDblurNumber(radius, 'radius')}:'
      'planes=$planes';
}

/// Compiles a labeled single-stream keep-size directional blur graph.
///
/// The graph always starts at `[0:v]` and ends at `[vout]`. It never
/// appends `gblur`, `avgblur`, `boxblur`, `tmix`, `mpdecimate`, or
/// `enable=`. All three `dblur` keys are always written.
String compileDblurGraph({
  required double angle,
  required double radius,
  required String pixelFormat,
  int planes = dblurLockedPlanes,
  bool selectPreviewFrame = false,
  int previewFrameIndex = 0,
}) {
  final format = pixelFormat.trim();
  if (format.isEmpty) {
    throw const DblurException(
      DblurErrorCode.invalidField,
      'pixelFormat must be a non-empty string',
    );
  }
  final parts = <String>[
    compileDblurCore(angle: angle, radius: radius, planes: planes),
    'format=$format',
    if (selectPreviewFrame) 'select=eq(n\\,$previewFrameIndex)',
  ];
  return '[$dblurInputPad]${parts.join(',')}[$dblurOutputPad]';
}
