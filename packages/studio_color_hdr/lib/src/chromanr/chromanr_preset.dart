/// Built-in chromanr presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'chromanr_codes.dart';
import 'chromanr_hash.dart';

/// FFmpeg 7.1.5 `chromanr` `distance` tokens accepted by this
/// planner. Default is [manhattan].
enum ChromanrDistance {
  manhattan('manhattan'),
  euclidean('euclidean');

  const ChromanrDistance(this.id);

  /// Stable FFmpeg token.
  final String id;

  static ChromanrDistance fromId(String id) {
    return ChromanrDistance.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(chromanrInvalid, 'distance'),
    );
  }
}

/// Four catalogued chroma-denoise targets for [ChromanrPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 32.03 brief.
enum ChromanrPresetId {
  chromanrMild('chromanr_mild', '轻度色度降噪', 'Mild Chroma NR'),
  chromanrMedium('chromanr_medium', '中度色度降噪', 'Medium Chroma NR'),
  chromanrStrong('chromanr_strong', '强度色度降噪', 'Strong Chroma NR'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ChromanrPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ChromanrPresetId> catalog = <ChromanrPresetId>[
    ChromanrPresetId.chromanrMild,
    ChromanrPresetId.chromanrMedium,
    ChromanrPresetId.chromanrStrong,
    ChromanrPresetId.reportOnly,
  ];

  static ChromanrPresetId fromId(String id) {
    return ChromanrPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(chromanrUnknownPreset, 'presetId'),
    );
  }
}

/// A validated threshold / patch / step / distance contract, plus
/// whether the preset is measurement-only.
final class ChromanrPreset {
  ChromanrPreset({
    required this.id,
    required this.thres,
    required this.sizew,
    required this.sizeh,
    required this.stepw,
    required this.steph,
    required this.threy,
    required this.threu,
    required this.threv,
    required this.distance,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'distance',
    'id',
    'nameEn',
    'nameZh',
    'reportOnly',
    'sizeh',
    'sizew',
    'steph',
    'stepw',
    'thres',
    'threu',
    'threv',
    'threy',
  ];

  final ChromanrPresetId id;

  /// Catalogued FFmpeg `chromanr` `thres`. Higher is stronger.
  final double thres;

  /// Catalogued FFmpeg `chromanr` `sizew`.
  final int sizew;

  /// Catalogued FFmpeg `chromanr` `sizeh`.
  final int sizeh;

  /// Catalogued FFmpeg `chromanr` `stepw`.
  final int stepw;

  /// Catalogued FFmpeg `chromanr` `steph`.
  final int steph;

  /// Catalogued FFmpeg `chromanr` `threy`.
  final double threy;

  /// Catalogued FFmpeg `chromanr` `threu`.
  final double threu;

  /// Catalogued FFmpeg `chromanr` `threv`.
  final double threv;

  /// Catalogued FFmpeg `chromanr` `distance`.
  final ChromanrDistance distance;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Mild chroma NR: `thres=20` with the documented FFmpeg defaults
  /// for every other key.
  static final chromanrMild = ChromanrPreset(
    id: ChromanrPresetId.chromanrMild,
    thres: chromanrMildThreshold,
    sizew: chromanrDefaultPatchSize,
    sizeh: chromanrDefaultPatchSize,
    stepw: chromanrDefaultStep,
    steph: chromanrDefaultStep,
    threy: chromanrDefaultPlaneThreshold,
    threu: chromanrDefaultPlaneThreshold,
    threv: chromanrDefaultPlaneThreshold,
    distance: ChromanrDistance.manhattan,
    reportOnly: false,
  );

  /// Medium chroma NR: FFmpeg defaults, including `thres=30`.
  static final chromanrMedium = ChromanrPreset(
    id: ChromanrPresetId.chromanrMedium,
    thres: chromanrDefaultThreshold,
    sizew: chromanrDefaultPatchSize,
    sizeh: chromanrDefaultPatchSize,
    stepw: chromanrDefaultStep,
    steph: chromanrDefaultStep,
    threy: chromanrDefaultPlaneThreshold,
    threu: chromanrDefaultPlaneThreshold,
    threv: chromanrDefaultPlaneThreshold,
    distance: ChromanrDistance.manhattan,
    reportOnly: false,
  );

  /// Strong chroma NR: `thres=50` with the same default supporting
  /// keys. Higher `thres` is stronger chroma suppression.
  static final chromanrStrong = ChromanrPreset(
    id: ChromanrPresetId.chromanrStrong,
    thres: chromanrStrongThreshold,
    sizew: chromanrDefaultPatchSize,
    sizeh: chromanrDefaultPatchSize,
    stepw: chromanrDefaultStep,
    steph: chromanrDefaultStep,
    threy: chromanrDefaultPlaneThreshold,
    threu: chromanrDefaultPlaneThreshold,
    threv: chromanrDefaultPlaneThreshold,
    distance: ChromanrDistance.manhattan,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// thresholds mirror the FFmpeg defaults so JSON stays complete
  /// and the planner can echo threshold and size, but the graph is
  /// withheld.
  static final reportOnlyPreset = ChromanrPreset(
    id: ChromanrPresetId.reportOnly,
    thres: chromanrDefaultThreshold,
    sizew: chromanrDefaultPatchSize,
    sizeh: chromanrDefaultPatchSize,
    stepw: chromanrDefaultStep,
    steph: chromanrDefaultStep,
    threy: chromanrDefaultPlaneThreshold,
    threu: chromanrDefaultPlaneThreshold,
    threv: chromanrDefaultPlaneThreshold,
    distance: ChromanrDistance.manhattan,
    reportOnly: true,
  );

  static final List<ChromanrPreset> catalog = <ChromanrPreset>[
    chromanrMild,
    chromanrMedium,
    chromanrStrong,
    reportOnlyPreset,
  ];

  static ChromanrPreset byId(ChromanrPresetId id) {
    switch (id) {
      case ChromanrPresetId.chromanrMild:
        return chromanrMild;
      case ChromanrPresetId.chromanrMedium:
        return chromanrMedium;
      case ChromanrPresetId.chromanrStrong:
        return chromanrStrong;
      case ChromanrPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static ChromanrPreset fromId(String id) => byId(ChromanrPresetId.fromId(id));

  void _validate() {
    _requireCatalogThreshold('thres', thres);
    _requireCatalogThreshold('threy', threy);
    _requireCatalogThreshold('threu', threu);
    _requireCatalogThreshold('threv', threv);
    if (sizew < chromanrMinPatchSize || sizew > chromanrMaxPatchSize) {
      throwInvalid(chromanrInvalid, 'sizew');
    }
    if (sizeh < chromanrMinPatchSize || sizeh > chromanrMaxPatchSize) {
      throwInvalid(chromanrInvalid, 'sizeh');
    }
    if (stepw < chromanrMinStep || stepw > chromanrMaxStep) {
      throwInvalid(chromanrInvalid, 'stepw');
    }
    if (steph < chromanrMinStep || steph > chromanrMaxStep) {
      throwInvalid(chromanrInvalid, 'steph');
    }
  }

  void _requireCatalogThreshold(String path, double value) {
    requireFiniteNumber(value, path, code: chromanrInvalid);
    if (value < chromanrMinThreshold || value > chromanrMaxThreshold) {
      throwInvalid(chromanrInvalid, path);
    }
  }

  Map<String, dynamic> toJson() => {
    'distance': distance.id,
    'id': id.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
    'sizeh': sizeh,
    'sizew': sizew,
    'steph': steph,
    'stepw': stepw,
    'thres': thres,
    'threu': threu,
    'threv': threv,
    'threy': threy,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => chromanrCanonicalHash(toJson());

  factory ChromanrPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(json['id'], 'id', code: chromanrInvalid);
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(chromanrInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: chromanrInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: chromanrInvalid,
    );
    final preset = ChromanrPreset(
      id: ChromanrPresetId.fromId(id),
      thres: requireFinite(json['thres'], 'thres', code: chromanrInvalid),
      sizew: requireIntInRange(
        json['sizew'],
        'sizew',
        code: chromanrInvalid,
        min: chromanrMinPatchSize,
        max: chromanrMaxPatchSize,
      ),
      sizeh: requireIntInRange(
        json['sizeh'],
        'sizeh',
        code: chromanrInvalid,
        min: chromanrMinPatchSize,
        max: chromanrMaxPatchSize,
      ),
      stepw: requireIntInRange(
        json['stepw'],
        'stepw',
        code: chromanrInvalid,
        min: chromanrMinStep,
        max: chromanrMaxStep,
      ),
      steph: requireIntInRange(
        json['steph'],
        'steph',
        code: chromanrInvalid,
        min: chromanrMinStep,
        max: chromanrMaxStep,
      ),
      threy: requireFinite(json['threy'], 'threy', code: chromanrInvalid),
      threu: requireFinite(json['threu'], 'threu', code: chromanrInvalid),
      threv: requireFinite(json['threv'], 'threv', code: chromanrInvalid),
      distance: ChromanrDistance.fromId(
        requireNonEmptyString(
          json['distance'],
          'distance',
          code: chromanrInvalid,
        ),
      ),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(chromanrInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(chromanrInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is ChromanrPreset &&
        other.id == id &&
        other.thres == thres &&
        other.sizew == sizew &&
        other.sizeh == sizeh &&
        other.stepw == stepw &&
        other.steph == steph &&
        other.threy == threy &&
        other.threu == threu &&
        other.threv == threv &&
        other.distance == distance &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(
    id,
    thres,
    sizew,
    sizeh,
    stepw,
    steph,
    threy,
    threu,
    threv,
    distance,
    reportOnly,
  );
}
