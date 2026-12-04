/// Built-in SDR colorspace-matrix presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'colorspace_matrix_codes.dart';
import 'colorspace_matrix_hash.dart';

/// Four catalogued colorspace-matrix targets for
/// [ColorspaceMatrixPlanner]. Identifiers are stable snake_case
/// strings matching the Increment 31.03 brief.
enum ColorspaceMatrixPresetId {
  matrix601525To709(
    'matrix_601_525_to_709',
    '601/170M 转 709',
    '601/170M to 709',
  ),
  matrix601625To709(
    'matrix_601_625_to_709',
    '601/625 转 709',
    '601/625 to 709',
  ),
  matrix709To601525(
    'matrix_709_to_601_525',
    '709 转 601/170M',
    '709 to 601/170M',
  ),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ColorspaceMatrixPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ColorspaceMatrixPresetId> catalog =
      <ColorspaceMatrixPresetId>[
        ColorspaceMatrixPresetId.matrix601525To709,
        ColorspaceMatrixPresetId.matrix601625To709,
        ColorspaceMatrixPresetId.matrix709To601525,
        ColorspaceMatrixPresetId.reportOnly,
      ];

  static ColorspaceMatrixPresetId fromId(String id) {
    return ColorspaceMatrixPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(colorspaceMatrixUnknownPreset, 'presetId'),
    );
  }
}

/// FFmpeg 7.1.5 `colorspace` `all` / `iall` tokens accepted as a
/// caller declaration or catalog contract. Graphs always emit these
/// long names; numeric aliases are never used.
enum ColorspaceMatrixToken {
  bt470m('bt470m'),
  bt470bg('bt470bg'),
  bt601625('bt601-6-625'),
  bt601525('bt601-6-525'),
  bt709('bt709'),
  smpte170m('smpte170m'),
  smpte240m('smpte240m'),
  bt2020('bt2020');

  const ColorspaceMatrixToken(this.id);

  /// Locked long name written into the filter graph or echoed on
  /// the plan.
  final String id;

  static ColorspaceMatrixToken fromId(
    String id, [
    String path = 'matrix',
  ]) {
    return ColorspaceMatrixToken.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(colorspaceMatrixInvalid, path),
    );
  }
}

/// FFmpeg 7.1.5 `colorspace` `range` / `irange` tokens. This
/// increment's apply presets keep `tv`. The aliases `mpeg` / `jpeg`
/// are not accepted so graphs stay on the locked `tv` / `pc` names.
enum ColorspaceRangeToken {
  tv('tv'),
  pc('pc');

  const ColorspaceRangeToken(this.id);

  /// Locked long name written into the filter graph or echoed on
  /// the plan.
  final String id;

  static ColorspaceRangeToken fromId(String id, [String path = 'range']) {
    return ColorspaceRangeToken.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(colorspaceMatrixInvalid, path),
    );
  }
}

/// A validated input/output matrix and range contract, plus whether
/// the preset is measurement-only.
final class ColorspaceMatrixPreset {
  ColorspaceMatrixPreset({
    required this.id,
    required this.inputMatrix,
    required this.outputMatrix,
    required this.inputRange,
    required this.outputRange,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'inputMatrix',
    'inputRange',
    'nameEn',
    'nameZh',
    'outputMatrix',
    'outputRange',
    'reportOnly',
  ];

  final ColorspaceMatrixPresetId id;

  /// Catalogued input matrix (`iall`). Null only on [reportOnlyPreset].
  final ColorspaceMatrixToken? inputMatrix;

  /// Catalogued output matrix (`all`). Null only on [reportOnlyPreset].
  final ColorspaceMatrixToken? outputMatrix;

  /// Catalogued input range (`irange`). Apply presets are `tv`.
  final ColorspaceRangeToken inputRange;

  /// Catalogued output range (`range`). Apply presets are `tv`.
  final ColorspaceRangeToken outputRange;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Locked apply graph for this catalog entry, or empty when
  /// [reportOnly] is true.
  String get lockedFilterGraph {
    if (reportOnly) return '';
    return compileColorspaceMatrixFilter(
      outputMatrix: outputMatrix!.id,
      inputMatrix: inputMatrix!.id,
      outputRange: outputRange.id,
      inputRange: inputRange.id,
    );
  }

  /// 601 / SMPTE 170M (525) → BT.709, TV range kept.
  static final matrix601525To709 = ColorspaceMatrixPreset(
    id: ColorspaceMatrixPresetId.matrix601525To709,
    inputMatrix: ColorspaceMatrixToken.smpte170m,
    outputMatrix: ColorspaceMatrixToken.bt709,
    inputRange: ColorspaceRangeToken.tv,
    outputRange: ColorspaceRangeToken.tv,
    reportOnly: false,
  );

  /// 601 / 625 → BT.709, TV range kept. `iall` is locked to
  /// `bt601-6-625`, not the equivalent `bt470bg`.
  static final matrix601625To709 = ColorspaceMatrixPreset(
    id: ColorspaceMatrixPresetId.matrix601625To709,
    inputMatrix: ColorspaceMatrixToken.bt601625,
    outputMatrix: ColorspaceMatrixToken.bt709,
    inputRange: ColorspaceRangeToken.tv,
    outputRange: ColorspaceRangeToken.tv,
    reportOnly: false,
  );

  /// BT.709 → 601 / SMPTE 170M (525), TV range kept.
  static final matrix709To601525 = ColorspaceMatrixPreset(
    id: ColorspaceMatrixPresetId.matrix709To601525,
    inputMatrix: ColorspaceMatrixToken.bt709,
    outputMatrix: ColorspaceMatrixToken.smpte170m,
    inputRange: ColorspaceRangeToken.tv,
    outputRange: ColorspaceRangeToken.tv,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// matrices are left unset so the planner echoes the caller
  /// declaration instead of inventing one.
  static final reportOnlyPreset = ColorspaceMatrixPreset(
    id: ColorspaceMatrixPresetId.reportOnly,
    inputMatrix: null,
    outputMatrix: null,
    inputRange: ColorspaceRangeToken.tv,
    outputRange: ColorspaceRangeToken.tv,
    reportOnly: true,
  );

  static final List<ColorspaceMatrixPreset> catalog = <ColorspaceMatrixPreset>[
    matrix601525To709,
    matrix601625To709,
    matrix709To601525,
    reportOnlyPreset,
  ];

  static ColorspaceMatrixPreset byId(ColorspaceMatrixPresetId id) {
    switch (id) {
      case ColorspaceMatrixPresetId.matrix601525To709:
        return matrix601525To709;
      case ColorspaceMatrixPresetId.matrix601625To709:
        return matrix601625To709;
      case ColorspaceMatrixPresetId.matrix709To601525:
        return matrix709To601525;
      case ColorspaceMatrixPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static ColorspaceMatrixPreset fromId(String id) =>
      byId(ColorspaceMatrixPresetId.fromId(id));

  void _validate() {
    if (reportOnly) {
      if (inputMatrix != null || outputMatrix != null) {
        throwInvalid(colorspaceMatrixInvalid, 'preset');
      }
      return;
    }
    if (inputMatrix == null) {
      throwInvalid(colorspaceMatrixInvalid, 'inputMatrix');
    }
    if (outputMatrix == null) {
      throwInvalid(colorspaceMatrixInvalid, 'outputMatrix');
    }
    if (inputRange != ColorspaceRangeToken.tv ||
        outputRange != ColorspaceRangeToken.tv) {
      throwInvalid(colorspaceMatrixInvalid, 'range');
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id.id,
    'inputMatrix': inputMatrix?.id,
    'inputRange': inputRange.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'outputMatrix': outputMatrix?.id,
    'outputRange': outputRange.id,
    'reportOnly': reportOnly,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorspaceMatrixCanonicalHash(toJson());

  factory ColorspaceMatrixPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(json['id'], 'id', code: colorspaceMatrixInvalid);
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(colorspaceMatrixInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: colorspaceMatrixInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: colorspaceMatrixInvalid,
    );
    final preset = ColorspaceMatrixPreset(
      id: ColorspaceMatrixPresetId.fromId(id),
      inputMatrix: _optionalToken(json['inputMatrix'], 'inputMatrix'),
      outputMatrix: _optionalToken(json['outputMatrix'], 'outputMatrix'),
      inputRange: ColorspaceRangeToken.fromId(
        requireNonEmptyString(
          json['inputRange'],
          'inputRange',
          code: colorspaceMatrixInvalid,
        ),
        'inputRange',
      ),
      outputRange: ColorspaceRangeToken.fromId(
        requireNonEmptyString(
          json['outputRange'],
          'outputRange',
          code: colorspaceMatrixInvalid,
        ),
        'outputRange',
      ),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(colorspaceMatrixInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(colorspaceMatrixInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is ColorspaceMatrixPreset &&
        other.id == id &&
        other.inputMatrix == inputMatrix &&
        other.outputMatrix == outputMatrix &&
        other.inputRange == inputRange &&
        other.outputRange == outputRange &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(
    id,
    inputMatrix,
    outputMatrix,
    inputRange,
    outputRange,
    reportOnly,
  );
}

ColorspaceMatrixToken? _optionalToken(Object? value, String path) {
  if (value == null) return null;
  return ColorspaceMatrixToken.fromId(
    requireNonEmptyString(value, path, code: colorspaceMatrixInvalid),
    path,
  );
}

/// Canonical FFmpeg 7.1.5 `colorspace` graph. Locked long-name key
/// order: `all`, `iall`, `range`, `irange`, `format`. Never emits
/// `enable=`, `space=`, `ispace=`, or a bare `colorspace`.
String compileColorspaceMatrixFilter({
  required String outputMatrix,
  required String inputMatrix,
  required String outputRange,
  required String inputRange,
}) {
  return 'colorspace='
      'all=$outputMatrix:'
      'iall=$inputMatrix:'
      'range=$outputRange:'
      'irange=$inputRange:'
      'format=$colorspaceMatrixOutputFormat';
}
