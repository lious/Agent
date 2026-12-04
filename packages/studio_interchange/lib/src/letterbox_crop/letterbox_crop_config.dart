/// Built-in known-matte delivery-crop presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans delivery crops for caller-provided geometry
/// (or catalogued preset inset ratios × frame size). It does not run
/// `cropdetect` or invent black-bar detection boxes. It does not
/// replace `social_fit` (pad / blur fill), safe-zone geometry, or
/// auto-reframe windows.
///
/// Numeric default inset ratios are not given in
/// `docs/studio/plan/phase-26-capture-artifact-repair-and-delivery-crop-v1.md`;
/// the values below are chosen so the four catalogued grades stay
/// clearly distinguishable on a 16:9 plate while producing positive
/// even crop sizes on the 640×360 E2E plate.
library;

import 'letterbox_crop_json.dart';

/// Default top inset ratio for [LetterboxCropPreset.cinemaLetterboxUnwrap]
/// (12.5% of frame height each side → ~2.37:1 content on 16:9).
const double letterboxCropCinemaTopRatio = 0.125;

/// Default bottom inset ratio for cinema letterbox unwrap.
const double letterboxCropCinemaBottomRatio = 0.125;

/// Default left inset ratio for [LetterboxCropPreset.pillarboxUnwrap]
/// (12.5% of frame width each side).
const double letterboxCropPillarboxLeftRatio = 0.125;

/// Default right inset ratio for pillarbox unwrap.
const double letterboxCropPillarboxRightRatio = 0.125;

/// Default left inset ratio for [LetterboxCropPreset.squareMatteUnwrap]
/// on a 16:9 plate ((1 − 9/16) / 2 = 0.21875 → centered square).
const double letterboxCropSquareLeftRatio = 0.21875;

/// Default right inset ratio for square matte unwrap on 16:9.
const double letterboxCropSquareRightRatio = 0.21875;

/// Default top inset ratio for square matte unwrap (0 on landscape).
const double letterboxCropSquareTopRatio = 0.0;

/// Default bottom inset ratio for square matte unwrap (0 on landscape).
const double letterboxCropSquareBottomRatio = 0.0;

/// Default top inset ratio echoed by [LetterboxCropPreset.reportOnly].
const double letterboxCropReportTopRatio = letterboxCropCinemaTopRatio;

/// Default bottom inset ratio echoed by report_only.
const double letterboxCropReportBottomRatio = letterboxCropCinemaBottomRatio;

/// Catalogued known-matte delivery-crop grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 26.02 and the Phase 26 plan.
enum LetterboxCropPreset {
  /// Remove top/bottom cinema letterbox bars using caller insets or
  /// the catalogued 12.5% / 12.5% height ratios.
  cinemaLetterboxUnwrap(
    'cinema_letterbox_unwrap',
    'Cinema Letterbox Unwrap',
    '影院宽画幅去黑边',
  ),

  /// Remove left/right pillarbox bars using caller insets or the
  /// catalogued 12.5% / 12.5% width ratios.
  pillarboxUnwrap(
    'pillarbox_unwrap',
    'Pillarbox Unwrap',
    '左右衬边去黑边',
  ),

  /// Four-side (typically left/right on landscape) unwrap toward an
  /// approximate square content window.
  squareMatteUnwrap(
    'square_matte_unwrap',
    'Square Matte Unwrap',
    '方形内容去衬边',
  ),

  /// Echo clamped geometry and warnings only; empty filter graph.
  reportOnly(
    'report_only',
    'Report Only',
    '仅回显几何',
  );

  const LetterboxCropPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `cinema_letterbox_unwrap`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// All four catalogued presets, in declaration order.
  static const List<LetterboxCropPreset> catalog = <LetterboxCropPreset>[
    LetterboxCropPreset.cinemaLetterboxUnwrap,
    LetterboxCropPreset.pillarboxUnwrap,
    LetterboxCropPreset.squareMatteUnwrap,
    LetterboxCropPreset.reportOnly,
  ];

  /// Look up a catalogued preset by its stable [id].
  static LetterboxCropPreset fromId(String id) {
    for (final value in LetterboxCropPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown letterbox crop preset');
  }

  static LetterboxCropPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a delivery `crop` graph.
  bool get emitsCropGraph => this != LetterboxCropPreset.reportOnly;
}

/// Resolved, validated parameters for one [LetterboxCropPreset].
///
/// Default inset ratios are written into the plan after multiplying by
/// the request frame size (unless the caller supplied explicit insets
/// or a crop rectangle).
final class LetterboxCropConfig {
  factory LetterboxCropConfig({
    required LetterboxCropPreset preset,
    required double defaultTopRatio,
    required double defaultBottomRatio,
    required double defaultLeftRatio,
    required double defaultRightRatio,
    required bool ensureEvenEdges,
    required bool appendSetSar,
  }) {
    letterboxCropRequireNonNegative(defaultTopRatio, 'defaultTopRatio');
    letterboxCropRequireNonNegative(defaultBottomRatio, 'defaultBottomRatio');
    letterboxCropRequireNonNegative(defaultLeftRatio, 'defaultLeftRatio');
    letterboxCropRequireNonNegative(defaultRightRatio, 'defaultRightRatio');
    if (defaultTopRatio + defaultBottomRatio >= 1.0) {
      throw ArgumentError(
        'defaultTopRatio + defaultBottomRatio must be < 1.0',
      );
    }
    if (defaultLeftRatio + defaultRightRatio >= 1.0) {
      throw ArgumentError(
        'defaultLeftRatio + defaultRightRatio must be < 1.0',
      );
    }
    return LetterboxCropConfig._(
      preset: preset,
      defaultTopRatio: letterboxCropCanonicalDouble(
        defaultTopRatio,
        'defaultTopRatio',
      ),
      defaultBottomRatio: letterboxCropCanonicalDouble(
        defaultBottomRatio,
        'defaultBottomRatio',
      ),
      defaultLeftRatio: letterboxCropCanonicalDouble(
        defaultLeftRatio,
        'defaultLeftRatio',
      ),
      defaultRightRatio: letterboxCropCanonicalDouble(
        defaultRightRatio,
        'defaultRightRatio',
      ),
      ensureEvenEdges: ensureEvenEdges,
      appendSetSar: appendSetSar,
    );
  }

  const LetterboxCropConfig._({
    required this.preset,
    required this.defaultTopRatio,
    required this.defaultBottomRatio,
    required this.defaultLeftRatio,
    required this.defaultRightRatio,
    required this.ensureEvenEdges,
    required this.appendSetSar,
  });

  /// Catalogued defaults for [preset].
  factory LetterboxCropConfig.fromPreset(LetterboxCropPreset preset) {
    switch (preset) {
      case LetterboxCropPreset.cinemaLetterboxUnwrap:
        return LetterboxCropConfig(
          preset: preset,
          defaultTopRatio: letterboxCropCinemaTopRatio,
          defaultBottomRatio: letterboxCropCinemaBottomRatio,
          defaultLeftRatio: 0.0,
          defaultRightRatio: 0.0,
          ensureEvenEdges: true,
          appendSetSar: true,
        );
      case LetterboxCropPreset.pillarboxUnwrap:
        return LetterboxCropConfig(
          preset: preset,
          defaultTopRatio: 0.0,
          defaultBottomRatio: 0.0,
          defaultLeftRatio: letterboxCropPillarboxLeftRatio,
          defaultRightRatio: letterboxCropPillarboxRightRatio,
          ensureEvenEdges: true,
          appendSetSar: true,
        );
      case LetterboxCropPreset.squareMatteUnwrap:
        return LetterboxCropConfig(
          preset: preset,
          defaultTopRatio: letterboxCropSquareTopRatio,
          defaultBottomRatio: letterboxCropSquareBottomRatio,
          defaultLeftRatio: letterboxCropSquareLeftRatio,
          defaultRightRatio: letterboxCropSquareRightRatio,
          ensureEvenEdges: true,
          appendSetSar: true,
        );
      case LetterboxCropPreset.reportOnly:
        return LetterboxCropConfig(
          preset: preset,
          defaultTopRatio: letterboxCropReportTopRatio,
          defaultBottomRatio: letterboxCropReportBottomRatio,
          defaultLeftRatio: 0.0,
          defaultRightRatio: 0.0,
          ensureEvenEdges: true,
          appendSetSar: false,
        );
    }
  }

  factory LetterboxCropConfig.fromJson(Map<String, Object?> json) {
    return LetterboxCropConfig(
      preset: LetterboxCropPreset.fromJson(json['preset']),
      defaultTopRatio: letterboxCropRequireJsonFinite(json, 'defaultTopRatio'),
      defaultBottomRatio: letterboxCropRequireJsonFinite(
        json,
        'defaultBottomRatio',
      ),
      defaultLeftRatio: letterboxCropRequireJsonFinite(
        json,
        'defaultLeftRatio',
      ),
      defaultRightRatio: letterboxCropRequireJsonFinite(
        json,
        'defaultRightRatio',
      ),
      ensureEvenEdges: letterboxCropRequireJsonBool(json, 'ensureEvenEdges'),
      appendSetSar: letterboxCropRequireJsonBool(json, 'appendSetSar'),
    );
  }

  final LetterboxCropPreset preset;
  final double defaultTopRatio;
  final double defaultBottomRatio;
  final double defaultLeftRatio;
  final double defaultRightRatio;

  /// When true, crop width/height are forced to positive even integers.
  final bool ensureEvenEdges;

  /// When true and a crop graph is emitted, append `setsar=1`.
  final bool appendSetSar;

  Map<String, Object?> toJson() => <String, Object?>{
        'appendSetSar': appendSetSar,
        'defaultBottomRatio': defaultBottomRatio,
        'defaultLeftRatio': defaultLeftRatio,
        'defaultRightRatio': defaultRightRatio,
        'defaultTopRatio': defaultTopRatio,
        'ensureEvenEdges': ensureEvenEdges,
        'preset': preset.toJson(),
      };

  String toCanonicalJsonString() => letterboxCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is LetterboxCropConfig &&
      other.preset == preset &&
      other.defaultTopRatio == defaultTopRatio &&
      other.defaultBottomRatio == defaultBottomRatio &&
      other.defaultLeftRatio == defaultLeftRatio &&
      other.defaultRightRatio == defaultRightRatio &&
      other.ensureEvenEdges == ensureEvenEdges &&
      other.appendSetSar == appendSetSar;

  @override
  int get hashCode => Object.hash(
        preset,
        defaultTopRatio,
        defaultBottomRatio,
        defaultLeftRatio,
        defaultRightRatio,
        ensureEvenEdges,
        appendSetSar,
      );
}
