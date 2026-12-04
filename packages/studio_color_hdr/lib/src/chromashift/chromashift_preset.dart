/// Built-in chromashift presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'chromashift_codes.dart';
import 'chromashift_hash.dart';

/// FFmpeg 7.1.5 `chromashift` `edge` tokens accepted by this
/// planner. Default is [smear]. Catalog presets lock [smear].
enum ChromashiftEdge {
  smear('smear'),
  wrap('wrap');

  const ChromashiftEdge(this.id);

  /// Stable FFmpeg token.
  final String id;

  static ChromashiftEdge fromId(String id) {
    return ChromashiftEdge.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(chromashiftInvalid, 'edge'),
    );
  }
}

/// Three catalogued chroma-shift targets for [ChromashiftPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 33.03 brief.
enum ChromashiftPresetId {
  chromaShiftMild('chroma_shift_mild', '轻度色度位移', 'Mild Chroma Shift'),
  chromaShiftStrong('chroma_shift_strong', '强度色度位移', 'Strong Chroma Shift'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ChromashiftPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ChromashiftPresetId> catalog = <ChromashiftPresetId>[
    ChromashiftPresetId.chromaShiftMild,
    ChromashiftPresetId.chromaShiftStrong,
    ChromashiftPresetId.reportOnly,
  ];

  static ChromashiftPresetId fromId(String id) {
    return ChromashiftPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(chromashiftUnknownPreset, 'presetId'),
    );
  }
}

/// A validated Cb/Cr displacement / edge contract, plus whether
/// the preset is measurement-only.
final class ChromashiftPreset {
  ChromashiftPreset({
    required this.id,
    required this.cbh,
    required this.cbv,
    required this.crh,
    required this.crv,
    required this.edge,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'cbh',
    'cbv',
    'crh',
    'crv',
    'edge',
    'id',
    'nameEn',
    'nameZh',
    'reportOnly',
  ];

  final ChromashiftPresetId id;

  /// Catalogued FFmpeg `chromashift` `cbh`.
  final int cbh;

  /// Catalogued FFmpeg `chromashift` `cbv`.
  final int cbv;

  /// Catalogued FFmpeg `chromashift` `crh`.
  final int crh;

  /// Catalogued FFmpeg `chromashift` `crv`.
  final int crv;

  /// Catalogued FFmpeg `chromashift` `edge`. Presets lock smear.
  final ChromashiftEdge edge;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Mild chroma shift: `cbh=2`, `crh=-2`, vertical zeros, smear.
  static final chromaShiftMild = ChromashiftPreset(
    id: ChromashiftPresetId.chromaShiftMild,
    cbh: chromashiftMildCbh,
    cbv: chromashiftDefaultShift,
    crh: chromashiftMildCrh,
    crv: chromashiftDefaultShift,
    edge: ChromashiftEdge.smear,
    reportOnly: false,
  );

  /// Strong chroma shift: `cbh=8`, `crh=-8`, vertical zeros,
  /// smear. Horizontal magnitude is four times mild.
  static final chromaShiftStrong = ChromashiftPreset(
    id: ChromashiftPresetId.chromaShiftStrong,
    cbh: chromashiftStrongCbh,
    cbv: chromashiftDefaultShift,
    crh: chromashiftStrongCrh,
    crv: chromashiftDefaultShift,
    edge: ChromashiftEdge.smear,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// displacements stay at the FFmpeg defaults (all zero, smear)
  /// so JSON stays complete and the planner can echo the four
  /// shifts, `edge` and frame size, but the graph is withheld.
  /// All-zero is not treated as an applied identity shift.
  static final reportOnlyPreset = ChromashiftPreset(
    id: ChromashiftPresetId.reportOnly,
    cbh: chromashiftDefaultShift,
    cbv: chromashiftDefaultShift,
    crh: chromashiftDefaultShift,
    crv: chromashiftDefaultShift,
    edge: ChromashiftEdge.smear,
    reportOnly: true,
  );

  static final List<ChromashiftPreset> catalog = <ChromashiftPreset>[
    chromaShiftMild,
    chromaShiftStrong,
    reportOnlyPreset,
  ];

  static ChromashiftPreset byId(ChromashiftPresetId id) {
    switch (id) {
      case ChromashiftPresetId.chromaShiftMild:
        return chromaShiftMild;
      case ChromashiftPresetId.chromaShiftStrong:
        return chromaShiftStrong;
      case ChromashiftPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static ChromashiftPreset fromId(String id) =>
      byId(ChromashiftPresetId.fromId(id));

  void _validate() {
    _requireCatalogShift('cbh', cbh);
    _requireCatalogShift('cbv', cbv);
    _requireCatalogShift('crh', crh);
    _requireCatalogShift('crv', crv);
    if (!reportOnly && edge != ChromashiftEdge.smear) {
      throwInvalid(chromashiftInvalid, 'edge');
    }
    if (reportOnly &&
        (cbh != chromashiftDefaultShift ||
            cbv != chromashiftDefaultShift ||
            crh != chromashiftDefaultShift ||
            crv != chromashiftDefaultShift ||
            edge != ChromashiftEdge.smear)) {
      throwInvalid(chromashiftInvalid, 'preset');
    }
    if (!reportOnly &&
        cbh == chromashiftDefaultShift &&
        cbv == chromashiftDefaultShift &&
        crh == chromashiftDefaultShift &&
        crv == chromashiftDefaultShift) {
      throwInvalid(chromashiftInvalid, 'preset');
    }
  }

  void _requireCatalogShift(String path, int value) {
    if (value < chromashiftMinShift || value > chromashiftMaxShift) {
      throwInvalid(chromashiftInvalid, path);
    }
  }

  Map<String, dynamic> toJson() => {
    'cbh': cbh,
    'cbv': cbv,
    'crh': crh,
    'crv': crv,
    'edge': edge.id,
    'id': id.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromashiftCanonicalHash(toJson());

  factory ChromashiftPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(
      json['id'],
      'id',
      code: chromashiftInvalid,
    );
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(chromashiftInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: chromashiftInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: chromashiftInvalid,
    );
    final preset = ChromashiftPreset(
      id: ChromashiftPresetId.fromId(id),
      cbh: requireIntInRange(
        json['cbh'],
        'cbh',
        code: chromashiftInvalid,
        min: chromashiftMinShift,
        max: chromashiftMaxShift,
      ),
      cbv: requireIntInRange(
        json['cbv'],
        'cbv',
        code: chromashiftInvalid,
        min: chromashiftMinShift,
        max: chromashiftMaxShift,
      ),
      crh: requireIntInRange(
        json['crh'],
        'crh',
        code: chromashiftInvalid,
        min: chromashiftMinShift,
        max: chromashiftMaxShift,
      ),
      crv: requireIntInRange(
        json['crv'],
        'crv',
        code: chromashiftInvalid,
        min: chromashiftMinShift,
        max: chromashiftMaxShift,
      ),
      edge: ChromashiftEdge.fromId(
        requireNonEmptyString(json['edge'], 'edge', code: chromashiftInvalid),
      ),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(chromashiftInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(chromashiftInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is ChromashiftPreset &&
        other.id == id &&
        other.cbh == cbh &&
        other.cbv == cbv &&
        other.crh == crh &&
        other.crv == crv &&
        other.edge == edge &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(id, cbh, cbv, crh, crv, edge, reportOnly);
}
