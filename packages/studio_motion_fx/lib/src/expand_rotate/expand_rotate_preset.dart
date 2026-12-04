/// Built-in and custom expand-rotate presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'expand_rotate_enums.dart';
import 'expand_rotate_exceptions.dart';
import 'expand_rotate_json.dart';

/// Built-in preset id for a 30° counterclockwise expand-rotate.
const String expandCcw30degId = 'expand_ccw_30deg';

/// Built-in preset id for a 30° clockwise expand-rotate (negative angle).
const String expandCw30degId = 'expand_cw_30deg';

/// Built-in preset id for a 45° counterclockwise expand-rotate.
const String expandCcw45degId = 'expand_ccw_45deg';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from `deskew_rotate`'s `deskewRotateReportOnlyId`
/// so every planner can be imported from the package barrel without a
/// collision. The wire id remains `report_only`.
const String expandRotateReportOnlyId = 'report_only';

/// Default 30° used by the 30° CCW / CW presets.
const double expandRotateThirtyDegrees = 30.0;

/// Default 45° used by [ExpandRotatePreset.expandCcw45deg].
const double expandRotateFortyFiveDegrees = 45.0;

/// Exclusive lower bound of the accepted expand-rotate window, in
/// degrees. An absolute angle of 90° or more is rejected, not clamped.
const double expandRotateMinOpenAngleDegrees = -90.0;

/// Exclusive upper bound of the accepted expand-rotate window, in
/// degrees.
const double expandRotateMaxOpenAngleDegrees = 90.0;

/// Default FFmpeg `c=` fill token for the expanded corners.
const String expandRotateDefaultFillColor = 'black';

/// Default FFmpeg `rotate` bilinear interpolation flag.
const bool expandRotateDefaultBilinear = true;

/// Immutable expand-rotate settings: angle in degrees, fill color and
/// bilinear interpolation.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [expandCcw30deg] / `expand_ccw_30deg`: +30° (counterclockwise)
/// - [expandCw30deg] / `expand_cw_30deg`: -30° (clockwise)
/// - [expandCcw45deg] / `expand_ccw_45deg`: +45° (counterclockwise)
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Angles are stored in degrees (the planner compiles them to the
/// locked `a=PI*<ffmpeg_deg>/180` spelling). `NaN` / `Infinity` are
/// rejected and `-0.0` is folded to `0.0`. Web-safe: no `dart:io`.
final class ExpandRotatePreset {
  /// Creates a preset after applying the documented guard-rails.
  factory ExpandRotatePreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required double angleDegrees,
    String fillColor = expandRotateDefaultFillColor,
    bool bilinear = expandRotateDefaultBilinear,
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final angle = canonicalDouble(angleDegrees, 'angleDegrees');
    final color = requireExpandRotateFillColor(fillColor, 'fillColor');
    if (reportOnly && angle != 0.0) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'reportOnly presets must use a zero angle',
      );
    }
    return ExpandRotatePreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      angleDegrees: angle,
      fillColor: color,
      bilinear: bilinear,
      reportOnly: reportOnly,
    );
  }

  const ExpandRotatePreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.angleDegrees,
    required this.fillColor,
    required this.bilinear,
    required this.reportOnly,
  });

  /// Counterclockwise expand-rotate of 30°.
  static const expandCcw30deg = ExpandRotatePreset._(
    id: expandCcw30degId,
    nameEn: 'Expand CCW 30°',
    nameZh: '逆时针扩张旋转 30 度',
    angleDegrees: expandRotateThirtyDegrees,
    fillColor: expandRotateDefaultFillColor,
    bilinear: expandRotateDefaultBilinear,
    reportOnly: false,
  );

  /// Clockwise expand-rotate of 30° (negative angle).
  static const expandCw30deg = ExpandRotatePreset._(
    id: expandCw30degId,
    nameEn: 'Expand CW 30°',
    nameZh: '顺时针扩张旋转 30 度',
    angleDegrees: -expandRotateThirtyDegrees,
    fillColor: expandRotateDefaultFillColor,
    bilinear: expandRotateDefaultBilinear,
    reportOnly: false,
  );

  /// Counterclockwise expand-rotate of 45°.
  static const expandCcw45deg = ExpandRotatePreset._(
    id: expandCcw45degId,
    nameEn: 'Expand CCW 45°',
    nameZh: '逆时针扩张旋转 45 度',
    angleDegrees: expandRotateFortyFiveDegrees,
    fillColor: expandRotateDefaultFillColor,
    bilinear: expandRotateDefaultBilinear,
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = ExpandRotatePreset._(
    id: expandRotateReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    angleDegrees: 0.0,
    fillColor: expandRotateDefaultFillColor,
    bilinear: expandRotateDefaultBilinear,
    reportOnly: true,
  );

  /// The four built-in presets, in documented order.
  static const builtInPresets = [
    expandCcw30deg,
    expandCw30deg,
    expandCcw45deg,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static ExpandRotatePreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const ExpandRotateException(
        ExpandRotateErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw ExpandRotateException(
      ExpandRotateErrorCode.unknownPreset,
      'Unknown expand-rotate preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Default rotation angle in degrees (positive = counterclockwise).
  final double angleDegrees;

  /// Default FFmpeg `c=` fill token for the expanded corners.
  final String fillColor;

  /// Default FFmpeg `bilinear` flag.
  final bool bilinear;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Derived rotation direction from the stored angle.
  ExpandRotateDirection get direction {
    if (reportOnly || angleDegrees == 0.0) {
      return ExpandRotateDirection.none;
    }
    if (angleDegrees > 0.0) {
      return ExpandRotateDirection.counterclockwise;
    }
    return ExpandRotateDirection.clockwise;
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'angleDegrees': angleDegrees,
    'bilinear': bilinear,
    'fillColor': fillColor,
    'id': id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets.
  factory ExpandRotatePreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return ExpandRotatePreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      angleDegrees: requireFinite(
        requireField(object, 'angleDegrees'),
        '$name.angleDegrees',
      ),
      fillColor: requireNonEmptyString(
        requireField(object, 'fillColor'),
        '$name.fillColor',
      ),
      bilinear: requireBool(requireField(object, 'bilinear'), '$name.bilinear'),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ExpandRotatePreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.angleDegrees == angleDegrees &&
      other.fillColor == fillColor &&
      other.bilinear == bilinear &&
      other.reportOnly == reportOnly;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    angleDegrees,
    fillColor,
    bilinear,
    reportOnly,
  );
}
