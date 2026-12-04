/// Built-in deband presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'deband_codes.dart';
import 'deband_hash.dart';

/// Four catalogued deband targets for [DebandPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 29.03 brief.
enum DebandPresetId {
  subtleDeband('subtle_deband', '轻度去带', 'Subtle Deband'),
  mediumDeband('medium_deband', '中度去带', 'Medium Deband'),
  strongDeband('strong_deband', '强度去带', 'Strong Deband'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const DebandPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DebandPresetId> catalog = <DebandPresetId>[
    DebandPresetId.subtleDeband,
    DebandPresetId.mediumDeband,
    DebandPresetId.strongDeband,
    DebandPresetId.reportOnly,
  ];

  static DebandPresetId fromId(String id) {
    return DebandPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(debandUnknownPreset, 'presetId'),
    );
  }
}

/// A validated plane-threshold / range / blur / coupling contract,
/// plus whether the preset is measurement-only.
final class DebandPreset {
  DebandPreset({
    required this.id,
    required this.planeThr1,
    required this.planeThr2,
    required this.planeThr3,
    required this.planeThr4,
    required this.range,
    required this.blur,
    required this.coupling,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'blur',
    'coupling',
    'id',
    'nameEn',
    'nameZh',
    'planeThr1',
    'planeThr2',
    'planeThr3',
    'planeThr4',
    'range',
    'reportOnly',
  ];

  final DebandPresetId id;

  /// Catalogued FFmpeg `deband` `1thr`.
  final double planeThr1;

  /// Catalogued FFmpeg `deband` `2thr`.
  final double planeThr2;

  /// Catalogued FFmpeg `deband` `3thr`.
  final double planeThr3;

  /// Catalogued FFmpeg `deband` `4thr`.
  final double planeThr4;

  /// Catalogued FFmpeg `deband` `range`.
  final int range;

  /// Catalogued FFmpeg `deband` `blur`.
  final bool blur;

  /// Catalogued FFmpeg `deband` `coupling`.
  final bool coupling;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Subtle deband: FFmpeg defaults `1thr`–`4thr=0.02`, `range=16`,
  /// `blur=1`, `coupling=0`.
  static final subtleDeband = DebandPreset(
    id: DebandPresetId.subtleDeband,
    planeThr1: debandDefaultThreshold,
    planeThr2: debandDefaultThreshold,
    planeThr3: debandDefaultThreshold,
    planeThr4: debandDefaultThreshold,
    range: debandDefaultRange,
    blur: debandDefaultBlur,
    coupling: debandDefaultCoupling,
    reportOnly: false,
  );

  /// Medium deband: slightly higher threshold and range, still legal.
  static final mediumDeband = DebandPreset(
    id: DebandPresetId.mediumDeband,
    planeThr1: debandMediumThreshold,
    planeThr2: debandMediumThreshold,
    planeThr3: debandMediumThreshold,
    planeThr4: debandMediumThreshold,
    range: debandMediumRange,
    blur: debandDefaultBlur,
    coupling: debandDefaultCoupling,
    reportOnly: false,
  );

  /// Strong deband: higher threshold and range, still inside the
  /// verified FFmpeg 7.1.5 window and short of smearing hard steps.
  static final strongDeband = DebandPreset(
    id: DebandPresetId.strongDeband,
    planeThr1: debandStrongThreshold,
    planeThr2: debandStrongThreshold,
    planeThr3: debandStrongThreshold,
    planeThr4: debandStrongThreshold,
    range: debandStrongRange,
    blur: debandDefaultBlur,
    coupling: debandDefaultCoupling,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// thresholds mirror the FFmpeg defaults so JSON stays complete,
  /// but the planner withholds the graph.
  static final reportOnlyPreset = DebandPreset(
    id: DebandPresetId.reportOnly,
    planeThr1: debandDefaultThreshold,
    planeThr2: debandDefaultThreshold,
    planeThr3: debandDefaultThreshold,
    planeThr4: debandDefaultThreshold,
    range: debandDefaultRange,
    blur: debandDefaultBlur,
    coupling: debandDefaultCoupling,
    reportOnly: true,
  );

  static final List<DebandPreset> catalog = <DebandPreset>[
    subtleDeband,
    mediumDeband,
    strongDeband,
    reportOnlyPreset,
  ];

  static DebandPreset byId(DebandPresetId id) {
    switch (id) {
      case DebandPresetId.subtleDeband:
        return subtleDeband;
      case DebandPresetId.mediumDeband:
        return mediumDeband;
      case DebandPresetId.strongDeband:
        return strongDeband;
      case DebandPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static DebandPreset fromId(String id) => byId(DebandPresetId.fromId(id));

  void _validate() {
    _requireCatalogThreshold('planeThr1', planeThr1);
    _requireCatalogThreshold('planeThr2', planeThr2);
    _requireCatalogThreshold('planeThr3', planeThr3);
    _requireCatalogThreshold('planeThr4', planeThr4);
    if (range < debandMinRange || range > debandMaxRange) {
      throwInvalid(debandInvalid, 'range');
    }
  }

  void _requireCatalogThreshold(String path, double value) {
    requireFiniteNumber(value, path, code: debandInvalid);
    if (value < debandMinThreshold || value > debandMaxThreshold) {
      throwInvalid(debandInvalid, path);
    }
  }

  Map<String, dynamic> toJson() => {
    'blur': blur,
    'coupling': coupling,
    'id': id.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'planeThr1': planeThr1,
    'planeThr2': planeThr2,
    'planeThr3': planeThr3,
    'planeThr4': planeThr4,
    'range': range,
    'reportOnly': reportOnly,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => debandCanonicalHash(toJson());

  factory DebandPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(json['id'], 'id', code: debandInvalid);
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(debandInvalid, 'reportOnly');
    }
    final blur = json['blur'];
    if (blur is! bool) {
      throwInvalid(debandInvalid, 'blur');
    }
    final coupling = json['coupling'];
    if (coupling is! bool) {
      throwInvalid(debandInvalid, 'coupling');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: debandInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: debandInvalid,
    );
    final preset = DebandPreset(
      id: DebandPresetId.fromId(id),
      planeThr1: requireFinite(
        json['planeThr1'],
        'planeThr1',
        code: debandInvalid,
      ),
      planeThr2: requireFinite(
        json['planeThr2'],
        'planeThr2',
        code: debandInvalid,
      ),
      planeThr3: requireFinite(
        json['planeThr3'],
        'planeThr3',
        code: debandInvalid,
      ),
      planeThr4: requireFinite(
        json['planeThr4'],
        'planeThr4',
        code: debandInvalid,
      ),
      range: requireIntInRange(
        json['range'],
        'range',
        code: debandInvalid,
        min: debandMinRange,
        max: debandMaxRange,
      ),
      blur: blur,
      coupling: coupling,
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(debandInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(debandInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is DebandPreset &&
        other.id == id &&
        other.planeThr1 == planeThr1 &&
        other.planeThr2 == planeThr2 &&
        other.planeThr3 == planeThr3 &&
        other.planeThr4 == planeThr4 &&
        other.range == range &&
        other.blur == blur &&
        other.coupling == coupling &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(
    id,
    planeThr1,
    planeThr2,
    planeThr3,
    planeThr4,
    range,
    blur,
    coupling,
    reportOnly,
  );
}
