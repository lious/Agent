/// Built-in exposure-compensation presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'exposure_codes.dart';
import 'exposure_hash.dart';

/// Four catalogued exposure-compensation targets for
/// [ExposurePlanner]. Identifiers are stable snake_case strings
/// matching the Increment 34.03 brief. The workbench default
/// suggestion is [exposurePlusHalf].
enum ExposurePresetId {
  exposurePlusHalf('exposure_plus_half', '半挡过曝', 'Plus Half-Stop Exposure'),
  exposurePlusOne('exposure_plus_1', '一挡过曝', 'Plus One-Stop Exposure'),
  exposureMinusOne('exposure_minus_1', '一挡欠曝', 'Minus One-Stop Exposure'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ExposurePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ExposurePresetId> catalog = <ExposurePresetId>[
    ExposurePresetId.exposurePlusHalf,
    ExposurePresetId.exposurePlusOne,
    ExposurePresetId.exposureMinusOne,
    ExposurePresetId.reportOnly,
  ];

  static ExposurePresetId fromId(String id) {
    return ExposurePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(exposureUnknownPreset, 'presetId'),
    );
  }
}

/// A validated exposure / black contract, plus whether the preset
/// is measurement-only.
final class ExposurePreset {
  ExposurePreset({
    required this.id,
    required this.exposure,
    required this.black,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'black',
    'exposure',
    'id',
    'nameEn',
    'nameZh',
    'reportOnly',
  ];

  final ExposurePresetId id;

  /// Catalogued FFmpeg `exposure` `exposure` option (EV).
  final double exposure;

  /// Catalogued FFmpeg `exposure` `black` option.
  final double black;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Workbench default: `exposure=0.5`, `black=0`.
  static final exposurePlusHalf = ExposurePreset(
    id: ExposurePresetId.exposurePlusHalf,
    exposure: exposurePlusHalfValue,
    black: exposureDefaultBlack,
    reportOnly: false,
  );

  /// Plus one stop: `exposure=1`, `black=0`.
  static final exposurePlusOne = ExposurePreset(
    id: ExposurePresetId.exposurePlusOne,
    exposure: exposurePlusOneValue,
    black: exposureDefaultBlack,
    reportOnly: false,
  );

  /// Minus one stop: `exposure=-1`, `black=0`.
  static final exposureMinusOne = ExposurePreset(
    id: ExposurePresetId.exposureMinusOne,
    exposure: exposureMinusOneValue,
    black: exposureDefaultBlack,
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels. Catalog
  /// values stay at the documented defaults (`exposure=0`,
  /// `black=0`) so JSON stays complete and the planner can echo
  /// the declared exposure / black and frame size, but the graph
  /// is withheld. Double-zero is not treated as an applied
  /// identity compensation.
  static final reportOnlyPreset = ExposurePreset(
    id: ExposurePresetId.reportOnly,
    exposure: exposureDefaultExposure,
    black: exposureDefaultBlack,
    reportOnly: true,
  );

  static final List<ExposurePreset> catalog = <ExposurePreset>[
    exposurePlusHalf,
    exposurePlusOne,
    exposureMinusOne,
    reportOnlyPreset,
  ];

  static ExposurePreset byId(ExposurePresetId id) {
    switch (id) {
      case ExposurePresetId.exposurePlusHalf:
        return exposurePlusHalf;
      case ExposurePresetId.exposurePlusOne:
        return exposurePlusOne;
      case ExposurePresetId.exposureMinusOne:
        return exposureMinusOne;
      case ExposurePresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static ExposurePreset fromId(String id) => byId(ExposurePresetId.fromId(id));

  /// The workbench default suggestion.
  static ExposurePreset get workbenchDefault => exposurePlusHalf;

  void _validate() {
    if (!exposure.isFinite ||
        exposure < exposureMinExposure ||
        exposure > exposureMaxExposure) {
      throwInvalid(exposureInvalid, 'exposure');
    }
    if (!black.isFinite ||
        black < exposureMinBlack ||
        black > exposureMaxBlack) {
      throwInvalid(exposureInvalid, 'black');
    }
    if (reportOnly &&
        (exposure != exposureDefaultExposure ||
            black != exposureDefaultBlack)) {
      throwInvalid(exposureInvalid, 'preset');
    }
    if (!reportOnly &&
        exposure == exposureDefaultExposure &&
        black == exposureDefaultBlack) {
      throwInvalid(exposureInvalid, 'preset');
    }
  }

  Map<String, dynamic> toJson() => {
    'black': black,
    'exposure': exposure,
    'id': id.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => exposureCanonicalHash(toJson());

  factory ExposurePreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(
      json['id'],
      'id',
      code: exposureInvalid,
    );
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(exposureInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: exposureInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: exposureInvalid,
    );
    final preset = ExposurePreset(
      id: ExposurePresetId.fromId(id),
      exposure: requireFinite(
        json['exposure'],
        'exposure',
        code: exposureInvalid,
      ),
      black: requireFinite(json['black'], 'black', code: exposureInvalid),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(exposureInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(exposureInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is ExposurePreset &&
        other.id == id &&
        other.exposure == exposure &&
        other.black == black &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(id, exposure, black, reportOnly);
}
