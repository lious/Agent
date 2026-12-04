/// Built-in and custom deskew-rotate presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deskew_rotate_enums.dart';
import 'deskew_rotate_exceptions.dart';
import 'deskew_rotate_json.dart';

/// Built-in preset id for a 1° counterclockwise deskew.
const String deskewCcw1degId = 'deskew_ccw_1deg';

/// Built-in preset id for a 1° clockwise deskew (negative angle).
const String deskewCw1degId = 'deskew_cw_1deg';

/// Built-in preset id for a 2° counterclockwise deskew.
const String deskewCcw2degId = 'deskew_ccw_2deg';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from `deinterlace`'s `reportOnlyId`,
/// `bookend_fade`'s `bookendFadeReportOnlyId` and
/// `freeze_hold`'s `freezeHoldReportOnlyId` so every planner can be
/// imported from the package barrel without a collision. The wire
/// id remains `report_only`.
const String deskewRotateReportOnlyId = 'report_only';

/// Default 1° used by the 1° CCW / CW presets.
const double deskewRotateOneDegree = 1.0;

/// Default 2° used by [DeskewRotatePreset.deskewCcw2deg].
const double deskewRotateTwoDegrees = 2.0;

/// Inclusive lower bound of the small-angle deskew window, in degrees.
const double deskewRotateMinAngleDegrees = -15.0;

/// Inclusive upper bound of the small-angle deskew window, in degrees.
const double deskewRotateMaxAngleDegrees = 15.0;

/// Default FFmpeg `c=` fill token for cut corners.
const String deskewRotateDefaultFillColor = 'black';

/// Default FFmpeg `rotate` bilinear interpolation flag.
const bool deskewRotateDefaultBilinear = true;

/// Immutable deskew-rotate settings: angle in degrees, fill color and
/// bilinear interpolation.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [deskewCcw1deg] / `deskew_ccw_1deg`: +1° (counterclockwise)
/// - [deskewCw1deg] / `deskew_cw_1deg`: -1° (clockwise)
/// - [deskewCcw2deg] / `deskew_ccw_2deg`: +2° (counterclockwise)
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Angles are stored in degrees (the planner compiles them to the
/// locked `a=PI*<deg>/180` spelling). `NaN` / `Infinity` are rejected
/// and `-0.0` is folded to `0.0`. Web-safe: no `dart:io`.
final class DeskewRotatePreset {
  /// Creates a preset after applying the documented guard-rails.
  factory DeskewRotatePreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required double angleDegrees,
    String fillColor = deskewRotateDefaultFillColor,
    bool bilinear = deskewRotateDefaultBilinear,
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final angle = canonicalDouble(angleDegrees, 'angleDegrees');
    final color = requireFillColor(fillColor, 'fillColor');
    if (reportOnly && angle != 0.0) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'reportOnly presets must use a zero angle',
      );
    }
    return DeskewRotatePreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      angleDegrees: angle,
      fillColor: color,
      bilinear: bilinear,
      reportOnly: reportOnly,
    );
  }

  const DeskewRotatePreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.angleDegrees,
    required this.fillColor,
    required this.bilinear,
    required this.reportOnly,
  });

  /// Counterclockwise deskew of 1°.
  static const deskewCcw1deg = DeskewRotatePreset._(
    id: deskewCcw1degId,
    nameEn: 'Deskew CCW 1°',
    nameZh: '逆时针微调 1 度',
    angleDegrees: deskewRotateOneDegree,
    fillColor: deskewRotateDefaultFillColor,
    bilinear: deskewRotateDefaultBilinear,
    reportOnly: false,
  );

  /// Clockwise deskew of 1° (negative angle).
  static const deskewCw1deg = DeskewRotatePreset._(
    id: deskewCw1degId,
    nameEn: 'Deskew CW 1°',
    nameZh: '顺时针微调 1 度',
    angleDegrees: -deskewRotateOneDegree,
    fillColor: deskewRotateDefaultFillColor,
    bilinear: deskewRotateDefaultBilinear,
    reportOnly: false,
  );

  /// Counterclockwise deskew of 2°.
  static const deskewCcw2deg = DeskewRotatePreset._(
    id: deskewCcw2degId,
    nameEn: 'Deskew CCW 2°',
    nameZh: '逆时针微调 2 度',
    angleDegrees: deskewRotateTwoDegrees,
    fillColor: deskewRotateDefaultFillColor,
    bilinear: deskewRotateDefaultBilinear,
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = DeskewRotatePreset._(
    id: deskewRotateReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    angleDegrees: 0.0,
    fillColor: deskewRotateDefaultFillColor,
    bilinear: deskewRotateDefaultBilinear,
    reportOnly: true,
  );

  /// The four built-in presets, in documented order.
  static const builtInPresets = [
    deskewCcw1deg,
    deskewCw1deg,
    deskewCcw2deg,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static DeskewRotatePreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const DeskewRotateException(
        DeskewRotateErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw DeskewRotateException(
      DeskewRotateErrorCode.unknownPreset,
      'Unknown deskew-rotate preset: $trimmed',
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

  /// Default FFmpeg `c=` fill token for cut corners.
  final String fillColor;

  /// Default FFmpeg `bilinear` flag.
  final bool bilinear;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Derived rotation direction from the stored angle.
  DeskewRotateDirection get direction {
    if (reportOnly || angleDegrees == 0.0) {
      return DeskewRotateDirection.none;
    }
    if (angleDegrees > 0.0) {
      return DeskewRotateDirection.counterclockwise;
    }
    return DeskewRotateDirection.clockwise;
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
  factory DeskewRotatePreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return DeskewRotatePreset(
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
      bilinear: requireBool(
        requireField(object, 'bilinear'),
        '$name.bilinear',
      ),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeskewRotatePreset &&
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

/// Rejects an empty or filter-breaking FFmpeg color token.
String requireFillColor(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (trimmed.contains(',') ||
      trimmed.contains(';') ||
      trimmed.contains('[') ||
      trimmed.contains(']') ||
      trimmed.contains(':') ||
      trimmed.contains(' ') ||
      trimmed.contains('\\') ||
      trimmed.contains('\n') ||
      trimmed.contains('\r') ||
      trimmed.contains('\u0000')) {
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name must be a single FFmpeg color token without spaces or '
      'filter separators',
    );
  }
  return trimmed;
}
