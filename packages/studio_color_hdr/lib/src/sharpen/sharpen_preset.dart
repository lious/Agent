/// Built-in unsharp sharpen presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'sharpen_codes.dart';
import 'sharpen_hash.dart';

/// Four catalogued sharpen targets for [SharpenPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 28.03 brief.
enum SharpenPresetId {
  subtleLuma('subtle_luma', '轻度亮度锐化', 'Subtle Luma'),
  standardLuma('standard_luma', '标准亮度锐化', 'Standard Luma'),
  strongLuma('strong_luma', '较强亮度锐化', 'Strong Luma'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const SharpenPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<SharpenPresetId> catalog = <SharpenPresetId>[
    SharpenPresetId.subtleLuma,
    SharpenPresetId.standardLuma,
    SharpenPresetId.strongLuma,
    SharpenPresetId.reportOnly,
  ];

  static SharpenPresetId fromId(String id) {
    return SharpenPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(sharpenUnknownPreset, 'presetId'),
    );
  }
}

/// A validated unsharp matrix / amount contract, plus whether the
/// preset is measurement-only.
final class SharpenPreset {
  SharpenPreset({
    required this.id,
    required this.lumaMsizeX,
    required this.lumaMsizeY,
    required this.lumaAmount,
    required this.chromaMsizeX,
    required this.chromaMsizeY,
    required this.chromaAmount,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'chromaAmount',
    'chromaMsizeX',
    'chromaMsizeY',
    'id',
    'lumaAmount',
    'lumaMsizeX',
    'lumaMsizeY',
    'nameEn',
    'nameZh',
    'reportOnly',
  ];

  final SharpenPresetId id;

  /// Catalogued FFmpeg `unsharp` `lx`.
  final int lumaMsizeX;

  /// Catalogued FFmpeg `unsharp` `ly`.
  final int lumaMsizeY;

  /// Catalogued FFmpeg `unsharp` `la`.
  final double lumaAmount;

  /// Catalogued FFmpeg `unsharp` `cx`.
  final int chromaMsizeX;

  /// Catalogued FFmpeg `unsharp` `cy`.
  final int chromaMsizeY;

  /// Catalogued FFmpeg `unsharp` `ca`.
  final double chromaAmount;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Subtle luma sharpen: `lx=5:ly=5:la=0.5:ca=0`.
  static final subtleLuma = SharpenPreset(
    id: SharpenPresetId.subtleLuma,
    lumaMsizeX: sharpenDefaultMatrixSize,
    lumaMsizeY: sharpenDefaultMatrixSize,
    lumaAmount: sharpenSubtleLumaAmount,
    chromaMsizeX: sharpenDefaultMatrixSize,
    chromaMsizeY: sharpenDefaultMatrixSize,
    chromaAmount: sharpenDefaultChromaAmount,
    reportOnly: false,
  );

  /// Standard luma sharpen: `lx=5:ly=5:la=1.0:ca=0`.
  static final standardLuma = SharpenPreset(
    id: SharpenPresetId.standardLuma,
    lumaMsizeX: sharpenDefaultMatrixSize,
    lumaMsizeY: sharpenDefaultMatrixSize,
    lumaAmount: sharpenStandardLumaAmount,
    chromaMsizeX: sharpenDefaultMatrixSize,
    chromaMsizeY: sharpenDefaultMatrixSize,
    chromaAmount: sharpenDefaultChromaAmount,
    reportOnly: false,
  );

  /// Strong luma sharpen: `lx=5:ly=5:la=1.5:ca=0`, still legal.
  static final strongLuma = SharpenPreset(
    id: SharpenPresetId.strongLuma,
    lumaMsizeX: sharpenDefaultMatrixSize,
    lumaMsizeY: sharpenDefaultMatrixSize,
    lumaAmount: sharpenStrongLumaAmount,
    chromaMsizeX: sharpenDefaultMatrixSize,
    chromaMsizeY: sharpenDefaultMatrixSize,
    chromaAmount: sharpenDefaultChromaAmount,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// matrix / amount mirror the FFmpeg defaults so JSON stays
  /// complete, but the planner withholds the graph.
  static final reportOnlyPreset = SharpenPreset(
    id: SharpenPresetId.reportOnly,
    lumaMsizeX: sharpenDefaultMatrixSize,
    lumaMsizeY: sharpenDefaultMatrixSize,
    lumaAmount: sharpenStandardLumaAmount,
    chromaMsizeX: sharpenDefaultMatrixSize,
    chromaMsizeY: sharpenDefaultMatrixSize,
    chromaAmount: sharpenDefaultChromaAmount,
    reportOnly: true,
  );

  static final List<SharpenPreset> catalog = <SharpenPreset>[
    subtleLuma,
    standardLuma,
    strongLuma,
    reportOnlyPreset,
  ];

  static SharpenPreset byId(SharpenPresetId id) {
    switch (id) {
      case SharpenPresetId.subtleLuma:
        return subtleLuma;
      case SharpenPresetId.standardLuma:
        return standardLuma;
      case SharpenPresetId.strongLuma:
        return strongLuma;
      case SharpenPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static SharpenPreset fromId(String id) => byId(SharpenPresetId.fromId(id));

  void _validate() {
    _requireCatalogMatrix('lumaMsizeX', lumaMsizeX);
    _requireCatalogMatrix('lumaMsizeY', lumaMsizeY);
    _requireCatalogMatrix('chromaMsizeX', chromaMsizeX);
    _requireCatalogMatrix('chromaMsizeY', chromaMsizeY);
    if ((lumaMsizeX ~/ 2) + (lumaMsizeY ~/ 2) > sharpenMaxMatrixHalfSpan) {
      throwInvalid(sharpenInvalid, 'lumaMatrix');
    }
    if ((chromaMsizeX ~/ 2) + (chromaMsizeY ~/ 2) > sharpenMaxMatrixHalfSpan) {
      throwInvalid(sharpenInvalid, 'chromaMatrix');
    }
    requireFiniteNumber(lumaAmount, 'lumaAmount', code: sharpenInvalid);
    if (lumaAmount < sharpenMinAmount || lumaAmount > sharpenMaxAmount) {
      throwInvalid(sharpenInvalid, 'lumaAmount');
    }
    requireFiniteNumber(chromaAmount, 'chromaAmount', code: sharpenInvalid);
    if (chromaAmount < sharpenMinAmount || chromaAmount > sharpenMaxAmount) {
      throwInvalid(sharpenInvalid, 'chromaAmount');
    }
  }

  void _requireCatalogMatrix(String path, int size) {
    if (size < sharpenMinMatrixSize ||
        size > sharpenMaxMatrixSize ||
        size.isEven) {
      throwInvalid(sharpenInvalid, path);
    }
  }

  Map<String, dynamic> toJson() => {
    'chromaAmount': chromaAmount,
    'chromaMsizeX': chromaMsizeX,
    'chromaMsizeY': chromaMsizeY,
    'id': id.id,
    'lumaAmount': lumaAmount,
    'lumaMsizeX': lumaMsizeX,
    'lumaMsizeY': lumaMsizeY,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => sharpenCanonicalHash(toJson());

  factory SharpenPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(json['id'], 'id', code: sharpenInvalid);
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(sharpenInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: sharpenInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: sharpenInvalid,
    );
    final preset = SharpenPreset(
      id: SharpenPresetId.fromId(id),
      lumaMsizeX: requireIntInRange(
        json['lumaMsizeX'],
        'lumaMsizeX',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      lumaMsizeY: requireIntInRange(
        json['lumaMsizeY'],
        'lumaMsizeY',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      lumaAmount: requireFinite(
        json['lumaAmount'],
        'lumaAmount',
        code: sharpenInvalid,
      ),
      chromaMsizeX: requireIntInRange(
        json['chromaMsizeX'],
        'chromaMsizeX',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      chromaMsizeY: requireIntInRange(
        json['chromaMsizeY'],
        'chromaMsizeY',
        code: sharpenInvalid,
        min: sharpenMinMatrixSize,
        max: sharpenMaxMatrixSize,
      ),
      chromaAmount: requireFinite(
        json['chromaAmount'],
        'chromaAmount',
        code: sharpenInvalid,
      ),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(sharpenInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(sharpenInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is SharpenPreset &&
        other.id == id &&
        other.lumaMsizeX == lumaMsizeX &&
        other.lumaMsizeY == lumaMsizeY &&
        other.lumaAmount == lumaAmount &&
        other.chromaMsizeX == chromaMsizeX &&
        other.chromaMsizeY == chromaMsizeY &&
        other.chromaAmount == chromaAmount &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(
    id,
    lumaMsizeX,
    lumaMsizeY,
    lumaAmount,
    chromaMsizeX,
    chromaMsizeY,
    chromaAmount,
    reportOnly,
  );
}
