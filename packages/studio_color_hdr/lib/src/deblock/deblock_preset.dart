/// Built-in deblock presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'deblock_codes.dart';
import 'deblock_hash.dart';

/// Four catalogued deblock targets for [DeblockPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 30.03 brief.
enum DeblockPresetId {
  subtleDeblock('subtle_deblock', '轻度去块', 'Subtle Deblock'),
  mediumDeblock('medium_deblock', '中度去块', 'Medium Deblock'),
  strongDeblock('strong_deblock', '强度去块', 'Strong Deblock'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const DeblockPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DeblockPresetId> catalog = <DeblockPresetId>[
    DeblockPresetId.subtleDeblock,
    DeblockPresetId.mediumDeblock,
    DeblockPresetId.strongDeblock,
    DeblockPresetId.reportOnly,
  ];

  static DeblockPresetId fromId(String id) {
    return DeblockPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(deblockUnknownPreset, 'presetId'),
    );
  }
}

/// FFmpeg 7.1.5 `deblock` `filter` values. Long names only; the
/// numeric aliases `0` / `1` are never emitted.
enum DeblockFilterType {
  weak('weak'),
  strong('strong');

  const DeblockFilterType(this.id);

  /// Locked long name written into the filter graph.
  final String id;

  static DeblockFilterType fromId(String id, [String path = 'filter']) {
    return DeblockFilterType.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(deblockInvalid, path),
    );
  }
}

/// A validated type / block / threshold / planes contract, plus
/// whether the preset is measurement-only.
final class DeblockPreset {
  DeblockPreset({
    required this.id,
    required this.filter,
    required this.block,
    required this.alpha,
    required this.beta,
    required this.gamma,
    required this.delta,
    required this.planes,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'alpha',
    'beta',
    'block',
    'delta',
    'filter',
    'gamma',
    'id',
    'nameEn',
    'nameZh',
    'planes',
    'reportOnly',
  ];

  final DeblockPresetId id;

  /// Catalogued FFmpeg `deblock` `filter` (`weak` or `strong`).
  final DeblockFilterType filter;

  /// Catalogued FFmpeg `deblock` `block`.
  final int block;

  /// Catalogued FFmpeg `deblock` `alpha`.
  final double alpha;

  /// Catalogued FFmpeg `deblock` `beta`.
  final double beta;

  /// Catalogued FFmpeg `deblock` `gamma`.
  final double gamma;

  /// Catalogued FFmpeg `deblock` `delta`.
  final double delta;

  /// Catalogued FFmpeg `deblock` `planes`.
  final int planes;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Subtle deblock: `filter=weak`, `block=8`, and the FFmpeg
  /// default thresholds `alpha=0.098`, `beta=gamma=delta=0.05`,
  /// `planes=15`.
  static final subtleDeblock = DeblockPreset(
    id: DeblockPresetId.subtleDeblock,
    filter: DeblockFilterType.weak,
    block: deblockDefaultBlock,
    alpha: deblockDefaultAlpha,
    beta: deblockDefaultBeta,
    gamma: deblockDefaultGamma,
    delta: deblockDefaultDelta,
    planes: deblockDefaultPlanes,
    reportOnly: false,
  );

  /// Medium deblock: `filter=strong`, `block=8`, and the FFmpeg
  /// default thresholds.
  static final mediumDeblock = DeblockPreset(
    id: DeblockPresetId.mediumDeblock,
    filter: DeblockFilterType.strong,
    block: deblockDefaultBlock,
    alpha: deblockDefaultAlpha,
    beta: deblockDefaultBeta,
    gamma: deblockDefaultGamma,
    delta: deblockDefaultDelta,
    planes: deblockDefaultPlanes,
    reportOnly: false,
  );

  /// Strong deblock: `filter=strong`, `block=8`, with slightly
  /// increased thresholds (`alpha=0.15`, `beta=gamma=delta=0.08`),
  /// still inside the verified `[0, 1]` window.
  static final strongDeblock = DeblockPreset(
    id: DeblockPresetId.strongDeblock,
    filter: DeblockFilterType.strong,
    block: deblockDefaultBlock,
    alpha: deblockStrongAlpha,
    beta: deblockStrongBeta,
    gamma: deblockStrongGamma,
    delta: deblockStrongDelta,
    planes: deblockDefaultPlanes,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// thresholds mirror the FFmpeg defaults so JSON stays complete,
  /// but the planner withholds the graph.
  static final reportOnlyPreset = DeblockPreset(
    id: DeblockPresetId.reportOnly,
    filter: DeblockFilterType.strong,
    block: deblockDefaultBlock,
    alpha: deblockDefaultAlpha,
    beta: deblockDefaultBeta,
    gamma: deblockDefaultGamma,
    delta: deblockDefaultDelta,
    planes: deblockDefaultPlanes,
    reportOnly: true,
  );

  static final List<DeblockPreset> catalog = <DeblockPreset>[
    subtleDeblock,
    mediumDeblock,
    strongDeblock,
    reportOnlyPreset,
  ];

  static DeblockPreset byId(DeblockPresetId id) {
    switch (id) {
      case DeblockPresetId.subtleDeblock:
        return subtleDeblock;
      case DeblockPresetId.mediumDeblock:
        return mediumDeblock;
      case DeblockPresetId.strongDeblock:
        return strongDeblock;
      case DeblockPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static DeblockPreset fromId(String id) => byId(DeblockPresetId.fromId(id));

  void _validate() {
    _requireCatalogThreshold('alpha', alpha);
    _requireCatalogThreshold('beta', beta);
    _requireCatalogThreshold('gamma', gamma);
    _requireCatalogThreshold('delta', delta);
    if (block < deblockMinBlock || block > deblockMaxBlock) {
      throwInvalid(deblockInvalid, 'block');
    }
    if (planes < deblockMinPlanes || planes > deblockMaxPlanes) {
      throwInvalid(deblockInvalid, 'planes');
    }
  }

  void _requireCatalogThreshold(String path, double value) {
    requireFiniteNumber(value, path, code: deblockInvalid);
    if (value < deblockMinThreshold || value > deblockMaxThreshold) {
      throwInvalid(deblockInvalid, path);
    }
  }

  Map<String, dynamic> toJson() => {
    'alpha': alpha,
    'beta': beta,
    'block': block,
    'delta': delta,
    'filter': filter.id,
    'gamma': gamma,
    'id': id.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'planes': planes,
    'reportOnly': reportOnly,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deblockCanonicalHash(toJson());

  factory DeblockPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(json['id'], 'id', code: deblockInvalid);
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(deblockInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: deblockInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: deblockInvalid,
    );
    final preset = DeblockPreset(
      id: DeblockPresetId.fromId(id),
      filter: DeblockFilterType.fromId(
        requireNonEmptyString(json['filter'], 'filter', code: deblockInvalid),
      ),
      block: requireIntInRange(
        json['block'],
        'block',
        code: deblockInvalid,
        min: deblockMinBlock,
        max: deblockMaxBlock,
      ),
      alpha: requireFinite(json['alpha'], 'alpha', code: deblockInvalid),
      beta: requireFinite(json['beta'], 'beta', code: deblockInvalid),
      gamma: requireFinite(json['gamma'], 'gamma', code: deblockInvalid),
      delta: requireFinite(json['delta'], 'delta', code: deblockInvalid),
      planes: requireIntInRange(
        json['planes'],
        'planes',
        code: deblockInvalid,
        min: deblockMinPlanes,
        max: deblockMaxPlanes,
      ),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(deblockInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(deblockInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is DeblockPreset &&
        other.id == id &&
        other.filter == filter &&
        other.block == block &&
        other.alpha == alpha &&
        other.beta == beta &&
        other.gamma == gamma &&
        other.delta == delta &&
        other.planes == planes &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(
    id,
    filter,
    block,
    alpha,
    beta,
    gamma,
    delta,
    planes,
    reportOnly,
  );
}
