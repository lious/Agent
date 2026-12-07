/// Built-in selective color-hold presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'colorhold_codes.dart';
import 'colorhold_hash.dart';

/// Three catalogued color-hold targets for [ColorholdPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 35.03 brief. The workbench default suggestion is
/// [colorholdRed].
enum ColorholdPresetId {
  colorholdRed('colorhold_red', '红色选色保留', 'Red Color Hold'),
  colorholdBlue('colorhold_blue', '蓝色选色保留', 'Blue Color Hold'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ColorholdPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ColorholdPresetId> catalog = <ColorholdPresetId>[
    ColorholdPresetId.colorholdRed,
    ColorholdPresetId.colorholdBlue,
    ColorholdPresetId.reportOnly,
  ];

  static ColorholdPresetId fromId(String id) {
    return ColorholdPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(colorholdUnknownPreset, 'presetId'),
    );
  }
}

/// A validated color / similarity / blend contract, plus whether
/// the preset is measurement-only.
final class ColorholdPreset {
  ColorholdPreset({
    required this.id,
    required this.color,
    required this.similarity,
    required this.blend,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'blend',
    'color',
    'id',
    'nameEn',
    'nameZh',
    'reportOnly',
    'similarity',
  ];

  final ColorholdPresetId id;

  /// Catalogued FFmpeg `colorhold` key color token.
  final String color;

  /// Catalogued FFmpeg `colorhold` `similarity` option.
  final double similarity;

  /// Catalogued FFmpeg `colorhold` `blend` option.
  final double blend;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Workbench default: `color=red`, `similarity=0.3`, `blend=0.0`.
  static final colorholdRed = ColorholdPreset(
    id: ColorholdPresetId.colorholdRed,
    color: colorholdRedColor,
    similarity: colorholdCatalogSimilarity,
    blend: colorholdCatalogBlend,
    reportOnly: false,
  );

  /// Blue key: `color=blue`, `similarity=0.3`, `blend=0.0`.
  static final colorholdBlue = ColorholdPreset(
    id: ColorholdPresetId.colorholdBlue,
    color: colorholdBlueColor,
    similarity: colorholdCatalogSimilarity,
    blend: colorholdCatalogBlend,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// values stay at the documented FFmpeg defaults (`color=black`,
  /// `similarity=0.01`, `blend=0`) so JSON stays complete and the
  /// planner can echo the declared color / similarity / blend and
  /// frame size, but the graph is withheld. A bare `colorhold` is
  /// not treated as report-only, and black/1/1 is not treated as
  /// an applied identity.
  static final reportOnlyPreset = ColorholdPreset(
    id: ColorholdPresetId.reportOnly,
    color: colorholdDefaultColor,
    similarity: colorholdDefaultSimilarity,
    blend: colorholdDefaultBlend,
    reportOnly: true,
  );

  static final List<ColorholdPreset> catalog = <ColorholdPreset>[
    colorholdRed,
    colorholdBlue,
    reportOnlyPreset,
  ];

  static ColorholdPreset byId(ColorholdPresetId id) {
    switch (id) {
      case ColorholdPresetId.colorholdRed:
        return colorholdRed;
      case ColorholdPresetId.colorholdBlue:
        return colorholdBlue;
      case ColorholdPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static ColorholdPreset fromId(String id) => byId(ColorholdPresetId.fromId(id));

  /// The workbench default suggestion.
  static ColorholdPreset get workbenchDefault => colorholdRed;

  void _validate() {
    if (color.isEmpty) {
      throwInvalid(colorholdInvalid, 'color');
    }
    if (!_isLegalColorToken(color)) {
      throwInvalid(colorholdInvalid, 'color');
    }
    if (!similarity.isFinite ||
        similarity <= colorholdMinSimilarityExclusive ||
        similarity > colorholdMaxSimilarity) {
      throwInvalid(colorholdInvalid, 'similarity');
    }
    if (!blend.isFinite ||
        blend < colorholdMinBlend ||
        blend > colorholdMaxBlend) {
      throwInvalid(colorholdInvalid, 'blend');
    }
    if (reportOnly &&
        (color != colorholdDefaultColor ||
            similarity != colorholdDefaultSimilarity ||
            blend != colorholdDefaultBlend)) {
      throwInvalid(colorholdInvalid, 'preset');
    }
    if (!reportOnly && color.isEmpty) {
      throwInvalid(colorholdInvalid, 'preset');
    }
  }

  Map<String, dynamic> toJson() => {
    'blend': blend,
    'color': color,
    'id': id.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
    'similarity': similarity,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorholdCanonicalHash(toJson());

  factory ColorholdPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(
      json['id'],
      'id',
      code: colorholdInvalid,
    );
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(colorholdInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: colorholdInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: colorholdInvalid,
    );
    final preset = ColorholdPreset(
      id: ColorholdPresetId.fromId(id),
      color: requireNonEmptyString(
        json['color'],
        'color',
        code: colorholdInvalid,
      ),
      similarity: requireFinite(
        json['similarity'],
        'similarity',
        code: colorholdInvalid,
      ),
      blend: requireFinite(json['blend'], 'blend', code: colorholdInvalid),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(colorholdInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(colorholdInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is ColorholdPreset &&
        other.id == id &&
        other.color == color &&
        other.similarity == similarity &&
        other.blend == blend &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(id, color, similarity, blend, reportOnly);
}

bool _isLegalColorToken(String color) {
  if (color.isEmpty) return false;
  // Reject tokens that would break the locked filter-graph grammar.
  for (var i = 0; i < color.length; i++) {
    final ch = color.codeUnitAt(i);
    if (ch == 0x3a /* : */ ||
        ch == 0x2c /* , */ ||
        ch == 0x5b /* [ */ ||
        ch == 0x5d /* ] */ ||
        ch == 0x3d /* = */ ||
        ch == 0x20 /* space */ ||
        ch == 0x09 /* tab */ ||
        ch == 0x0a ||
        ch == 0x0d) {
      return false;
    }
  }
  return true;
}
